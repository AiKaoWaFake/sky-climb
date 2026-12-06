// 25 MHz pixel enable derived from the 100 MHz clock (single clock domain)
module clock_gen(input clk, input rst, output reg pix_en);
  reg [1:0] c;
  always @(posedge clk) if (rst) begin c <= 0; pix_en <= 0; end
  else begin c <= c + 1; pix_en <= (c == 2'd3); end
endmodule
