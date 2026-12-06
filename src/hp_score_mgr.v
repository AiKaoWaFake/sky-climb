// HP in half-hearts (0..6), hit handling (shield / star / blink), score, high score
module hp_score_mgr(input clk, input rst, input init, input tick, input frame_tick,
  input hit, input [1:0] hp_add, input shield, input star, input x2, input fell, input [7:0] d,
  output reg [2:0] hp, output reg shield_use, output reg dead, output blink_vis,
  output [15:0] score_bcd, output [15:0] hi_bcd, output [13:0] score_bin);
  reg [13:0] score, hi; reg [2:0] acc; reg [7:0] blink_t; reg dead_q;
  wire [10:0] an = {8'b0, acc} + {3'b0, d};
  wire [7:0] pts = an[10:3];
  wire [14:0] sn = {1'b0, score} + (x2 ? {6'b0, pts, 1'b0} : {7'b0, pts});
  wire [3:0] hsum = {1'b0, hp} + {2'b0, hp_add};
  assign score_bin = score;
  assign blink_vis = blink_t[2] & (blink_t != 0);
  always @(posedge clk) begin
    shield_use <= 1'b0; dead_q <= dead;
    if (rst) begin hi <= 0; hp <= 3'd6; dead <= 0; score <= 0; acc <= 0; blink_t <= 0; end
    else if (init) begin hp <= 3'd6; dead <= 0; score <= 0; acc <= 0; blink_t <= 0; end
    else begin
      if (tick) begin
        if (blink_t != 0) blink_t <= blink_t - 1'b1;
        acc <= an[2:0]; score <= (sn > 15'd9999) ? 14'd9999 : sn[13:0];
      end
      if (hp_add != 0 && !dead) hp <= (hsum > 4'd6) ? 3'd6 : hsum[2:0];
      if (hit && !dead && !star && blink_t == 0) begin
        if (shield) begin shield_use <= 1'b1; blink_t <= 8'd60; end
        else begin hp <= (hp >= 3'd2) ? hp - 3'd2 : 3'd0; blink_t <= 8'd90; if (hp <= 3'd2) dead <= 1'b1; end
      end
      if (fell) dead <= 1'b1;
      if (dead && !dead_q && score > hi) hi <= score;
    end
  end
  bin2bcd_seq b0(.clk(clk), .start(frame_tick), .bin(score), .bcd(score_bcd));
  bin2bcd_seq b1(.clk(clk), .start(frame_tick), .bin(hi),    .bcd(hi_bcd));
endmodule
