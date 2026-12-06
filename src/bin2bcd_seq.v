// Sequential double-dabble: 14-bit binary -> 4-digit BCD in 14 clocks
module bin2bcd_seq(input clk, input start, input [13:0] bin, output reg [15:0] bcd);
  reg [13:0] sh; reg [15:0] acc; reg [3:0] n; reg run;
  function [15:0] adj(input [15:0] a);
    adj = {(a[15:12] >= 5) ? a[15:12] + 4'd3 : a[15:12], (a[11:8] >= 5) ? a[11:8] + 4'd3 : a[11:8],
           (a[7:4]  >= 5) ? a[7:4]  + 4'd3 : a[7:4],  (a[3:0]  >= 5) ? a[3:0]  + 4'd3 : a[3:0]};
  endfunction
  wire [15:0] a2 = adj(acc);
  wire [15:0] nx = {a2[14:0], sh[13]};
  always @(posedge clk) begin
    if (start) begin sh <= bin; acc <= 0; n <= 0; run <= 1; end
    else if (run) begin
      acc <= nx; sh <= {sh[12:0], 1'b0}; n <= n + 1'b1;
      if (n == 4'd13) begin run <= 0; bcd <= nx; end
    end
  end
endmodule
