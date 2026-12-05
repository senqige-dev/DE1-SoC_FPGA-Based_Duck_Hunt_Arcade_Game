module screen_fsm (
    input  wire       clk_50,          // 50mhz board clock coming in
    input  wire       reset_n,         // active-low reset to clear everything out
    input  wire       start_btn_n,     // active-low start button input
    input  wire       game_over_sig,   // signal triggered when game ends
    output reg  [1:0] screen_state,    // current screen state tracker
    output reg        game_start_pulse // pulses high for 1 cycle when game starts
);

// screen state values
localparam S_TITLE    = 2'b00; // title screen state
localparam S_GAMEPLAY = 2'b01; // active gameplay state
localparam S_GAMEOVER = 2'b10; // game over screen state

// synchronizer registers for the button input
reg btn_ff1, btn_ff2, btn_prev;
wire btn_pressed; // goes high on button press edge

// synchronize async button press to the 50mhz clock domain
always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
        btn_ff1  <= 1'b1; // reset sync flops high
        btn_ff2  <= 1'b1; 
        btn_prev <= 1'b1; 
    end else begin
        btn_ff1  <= start_btn_n; // first stage
        btn_ff2  <= btn_ff1;     // second stage
        btn_prev <= btn_ff2;     // store previous state
    end
end

// detect falling edge (button press transition from high to low)
assign btn_pressed = (btn_prev == 1'b1) && (btn_ff2 == 1'b0);

// state machine managing screen transitions and start triggers
always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
        screen_state     <= S_TITLE;    // default to title screen on reset
        game_start_pulse <= 1'b0;       
    end else begin
        game_start_pulse <= 1'b0;       // default pulse to low each cycle

        case (screen_state)
            S_TITLE: begin
                if (btn_pressed) begin
                    screen_state     <= S_GAMEPLAY; // start game on button press
                    game_start_pulse <= 1'b1;       // fire start pulse
                end
            end
            S_GAMEPLAY: begin
                if (game_over_sig)
                    screen_state <= S_GAMEOVER;     // go to game over on signal
            end
            S_GAMEOVER: begin
                if (btn_pressed)
                    screen_state <= S_TITLE;        // return to title on button press
            end
            default: screen_state <= S_TITLE;       // fallback default state
        endcase
    end
end

endmodule
