// Hazards (NH = 6 slots): 0 ice shard, 1 laser, 2 meteor, 3 bird. hs: 0 dead, 1 warning, 2 active.
// Birds teleport the player (tele 1 = up, 2 = down); everything else damages (hit pulse).
module hazard_mgr #(parameter NH = 6)(input clk, input init, input tick, input [31:0] rnd, input shard_en, input [3:0] hl,
  input rq_laser, input rq_bird, input rq_meteor, input [9:0] pl_x, input signed [11:0] pl_y,
  output reg hit, output reg [1:0] tele, output any_warn,
  output [NH*12-1:0] hx_f, output [NH*12-1:0] hy_f, output [NH*2-1:0] ht_f, output [NH*2-1:0] hs_f);
  reg signed [11:0] hx [0:NH-1]; reg signed [11:0] hy [0:NH-1]; reg [1:0] ht [0:NH-1], hs [0:NH-1];
  reg [6:0] hw [0:NH-1]; reg signed [4:0] hv [0:NH-1];
  reg run, hit_f, pl, pm, pb; reg [1:0] tele_f; reg [3:0] idx;
  wire [NH-1:0] ov;
  function [9:0] wof(input [1:0] t); wof = (t == 0) ? 10'd12 : (t == 1) ? 10'd8 : (t == 2) ? 10'd20 : 10'd32; endfunction
  function [9:0] hof(input [1:0] t); hof = (t == 0) ? 10'd16 : (t == 1) ? 10'd480 : (t == 2) ? 10'd20 : 10'd14; endfunction
  genvar gi;
  generate for (gi = 0; gi < NH; gi = gi + 1) begin : G
    collision_detect #(.AW(24), .AH(24)) u(.ax({2'b0, pl_x}), .ay(pl_y), .bx(hx[gi]), .by(hy[gi]),
      .bw(wof(ht[gi])), .bh(hof(ht[gi])), .ov(ov[gi]));
    assign hx_f[gi*12 +: 12] = hx[gi]; assign hy_f[gi*12 +: 12] = hy[gi];
    assign ht_f[gi*2 +: 2] = ht[gi];   assign hs_f[gi*2 +: 2] = hs[gi];
  end endgenerate
  integer wi, wj, wk; reg aw;
  always @* begin aw = 0; for (wi = 0; wi < NH; wi = wi + 1) if (hs[wi] == 2'd1) aw = 1; end
  assign any_warn = aw;
  reg [3:0] f; reg has_free;
  always @* begin f = 0; has_free = 0; for (wj = NH-1; wj >= 0; wj = wj - 1) if (hs[wj] == 0) begin f = wj; has_free = 1; end end
  // warning times shrink with hl: laser 56..26, meteor 30..15, shard 40..18 ticks
  wire [6:0] ww_l = 7'd56 - {2'b0, hl, 1'b0}, ww_m = 7'd30 - {3'b0, hl}, ww_s = 7'd40 - {3'b0, hl} - {4'b0, hl[3:1]};
  wire shard_go = shard_en && (rnd[20:12] < {5'b0, hl} + 9'd1);        // ~0.1 .. 1.9 shards per second
  wire [9:0] rxp = (rnd[9:0] >= 10'd600) ? rnd[9:0] - 10'd600 : rnd[9:0];   // 0..599
  reg [1:0] nt; reg spawn;
  always @(posedge clk) begin
    hit <= 1'b0; tele <= 2'd0;
    if (rq_laser) pl <= 1; if (rq_meteor) pm <= 1; if (rq_bird) pb <= 1;     // requests wait for a free slot
    if (init) begin for (wk = 0; wk < NH; wk = wk + 1) hs[wk] <= 0; run <= 0; pl <= 0; pm <= 0; pb <= 0; end
    else if (tick && !run) begin run <= 1; idx <= 0; hit_f <= 0; tele_f <= 0; end
    else if (run) begin
      if (idx < NH) begin
        if (hs[idx] == 2'd1) begin
          if (hw[idx] == 0) begin hs[idx] <= 2'd2; if (ht[idx] == 2'd1) hw[idx] <= 7'd15; end else hw[idx] <= hw[idx] - 1'b1;
        end else if (hs[idx] == 2'd2) begin
          case (ht[idx])
            2'd0: hy[idx] <= hy[idx] + 12'sd7;
            2'd1: begin if (hw[idx] == 0) hs[idx] <= 0; else hw[idx] <= hw[idx] - 1'b1; end
            2'd2: begin hx[idx] <= hx[idx] + hv[idx]; hy[idx] <= hy[idx] + 12'sd8; end
            default: hx[idx] <= hx[idx] + hv[idx];
          endcase
          if (ov[idx]) begin
            if (ht[idx] == 2'd3) begin tele_f <= rnd[0] ? 2'd1 : 2'd2; hs[idx] <= 0; end
            else begin hit_f <= 1; if (ht[idx] != 2'd1) hs[idx] <= 0; end
          end
          if (hy[idx] > 12'sd480 || hx[idx] < -12'sd60 || hx[idx] > 12'sd660) hs[idx] <= 0;
        end
        idx <= idx + 1'b1;
      end else if (idx == NH) begin
        spawn = 1;
        if (pl) nt = 2'd1; else if (pm) nt = 2'd2; else if (pb) nt = 2'd3;
        else if (shard_go) nt = 2'd0; else spawn = 0;
        if (spawn && has_free) begin
          if (nt == 2'd1) pl <= 0; if (nt == 2'd2) pm <= 0; if (nt == 2'd3) pb <= 0;
          ht[f] <= nt; hs[f] <= (nt == 2'd3) ? 2'd2 : 2'd1; hy[f] <= 12'sd0;
          case (nt)
            2'd0: begin hx[f] <= {2'b0, rxp}; hw[f] <= ww_s; end
            2'd1: begin hx[f] <= {2'b0, rxp}; hw[f] <= ww_l; end
            2'd2: begin hx[f] <= {2'b0, rxp}; hw[f] <= ww_m; hv[f] <= rnd[20] ? 5'sd3 : -5'sd3; end
            default: begin hy[f] <= 12'sd80 + $signed({4'b0, rnd[8:1]});
              if (rnd[21]) begin hx[f] <= -12'sd40; hv[f] <= 5'sd5; end else begin hx[f] <= 12'sd640; hv[f] <= -5'sd5; end end
          endcase
        end
        idx <= idx + 1'b1;
      end else begin hit <= hit_f; tele <= tele_f; run <= 0; end
    end
  end
endmodule
