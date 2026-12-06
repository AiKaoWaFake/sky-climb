// 8-digit multiplexed 7-segment: left 4 digits = high score, right 4 digits = score (BCD in)
module seg7_driver(input clk, input [15:0] left, input [15:0] right,
  output reg [6:0] seg, output reg [7:0] an);
  reg [16:0] c; always @(posedge clk) c <= c + 1'b1;
  wire [2:0] s = c[16:14];
  reg [3:0] dg;
  always @* begin
    case (s)
      3'd0: dg = right[3:0];  3'd1: dg = right[7:4];  3'd2: dg = right[11:8];  3'd3: dg = right[15:12];
      3'd4: dg = left[3:0];   3'd5: dg = left[7:4];   3'd6: dg = left[11:8];   default: dg = left[15:12];
    endcase
    an = ~(8'b1 << s);
    case (dg)
      4'd0: seg = 7'b1000000; 4'd1: seg = 7'b1111001; 4'd2: seg = 7'b0100100; 4'd3: seg = 7'b0110000;
      4'd4: seg = 7'b0011001; 4'd5: seg = 7'b0010010; 4'd6: seg = 7'b0000010; 4'd7: seg = 7'b1111000;
      4'd8: seg = 7'b0000000; 4'd9: seg = 7'b0010000; default: seg = 7'b1111111;
    endcase
  end
endmodule
