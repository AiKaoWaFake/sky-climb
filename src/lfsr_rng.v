// 32-bit Fibonacci LFSR (taps 32,22,2,1); en=0 freezes it
module lfsr_rng(input clk, input rst, input en, output [31:0] rnd);
  reg [31:0] q;
  always @(posedge clk) if (rst) q <= 32'hACE11234;
    else if (en) q <= {q[30:0], q[31] ^ q[21] ^ q[1] ^ q[0]};
  assign rnd = q;
endmodule
