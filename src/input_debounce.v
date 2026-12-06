// 2-FF synchronizer + counter debounce; level and rising-edge pulse outputs
module input_debounce #(parameter N = 20)(input clk, input rst, input in,
  output reg level, output pulse);
  reg s0, s1, prev; reg [N-1:0] cnt;
  always @(posedge clk) begin
    s0 <= in; s1 <= s0;
    if (rst) begin cnt <= 0; level <= 0; prev <= 0; end
    else begin
      if (s1 == level) cnt <= 0;
      else begin cnt <= cnt + 1'b1; if (&cnt) level <= s1; end
      prev <= level;
    end
  end
  assign pulse = level & ~prev;
endmodule
