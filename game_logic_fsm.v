module game_logic_fsm (
    input  wire        clk_50,             // 50mhz board clock coming in
    input  wire        reset_n,            // active-low reset to clear everything out
    input  wire        tick_60hz,          // 60hz tick for movement and physics updates
    input  wire        tick_12hz,          // 12hz tick for wing animation frames
    input  wire [1:0]  screen_state,       // current screen state (title, gameplay, game over)
    input  wire        game_start_pulse,   // pulses high when user starts a new game
    input  wire        hit_detected,       // zapper hit signal from player shot
    input  wire        miss_detected,      // zapper miss signal from player shot
    output reg  [9:0]  duck_x,             // horizontal pixel coordinate of active duck
    output reg  [8:0]  duck_y,             // vertical pixel coordinate of active duck
    output reg  [1:0]  duck_state,         // current state of duck (flying, hit, falling, escape)
    output reg         duck_dir_x,         // horizontal heading (0 = right, 1 = left)
    output reg  [1:0]  anim_frame,         // current wing-flap animation frame (0, 1, 2)
    output reg  [1:0]  ammo,               // remaining bullets in magazine (0 to 3)
    output reg  [3:0]  duck_index,         // index of current duck in the 10-duck round (0-9)
    output reg  [9:0]  round_hits_mask,    // bitmask tracking successful hits for all 10 ducks
    output reg  [9:0]  round_outcome_mask, // bitmask tracking completed attempts for all 10 ducks
    output reg  [3:0]  round_num,          // current game round number (1 to 10)
    output reg  [15:0] score_bcd,          // 4-digit bcd score tracker for displays
    output wire        ammo_empty,         // high when ammo count reaches zero
    output reg         game_over_sig       // triggers game over screen when round fails
);

// gameplay state encoding
localparam S_GAMEPLAY   = 2'b01;

// duck behavior states
localparam D_FLYING     = 2'b00; // duck is flying across screen
localparam D_HIT_FREEZE = 2'b01; // duck pauses briefly when shot
localparam D_FALLING    = 2'b10; // duck plummets down after hit
localparam D_FLY_AWAY   = 2'b11; // duck escapes off top of screen

// ground level vga line
localparam GROUND_Y     = 9'd360;

// flag when player is completely out of ammo
assign ammo_empty = (ammo == 2'd0);

// velocity and timer registers
reg signed [4:0] vx;           // horizontal velocity step
reg signed [4:0] vy;           // vertical velocity step
reg [5:0] state_timer;         // timer for temporary state delays
reg [8:0] flight_timer;        // timer for total flight duration before escape
reg [3:0] hits_in_round;       // counts total hits achieved in current round

// wing-flap animation loop driven by 12hz clock ticks
always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n)
        anim_frame <= 2'd0;
    else if (tick_12hz)
        anim_frame <= (anim_frame == 2'd2) ? 2'd0 : (anim_frame + 2'd1);
end

// task to add 100 points to bcd score format
task add_score_100;
    begin
        if (score_bcd[11:8] == 4'd9) begin
            score_bcd[11:8] <= 4'd0;
            if (score_bcd[15:12] < 4'd9)
                score_bcd[15:12] <= score_bcd[15:12] + 4'd1;
        end else begin
            score_bcd[11:8] <= score_bcd[11:8] + 4'd1;
        end
    end
endtask

// task to reset and spawn a fresh duck on screen
task spawn_next_duck;
    input [3:0] next_idx;
    begin
        duck_x       <= 10'd16;
        duck_y       <= GROUND_Y - 9'd96;
        duck_dir_x   <= 1'b0;
        vx           <= 5'sd3;
        vy           <= 5'sd0;
        duck_state   <= D_FLYING;
        ammo         <= 2'd3;
        flight_timer <= 9'd0;
        state_timer  <= 6'd0;
    end
endtask

// main game logic state machine and physics update loop
always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
        duck_x             <= 10'd16;
        duck_y             <= GROUND_Y - 9'd96;
        duck_state         <= D_FLYING;
        duck_dir_x         <= 1'b0;
        vx                 <= 5'sd3;
        vy                 <= 5'sd0;
        ammo               <= 2'd3;
        duck_index         <= 4'd0;
        round_hits_mask    <= 10'd0;
        round_outcome_mask <= 10'd0;
        round_num          <= 4'd1;
        hits_in_round      <= 4'd0;
        score_bcd          <= 16'd0;
        game_over_sig      <= 1'b0;
        state_timer        <= 6'd0;
        flight_timer       <= 9'd0;
    end else if (game_start_pulse) begin
        round_num          <= 4'd1;
        duck_index         <= 4'd0;
        round_hits_mask    <= 10'd0;
        round_outcome_mask <= 10'd0;
        hits_in_round      <= 4'd0;
        score_bcd          <= 16'd0;
        game_over_sig      <= 1'b0;
        spawn_next_duck(4'd0);
    end else if (screen_state == S_GAMEPLAY) begin
        // handle player shooting inputs during active flight
        if (duck_state == D_FLYING && ammo > 2'd0) begin
            if (hit_detected) begin
                ammo                        <= ammo - 2'd1;
                duck_state                  <= D_HIT_FREEZE;
                state_timer                 <= 6'd0;
                round_hits_mask[duck_index] <= 1'b1;
                round_outcome_mask[duck_index] <= 1'b1;
                hits_in_round               <= hits_in_round + 4'd1;
                add_score_100();
            end else if (miss_detected) begin
                ammo <= ammo - 2'd1;
                if (ammo == 2'd1) begin
                    round_outcome_mask[duck_index] <= 1'b1;
                    duck_state <= D_FLY_AWAY;
                end
            end
        end

        // update duck physics on 60hz tick signals
        if (tick_60hz) begin
            case (duck_state)
                D_FLYING: begin
                    flight_timer <= flight_timer + 9'd1;
                    if (flight_timer >= 9'd500) begin
                        round_outcome_mask[duck_index] <= 1'b1;
                        duck_state <= D_FLY_AWAY;
                    end else begin
                        if ($signed({1'b0, duck_x}) + vx >= 11'sd608) begin
                            duck_x <= 10'd16;
                        end else begin
                            duck_x <= duck_x + vx;
                        end

                        duck_y <= GROUND_Y - 9'd64;
                    end
                end

                D_HIT_FREEZE: begin
                    if (state_timer >= 6'd30)
                        duck_state <= D_FALLING;
                    else
                        state_timer <= state_timer + 6'd1;
                end

                D_FALLING: begin
                    if (duck_y + 9'd5 >= GROUND_Y) begin
                        if (duck_index == 4'd9) begin
                            if (hits_in_round >= 4'd6) begin
                                if (round_num < 4'd10)
                                    round_num <= round_num + 4'd1;
                                duck_index      <= 4'd0;
                                round_hits_mask <= 10'd0;
                                round_outcome_mask <= 10'd0;
                                hits_in_round   <= 4'd0;
                                spawn_next_duck(4'd0);
                            end else begin
                                game_over_sig <= 1'b1;
                            end
                        end else begin
                            duck_index <= duck_index + 4'd1;
                            spawn_next_duck(duck_index + 4'd1);
                        end
                    end else begin
                        duck_y <= duck_y + 9'd5;
                    end
                end

                D_FLY_AWAY: begin
                    if (duck_y <= 9'd6) begin
                        if (duck_index == 4'd9) begin
                            if (hits_in_round >= 4'd6) begin
                                if (round_num < 4'd10)
                                    round_num <= round_num + 4'd1;
                                duck_index      <= 4'd0;
                                round_hits_mask <= 10'd0;
                                round_outcome_mask <= 10'd0;
                                hits_in_round   <= 4'd0;
                                spawn_next_duck(4'd0);
                            end else begin
                                game_over_sig <= 1'b1;
                            end
                        end else begin
                            duck_index <= duck_index + 4'd1;
                            spawn_next_duck(duck_index + 4'd1);
                        end
                    end else begin
                        duck_y <= duck_y - 9'd5;
                    end
                end
            endcase
        end
    end
end

endmodule
