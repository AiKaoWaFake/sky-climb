// Score-driven difficulty (all thresholds are in score points, restart every run).
//  pl  : platform sparseness 0..15  (0 until score 800, then +1 every 150 points -> 15 at 2900)
//  hl  : hazard intensity   0..15  (+1 every 120 points -> 15 at 1800)
//  smax: max simultaneous events (1 below 1500, 2 from 1500, 3 from 2500)
module difficulty(input clk, input init, input [13:0] score, output reg [3:0] pl, output reg [3:0] hl, output reg [1:0] smax);
  reg [13:0] pthr, hthr;
  always @(posedge clk) begin
    if (init) begin pl <= 0; hl <= 0; smax <= 2'd1; pthr <= 14'd800; hthr <= 14'd120; end
    else begin
      if (score >= pthr && pl != 4'd15) begin pl <= pl + 1'b1; pthr <= pthr + 14'd150; end
      if (score >= hthr && hl != 4'd15) begin hl <= hl + 1'b1; hthr <= hthr + 14'd120; end
      smax <= (score >= 14'd2500) ? 2'd3 : (score >= 14'd1500) ? 2'd2 : 2'd1;
    end
  end
endmodule
