// Random events with warning + cooldown. Up to 3 events can run at once (smax from difficulty.v: 1 below score 1500, 2 from 1500, 3 from 2500).
// ev types: 1 fog, 2 alien lasers, 3 bird flock, 4 meteor shower, 5 earthquake, 6 reversed controls, 7 bonus rain
// hl (0..15) = hazard intensity: spawn requests come faster and events start sooner after each other.
module event_mgr(input clk, input init, input tick, input [31:0] rnd, input [3:0] hl, input [1:0] smax,
  output [2:0] ev, output [8:0] ev_f, output [2:0] ev_wf, output warn, output fog, output signed [4:0] shake_dx,
  output reversed, output rain, output reg rq_laser, output reg rq_bird, output reg rq_meteor);
  reg [2:0] es [0:2]; reg [6:0] ewt [0:2]; reg [8:0] et [0:2];
  reg [10:0] cd; reg [6:0] fc, lc, bc, mc;
  wire [2:0] pick = (rnd[10:8] == 0) ? 3'd7 : rnd[10:8];
  reg [8:0] dur;
  always @* case (pick) 3'd1, 3'd2: dur = 9'd420; 3'd3, 3'd6, 3'd7: dur = 9'd360; 3'd4: dur = 9'd300; default: dur = 9'd240; endcase
  genvar gi;
  generate for (gi = 0; gi < 3; gi = gi + 1) begin : S
    assign ev_f[gi*3 +: 3] = es[gi]; assign ev_wf[gi] = (es[gi] != 0) && (ewt[gi] != 0);
  end endgenerate
  assign ev = (es[0] != 0) ? es[0] : (es[1] != 0) ? es[1] : es[2];
  assign warn = ev_wf[0] | ev_wf[1] | ev_wf[2];
  function ta(input [2:0] t, input [2:0] e0, input [6:0] w0, input [2:0] e1, input [6:0] w1, input [2:0] e2, input [6:0] w2);
    ta = (e0 == t && w0 == 0) || (e1 == t && w1 == 0) || (e2 == t && w2 == 0);
  endfunction
  wire a_fog = ta(3'd1, es[0], ewt[0], es[1], ewt[1], es[2], ewt[2]), a_las = ta(3'd2, es[0], ewt[0], es[1], ewt[1], es[2], ewt[2]),
       a_bir = ta(3'd3, es[0], ewt[0], es[1], ewt[1], es[2], ewt[2]), a_met = ta(3'd4, es[0], ewt[0], es[1], ewt[1], es[2], ewt[2]),
       a_qk  = ta(3'd5, es[0], ewt[0], es[1], ewt[1], es[2], ewt[2]), a_rev = ta(3'd6, es[0], ewt[0], es[1], ewt[1], es[2], ewt[2]),
       a_rn  = ta(3'd7, es[0], ewt[0], es[1], ewt[1], es[2], ewt[2]);
  assign fog = a_fog; assign reversed = a_rev; assign rain = a_rn;
  assign shake_dx = a_qk ? (fc[1] ? 5'sd5 : -5'sd5) : 5'sd0;
  wire [1:0] nact = (es[0] != 0) + (es[1] != 0) + (es[2] != 0);
  wire dup = (pick == es[0]) || (pick == es[1]) || (pick == es[2]);
  wire [2:0] fs = (es[0] == 0) ? 3'd0 : (es[1] == 0) ? 3'd1 : 3'd2;
  wire [6:0] iv_l = 7'd100 - {1'b0, hl, 2'b0} - {3'b0, hl};              // laser / bird request interval: 100 .. 25 ticks
  wire [6:0] iv_m = 7'd32 - {3'b0, hl} - {4'b0, hl[3:1]};                // meteor request interval: 32 .. 10 ticks
  wire [10:0] cd_1 = 11'd900 + rnd[9:0] - {2'b0, hl, 5'b0} - {3'b0, hl, 4'b0};   // single events: next one after 900..1923 - 48*hl ticks
  wire [10:0] cd_s = 11'd300 + rnd[8:0] - {4'b0, hl, 3'b0} - ((smax == 2'd3) ? 11'd100 : 11'd0);   // stacking allowed: events start much closer together
  wire [10:0] cd_n = (smax > 2'd1) ? cd_s : cd_1;
  always @(posedge clk) begin
    rq_laser <= 0; rq_bird <= 0; rq_meteor <= 0;
    if (init) begin
      es[0] <= 0; es[1] <= 0; es[2] <= 0; cd <= 11'd900; fc <= 0; lc <= 0; bc <= 0; mc <= 0;
      ewt[0] <= 0; ewt[1] <= 0; ewt[2] <= 0; et[0] <= 0; et[1] <= 0; et[2] <= 0;
    end else if (tick) begin : T
      integer i;
      fc <= fc + 1'b1;
      for (i = 0; i < 3; i = i + 1) if (es[i] != 0) begin
        if (ewt[i] != 0) ewt[i] <= ewt[i] - 1'b1;
        else if (et[i] == 0) es[i] <= 0;
        else et[i] <= et[i] - 1'b1;
      end
      if (nact < smax) begin
        if (cd == 0) begin
          if (!dup) begin es[fs] <= pick; et[fs] <= dur; ewt[fs] <= 7'd60; cd <= cd_n; end
        end else cd <= cd - 1'b1;
      end
      if (a_las) begin if (lc == 0) begin rq_laser <= 1; lc <= iv_l; end else lc <= lc - 1'b1; end else lc <= 0;
      if (a_bir) begin if (bc == 0) begin rq_bird <= 1; bc <= iv_l; end else bc <= bc - 1'b1; end else bc <= 0;
      if (a_met) begin if (mc == 0) begin rq_meteor <= 1; mc <= iv_m; end else mc <= mc - 1'b1; end else mc <= 0;
    end
  end
endmodule
