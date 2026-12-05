// top.v integrates  clock dividers, FSMs, VGA adapter, seven-segment displays, LEDs, and shooting logic interface signals on the DE1-SoC

module top (
    input  wire        CLOCK_50,     // 50 MHz onboard oscillator clock
    input  wire [9:0]  SW,           // slide switches; SW[0] = manual shot override (KEY[2]/KEY[3]) instead of the zapper
    input  wire [3:0]  KEY,          // active-low onboard pushbuttons (0 = pressed, 1 = released)
    input  wire [35:0] GPIO_0,       // expansion header inputs for zapper trigger and photoresistor signals
    output wire [6:0]  HEX0,         // 7-segment display for score ones digit (active-low)
    output wire [6:0]  HEX1,         // 7-segment display for score tens digit (active-low)
    output wire [6:0]  HEX2,         // 7-segment display for score hundreds digit (active-low)
    output wire [6:0]  HEX3,         // 7-segment display for score thousands digit (active-low)
    output wire [6:0]  HEX4,         // blank 7-segment separator between score and round
    output wire [6:0]  HEX5,         // 7-segment display for current round number (active-low)
    output wire [9:0]  LEDR,         // LEDs for live board status debugging
    output wire [7:0]  VGA_R,        // 8-bit VGA red DAC output
    output wire [7:0]  VGA_G,        // 8-bit VGA green DAC output
    output wire [7:0]  VGA_B,        // 8-bit VGA blue DAC output
    output wire        VGA_HS,       // VGA horizontal sync pulse
    output wire        VGA_VS,       // VGA vertical sync pulse
    output wire        VGA_BLANK_N,  // VGA blanking control (active-low)
    output wire        VGA_SYNC_N,   // VGA composite sync signal
    output wire        VGA_CLK       // VGA pixel/DAC clock output
);

  // active-low reset across all synchronous logic blocks
  wire reset_n = KEY[0];

  // generate single-cycle enable ticks from CLOCK_50 so that animations stay synchronous to the 50 MHz system clock
  wire tick_60hz, tick_12hz, tick_1hz;
  clock_dividers u_clk_div (
      .clk_50   (CLOCK_50),
      .reset_n  (reset_n),
      .tick_60hz(tick_60hz),
      .tick_12hz(tick_12hz),
      .tick_1hz (tick_1hz)
  );

  // manage high-level screen transitions (title, gameplay, game over) and generate
  // game_start_pulse when KEY[1] starts a new game from title screen
  wire [1:0] screen_state;
  wire       game_over_sig;
  wire       game_start_pulse;

  screen_fsm u_screen_fsm (
      .clk_50          (CLOCK_50),
      .reset_n         (reset_n),
      .start_btn_n     (KEY[1]),
      .game_over_sig   (game_over_sig),
      .screen_state    (screen_state),
      .game_start_pulse(game_start_pulse)
  );

  // shared control and status wires that link zapper shooting logic, game logic, and VGA rendered together
  wire       hit_detected;
  wire       miss_detected;
  wire [1:0] display_mode;
  wire       ammo_empty;

  // SW[0] = 1 selects the manual debug shots (KEY[2] = hit, KEY[3] = miss) so that the game can be tested without the zapper
  // SW[0] = 0 uses the real shooting logic with the zapper
  wire manual_mode = SW[0];

  // zapper shot sequencer on trigger pull (KEY[3]) blacks out the screen,
  // flashes a white hitbox on the duck, samples the photoresistor, and outputs hit/miss
  wire       shooter_hit;
  wire       shooter_miss;
  wire [1:0] shooter_display_mode;
  wire       shot_busy;
  wire       shooter_last_hit;
  wire [1:0] shooter_state;

  zapper u_shooter (
      .clk_50       (CLOCK_50),
      .reset_n      (reset_n),
      .tick_60hz    (tick_60hz),
      .screen_state (screen_state),
      .ammo_empty   (ammo_empty),
      .trigger_raw  (GPIO_0[1] & KEY[3]),
      .photodiode_in(GPIO_0[0]),
      .hit_detected (shooter_hit),
      .miss_detected(shooter_miss),
      .display_mode (shooter_display_mode),
      .shot_busy    (shot_busy),
      .last_hit     (shooter_last_hit),
      .state_dbg    (shooter_state)
  );

  // manual debug shots: register KEY[2] and KEY[3] to detect active-low falling edges (1 -> 0) as simulated hit/miss events
  reg key2_d, key3_d;
  always @(posedge CLOCK_50 or negedge reset_n) begin
    if (!reset_n) begin
      key2_d <= 1'b1;
      key3_d <= 1'b1;
    end else begin
      key2_d <= KEY[2];
      key3_d <= KEY[3];
    end
  end
  wire manual_hit = (key2_d == 1'b1 && KEY[2] == 1'b0);
  wire manual_miss = (key3_d == 1'b1 && KEY[3] == 1'b0);

  // select between manual debug and zapper shots
  // in manual mode the screen always renders normally (no hit detection is needed since no real hardware)
  assign hit_detected  = manual_mode ? manual_hit : shooter_hit;
  assign miss_detected = manual_mode ? manual_miss : shooter_miss;
  assign display_mode  = manual_mode ? 2'b00 : shooter_display_mode;

  // freeze duck motion while a shot is being sequenced so the white hitbox stays on the duck
  // instead of smearing as the duck moves between frames for a cleaner read
  wire tick_60hz_game = tick_60hz & ~(shot_busy & ~manual_mode);

  // core gameplay state machine: updates duck coordinates, flight/fall/escape
  // states, wing animation frames, remaining ammo, 10-duck hit mask, round
  // number, BCD score, ammo_empty, and game_over_sig
  wire [ 9:0] duck_x;
  wire [ 8:0] duck_y;
  wire [ 1:0] duck_state;
  wire        duck_dir_x;
  wire [ 1:0] anim_frame;
  wire [ 1:0] ammo;
  wire [ 3:0] duck_index;
  wire [ 9:0] round_hits_mask;
  wire [ 9:0] round_outcome_mask;
  wire [ 3:0] round_num;
  wire [15:0] score_bcd;

  game_logic_fsm u_game_logic (
      .clk_50            (CLOCK_50),
      .reset_n           (reset_n),
      .tick_60hz         (tick_60hz_game),
      .tick_12hz         (tick_12hz),
      .screen_state      (screen_state),
      .game_start_pulse  (game_start_pulse),
      .hit_detected      (hit_detected),
      .miss_detected     (miss_detected),
      .duck_x            (duck_x),
      .duck_y            (duck_y),
      .duck_state        (duck_state),
      .duck_dir_x        (duck_dir_x),
      .anim_frame        (anim_frame),
      .ammo              (ammo),
      .duck_index        (duck_index),
      .round_hits_mask   (round_hits_mask),
      .round_outcome_mask(round_outcome_mask),
      .round_num         (round_num),
      .score_bcd         (score_bcd),
      .ammo_empty        (ammo_empty),
      .game_over_sig     (game_over_sig)
  );

  // raster pixel generator: produces 640x480 coordinates (vga_x, vga_y) and
  // 9-bit RGB colors (vga_color) for screens, blackout/flash modes, scenery,
  // animated duck sprite, and bottom HUD
  wire [9:0] vga_x;
  wire [8:0] vga_y;
  wire [8:0] vga_color;
  wire       vga_write;

  vga_renderer_fsm u_vga_renderer (
      .clk_50            (CLOCK_50),
      .reset_n           (reset_n),
      .screen_state      (screen_state),
      .display_mode      (display_mode),
      .duck_x            (duck_x),
      .duck_y            (duck_y),
      .duck_state        (duck_state),
      .duck_dir_x        (duck_dir_x),
      .anim_frame        (anim_frame),
      .ammo              (ammo),
      .round_hits_mask   (round_hits_mask),
      .round_outcome_mask(round_outcome_mask),
      .round_num         (round_num),
      .score_bcd         (score_bcd),
      .vga_x             (vga_x),
      .vga_y             (vga_y),
      .vga_color         (vga_color),
      .vga_write         (vga_write)
  );

  // dual-port video memory and 640x480 @ 60 Hz VGA timing controller using a
  // 9-bit color depth (3 bits per R/G/B channel) driven from CLOCK_50
  vga_adapter #(
      .RESOLUTION ("640x480"),
      .COLOR_DEPTH(9)
  ) vga_inst (
      .resetn     (KEY[0]),
      .clock      (CLOCK_50),
      .color      (vga_color),
      .x          (vga_x),
      .y          (vga_y),
      .write      (vga_write),
      .VGA_R      (VGA_R),
      .VGA_G      (VGA_G),
      .VGA_B      (VGA_B),
      .VGA_HS     (VGA_HS),
      .VGA_VS     (VGA_VS),
      .VGA_BLANK_N(VGA_BLANK_N),
      .VGA_SYNC_N (VGA_SYNC_N),
      .VGA_CLK    (VGA_CLK)
  );

  // decode packed BCD score onto HEX3-HEX0, round number onto HEX5, and blank HEX4
  hex_score_display u_hex_display (
      .score_bcd(score_bcd),
      .round_num(round_num),
      .HEX0     (HEX0),
      .HEX1     (HEX1),
      .HEX2     (HEX2),
      .HEX3     (HEX3),
      .HEX4     (HEX4),
      .HEX5     (HEX5)
  );

  // map live signals to LEDs for debugging:
  assign LEDR[0]   = GPIO_0[0];
  assign LEDR[2:1] = screen_state;
  assign LEDR[4:3] = ammo;
  assign LEDR[5]   = shooter_last_hit;
  assign LEDR[7:6] = shooter_state;
  assign LEDR[8]   = shot_busy;
  assign LEDR[9]   = manual_mode;

endmodule
