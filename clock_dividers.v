# DE1-SoC_FPGA-Based_Duck_Hunt_Arcade_Game

module clock_dividers (
    input  wire clk_50,       // 50mhz board clock coming in
    input  wire reset_n,      // active-low reset to clear everything out
    output reg  tick_60hz,    // pulses high once every 60th of a second
    output reg  tick_12hz,    // pulses high once every 12th of a second
    output reg  tick_1hz      // pulses high once every full second
);

// max counts to divide 50mhz down (50m / freq - 1)
localparam MAX_60HZ = 20'd833332;      // 50mhz / 60hz = ~833k cycles
localparam MAX_12HZ = 23'd4166666;     // 50mhz / 12hz = ~4.16m cycles
localparam MAX_1HZ  = 26'd49999999;    // 50mhz / 1hz = 50m cycles minus 1

// counter registers for each frequency divider
reg [19:0] cnt_60;    // counts up to 833k for 60hz
reg [22:0] cnt_12;    // counts up to 4.16m for 12hz
reg [25:0] cnt_1;     // counts up to 50m for 1hz

// 60hz divider process - rolls over and pulses for 1 cycle when hit max
always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin           // async reset clears counter and pulse
        cnt_60    <= 20'd0;       
        tick_60hz <= 1'b0;        
    end else if (cnt_60 == MAX_60HZ) begin // hit our target count for 60hz
        cnt_60    <= 20'd0;       // reset counter back to start
        tick_60hz <= 1'b1;        // fire 1-cycle tick pulse
    end else begin                // keep counting up normally
        cnt_60    <= cnt_60 + 20'd1; 
        tick_60hz <= 1'b0;        // keep tick low otherwise
    end
end

// 12hz divider process - same logic scaled for 12 cycles per second
always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin           // clear on reset
        cnt_12    <= 23'd0;       
        tick_12hz <= 1'b0;        
    end else if (cnt_12 == MAX_12HZ) begin // hit 12hz limit
        cnt_12    <= 23'd0;       // rollover counter
        tick_12hz <= 1'b1;        // output single-cycle pulse
    end else begin                // count up every clock cycle
        cnt_12    <= cnt_12 + 23'd1; 
        tick_12hz <= 1'b0;        
    end
end

// 1hz divider process - scales down to exact 1-second interval pulses
always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin           // clear on reset
        cnt_1    <= 26'd0;        
        tick_1hz <= 1'b0;         
    end else if (cnt_1 == MAX_1HZ) begin // hit full second count (50m cycles)
        cnt_1    <= 26'd0;        // rollover counter
        tick_1hz <= 1'b1;         // trigger 1-second tick pulse
    end else begin                // keep counting up
        cnt_1    <= cnt_1 + 26'd1; 
        tick_1hz <= 1'b0;         
    end
end

endmodule
