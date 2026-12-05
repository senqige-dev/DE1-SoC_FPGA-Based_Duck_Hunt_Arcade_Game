module hex_score_display (
    input  wire [15:0] score_bcd, // packed bcd score coming in
    input  wire [3:0]  round_num, // current round number
    output wire [6:0]  HEX0,      // ones digit display
    output wire [6:0]  HEX1,      // tens digit display
    output wire [6:0]  HEX2,      // hundreds digit display
    output wire [6:0]  HEX3,      // thousands digit display
    output wire [6:0]  HEX4,      // blank separator display
    output wire [6:0]  HEX5       // round number display
);

// tie hex4 high to keep unused display blank
assign HEX4 = 7'b1111111;

// decode ones digit of score
hex7seg u_hex0 (.bcd(score_bcd[3:0]),   .seg(HEX0));
// decode tens digit of score
hex7seg u_hex1 (.bcd(score_bcd[7:4]),   .seg(HEX1));
// decode hundreds digit of score
hex7seg u_hex2 (.bcd(score_bcd[11:8]),  .seg(HEX2));
// decode thousands digit of score
hex7seg u_hex3 (.bcd(score_bcd[15:12]), .seg(HEX3));
// decode round number on hex5
hex7seg u_hex5 (.bcd(round_num),        .seg(HEX5));

endmodule

// helper module to convert 4-bit bcd to active-low 7-segment signals
module hex7seg (
    input  wire [3:0] bcd, // 4-bit bcd digit input
    output reg  [6:0] seg  // active-low segments output
);

// combinational decoder block
always @(*) begin
    case (bcd) // map bcd to active-low 7-seg patterns
        4'd0: seg = 7'b1000000; // number 0
        4'd1: seg = 7'b1111001; // number 1
        4'd2: seg = 7'b0100100; // number 2
        4'd3: seg = 7'b0110000; // number 3
        4'd4: seg = 7'b0011001; // number 4
        4'd5: seg = 7'b0010010; // number 5
        4'd6: seg = 7'b0000010; // number 6
        4'd7: seg = 7'b1111000; // number 7
        4'd8: seg = 7'b0000000; // number 8
        4'd9: seg = 7'b0010000; // number 9
        default: seg = 7'b1111111; // turn off display for invalid values
    endcase
end
endmodule
