module screen_fsm (
    input  wire       clk_50,
    input  wire       reset_n,
    input  wire       start_btn_n,
    input  wire       game_over_sig,
    output reg  [1:0] screen_state,
    output reg        game_start_pulse
);

localparam S_TITLE    = 2'b00;
localparam S_GAMEPLAY = 2'b01;
localparam S_GAMEOVER = 2'b10;

reg btn_ff1, btn_ff2, btn_prev;
wire btn_pressed;

always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
        btn_ff1  <= 1'b1;
        btn_ff2  <= 1'b1;
        btn_prev <= 1'b1;
    end else begin
        btn_ff1  <= start_btn_n;
        btn_ff2  <= btn_ff1;
        btn_prev <= btn_ff2;
    end
end

assign btn_pressed = (btn_prev == 1'b1) && (btn_ff2 == 1'b0);

always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
        screen_state     <= S_TITLE;
        game_start_pulse <= 1'b0;
    end else begin
        game_start_pulse <= 1'b0;

        case (screen_state)
            S_TITLE: begin
                if (btn_pressed) begin
                    screen_state     <= S_GAMEPLAY;
                    game_start_pulse <= 1'b1;
                end
            end
            S_GAMEPLAY: begin
                if (game_over_sig)
                    screen_state <= S_GAMEOVER;
            end
            S_GAMEOVER: begin
                if (btn_pressed)
                    screen_state <= S_TITLE;
            end
            default: screen_state <= S_TITLE;
        endcase
    end
end

endmodule
