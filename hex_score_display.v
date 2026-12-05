module hex_score_display (
    input  wire [15:0] score_bcd,
    input  wire [3:0]  round_num,
    output wire [6:0]  HEX0,
    output wire [6:0]  HEX1,
    output wire [6:0]  HEX2,
    output wire [6:0]  HEX3,
    output wire [6:0]  HEX4,
    output wire [6:0]  HEX5
);

assign HEX4 = 7'b1111111;

hex7seg u_hex0 (.bcd(score_bcd[3:0]),   .seg(HEX0));
hex7seg u_hex1 (.bcd(score_bcd[7:4]),   .seg(HEX1));
hex7seg u_hex2 (.bcd(score_bcd[11:8]),  .seg(HEX2));
hex7seg u_hex3 (.bcd(score_bcd[15:12]), .seg(HEX3));
hex7seg u_hex5 (.bcd(round_num),        .seg(HEX5));

endmodule

module hex7seg (
    input  wire [3:0] bcd,
    output reg  [6:0] seg
);
always @(*) begin
    case (bcd)
        4'd0: seg = 7'b1000000;
        4'd1: seg = 7'b1111001;
        4'd2: seg = 7'b0100100;
        4'd3: seg = 7'b0110000;
        4'd4: seg = 7'b0011001;
        4'd5: seg = 7'b0010010;
        4'd6: seg = 7'b0000010;
        4'd7: seg = 7'b1111000;
        4'd8: seg = 7'b0000000;
        4'd9: seg = 7'b0010000;
        default: seg = 7'b1111111;
    endcase
end
endmodule
