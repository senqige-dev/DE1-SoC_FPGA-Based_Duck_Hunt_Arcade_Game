// zapper.v handles the zapper shot sequence: when the trigger is pulled, it blacks out the screen,
// flashes a white hitbox on the duck, samples the photoresistor, and outputs a one-cycle hit_detected
// or miss_detected pulse
// ga_renderer_fsm does all drawing, and this module only selects display_mode
// (00 normal, 01 blackout, 10 flash) and times the sample

module zapper #(
    parameter BLACKOUT_TICKS     = 3,
    parameter FLASH_TICKS        = 4,
    parameter TRIGGER_ACTIVE_LOW = 1,
    parameter PHOTO_ACTIVE_HIGH  = 1
) (
    input  wire       clk_50,
    input  wire       reset_n,
    input  wire       tick_60hz,
    input  wire [1:0] screen_state,   // shots are only accepted during gameplay (01)
    input  wire       ammo_empty,     // shot sequence cannot be started without ammo
    input  wire       trigger_raw,    // GPIO_0[1] async
    input  wire       photodiode_in,  // GPIO_0[0] async
    output reg        hit_detected,   // 1-cycle pulse
    output reg        miss_detected,  // 1-cycle pulse
    output reg  [1:0] display_mode,   // 00 normal, 01 blackout, 10 white hitbox flash
    output wire       shot_busy,      // high for the whole sequence; used to freeze the duck in vga
    output reg        last_hit,       // result of the most recent shot (for an LED)
    output wire [1:0] state_dbg       // current FSM state (for LEDs)
);

  localparam S_GAMEPLAY = 2'b01;

  localparam MODE_NORMAL   = 2'b00;
  localparam MODE_BLACKOUT = 2'b01;
  localparam MODE_FLASH    = 2'b10;

  localparam ST_IDLE     = 2'd0;
  localparam ST_BLACKOUT = 2'd1;
  localparam ST_FLASH    = 2'd2;
  localparam ST_WAIT_REL = 2'd3;  // wait for the trigger to be released before the next shot

  reg [1:0] state;
  reg [7:0] tick_cnt;

  assign shot_busy = (state != ST_IDLE);
  assign state_dbg = state;

  reg [1:0] trig_sync;
  reg [1:0] photo_sync;

  always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
      trig_sync  <= TRIGGER_ACTIVE_LOW ? 2'b11 : 2'b00;
      photo_sync <= PHOTO_ACTIVE_HIGH ? 2'b00 : 2'b11;
    end else begin
      trig_sync  <= {trig_sync[0], trigger_raw};
      photo_sync <= {photo_sync[0], photodiode_in};
    end
  end

  wire trig_pressed = TRIGGER_ACTIVE_LOW ? ~trig_sync[1] : trig_sync[1];
  wire light_seen = PHOTO_ACTIVE_HIGH ? photo_sync[1] : ~photo_sync[1];

  always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
      state         <= ST_IDLE;
      tick_cnt      <= 8'd0;
      hit_detected  <= 1'b0;
      miss_detected <= 1'b0;
      display_mode  <= MODE_NORMAL;
      last_hit      <= 1'b0;
    end else begin
      // pulses for one clock cycle
      hit_detected  <= 1'b0;
      miss_detected <= 1'b0;

      case (state)
        ST_IDLE: begin
          display_mode <= MODE_NORMAL;
          tick_cnt     <= 8'd0;
          if (screen_state == S_GAMEPLAY && !ammo_empty && trig_pressed) begin
            display_mode <= MODE_BLACKOUT;
            state        <= ST_BLACKOUT;
          end
        end

        ST_BLACKOUT: begin
          if (screen_state != S_GAMEPLAY) begin  // abort if the game ended during shot
            display_mode <= MODE_NORMAL;
            state        <= ST_WAIT_REL;
          end else if (tick_60hz) begin
            if (tick_cnt == BLACKOUT_TICKS - 1) begin
              tick_cnt     <= 8'd0;
              display_mode <= MODE_FLASH;
              state        <= ST_FLASH;
            end else begin
              tick_cnt <= tick_cnt + 8'd1;
            end
          end
        end

        ST_FLASH: begin
          if (screen_state != S_GAMEPLAY) begin
            display_mode <= MODE_NORMAL;
            state        <= ST_WAIT_REL;
          end else if (tick_60hz) begin
            if (tick_cnt == FLASH_TICKS - 1) begin
              // sample photoresistor at the end of the flash so the hit box is on screen for a full frame
              if (light_seen) begin
                hit_detected <= 1'b1;
                last_hit     <= 1'b1;
              end else begin
                miss_detected <= 1'b1;
                last_hit      <= 1'b0;
              end
              tick_cnt     <= 8'd0;
              display_mode <= MODE_NORMAL;
              state        <= ST_WAIT_REL;
            end else begin
              tick_cnt <= tick_cnt + 8'd1;
            end
          end
        end

        ST_WAIT_REL: begin
          display_mode <= MODE_NORMAL;
          if (!trig_pressed) state <= ST_IDLE;
        end

        default: state <= ST_IDLE;
      endcase
    end
  end

endmodule
