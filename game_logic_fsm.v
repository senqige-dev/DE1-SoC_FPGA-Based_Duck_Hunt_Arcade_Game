module game_logic_fsm (
    input  wire        clk_50,
    input  wire        reset_n,
    input  wire        tick_60hz,
    input  wire        tick_12hz,
    input  wire [1:0]  screen_state,
    input  wire        game_start_pulse,
    input  wire        hit_detected,
    input  wire        miss_detected,
    output reg  [9:0]  duck_x,
    output reg  [8:0]  duck_y,
    output reg  [1:0]  duck_state,
    output reg         duck_dir_x,
    output reg  [1:0]  anim_frame,
    output reg  [1:0]  ammo,
    output reg  [3:0]  duck_index,
    output reg  [9:0]  round_hits_mask,
    output reg  [9:0]  round_outcome_mask,
    output reg  [3:0]  round_num,
    output reg  [15:0] score_bcd,
    output wire        ammo_empty,
    output reg         game_over_sig
);

    localparam S_GAMEPLAY   = 2'b01;

    localparam D_FLYING     = 2'b00;
    localparam D_HIT_FREEZE = 2'b01;
    localparam D_FALLING    = 2'b10;
    localparam D_FLY_AWAY   = 2'b11;

    localparam GROUND_Y     = 9'd360;

    assign ammo_empty = (ammo == 2'd0);

    reg signed [4:0] vx;
    reg signed [4:0] vy;
    reg [5:0] state_timer;
    reg [8:0] flight_timer;
    reg [3:0] hits_in_round;

    always @(posedge clk_50 or negedge reset_n) begin
        if (!reset_n)
            anim_frame <= 2'd0;
        else if (tick_12hz)
            anim_frame <= (anim_frame == 2'd2) ? 2'd0 : (anim_frame + 2'd1);
    end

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
