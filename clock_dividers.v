module clock_dividers (
    input  wire clk_50,
    input  wire reset_n,
    output reg  tick_60hz,
    output reg  tick_12hz,
    output reg  tick_1hz
);

localparam MAX_60HZ = 20'd833332;
localparam MAX_12HZ = 23'd4166666;
localparam MAX_1HZ  = 26'd49999999;

reg [19:0] cnt_60;
reg [22:0] cnt_12;
reg [25:0] cnt_1;

always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
        cnt_60    <= 20'd0;
        tick_60hz <= 1'b0;
    end else if (cnt_60 == MAX_60HZ) begin
        cnt_60    <= 20'd0;
        tick_60hz <= 1'b1;
    end else begin
        cnt_60    <= cnt_60 + 20'd1;
        tick_60hz <= 1'b0;
    end
end

always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
        cnt_12    <= 23'd0;
        tick_12hz <= 1'b0;
    end else if (cnt_12 == MAX_12HZ) begin
        cnt_12    <= 23'd0;
        tick_12hz <= 1'b1;
    end else begin
        cnt_12    <= cnt_12 + 23'd1;
        tick_12hz <= 1'b0;
    end
end

always @(posedge clk_50 or negedge reset_n) begin
    if (!reset_n) begin
        cnt_1    <= 26'd0;
        tick_1hz <= 1'b0;
    end else if (cnt_1 == MAX_1HZ) begin
        cnt_1    <= 26'd0;
        tick_1hz <= 1'b1;
    end else begin
        cnt_1    <= cnt_1 + 26'd1;
        tick_1hz <= 1'b0;
    end
end

endmodule
