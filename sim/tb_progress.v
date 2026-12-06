`timescale 1ns/1ps
// Difficulty scaling: score thresholds, platform gaps/coverage per level, event stacking limits, request rates
module tb_progress;
  reg clk = 0; always #5 clk = ~clk;
  integer errs = 0;
  task chk(input c, input [255:0] m); begin if (c) $display("PASS  %0s", m); else begin $display("FAIL  %0s", m); errs = errs + 1; end end endtask
  // ---- difficulty thresholds ----
  reg dinit = 1; reg [13:0] score = 0; wire [3:0] pl, hl; wire [1:0] smax;
  difficulty dif(.clk(clk), .init(dinit), .score(score), .pl(pl), .hl(hl), .smax(smax));
  // ---- platform manager at fixed level ----
  reg pinit = 1, ptick = 0, mix = 0; reg [3:0] lvl = 0; reg [31:0] rnd = 32'h1234567; reg [7:0] dd = 0;
  wire [119:0] px_f; wire [143:0] py_f; wire [23:0] pt_f; wire [11:0] pa_f; wire land, np_pulse; wire signed [11:0] land_y, np_y; wire [9:0] np_x;
  platform_mgr #(.NP(12)) plm(.clk(clk), .init(pinit), .tick(ptick), .d(dd), .rnd(rnd), .mix(mix), .lvl(lvl), .pl_x(10'd300),
    .prev_feet(12'sd0), .new_feet(12'sd0), .falling(1'b0), .land(land), .land_y(land_y), .np_pulse(np_pulse), .np_x(np_x), .np_y(np_y),
    .px_f(px_f), .py_f(py_f), .pt_f(pt_f), .pa_f(pa_f));
  always @(posedge clk) rnd <= {rnd[30:0], rnd[31] ^ rnd[21] ^ rnd[1] ^ rnd[0]};
  reg signed [11:0] ys [0:11]; reg signed [11:0] tmp; integer i, j, t, gmin_seen, gmax_seen, gap, worst_top, gsum, gcnt, brk_gap_max, lv;
  task sort_y; begin
    for (i = 0; i < 12; i = i + 1) ys[i] = py_f[i*12 +: 12];
    for (i = 0; i < 12; i = i + 1) for (j = 0; j < 11 - i; j = j + 1) if (ys[j] > ys[j+1]) begin tmp = ys[j]; ys[j] = ys[j+1]; ys[j+1] = tmp; end
  end endtask
  task run_level(input [3:0] L, input m); begin
    lvl = L; mix = m; pinit = 1; repeat (3) @(posedge clk); pinit = 0; dd = 20;
    gmin_seen = 999; gmax_seen = 0; worst_top = 0; gsum = 0; gcnt = 0;
    for (t = 0; t < 3000; t = t + 1) begin
      @(negedge clk); ptick = 1; @(negedge clk); ptick = 0; repeat (30) @(posedge clk); sort_y;
      if (t > 40) begin
        for (i = 0; i < 11; i = i + 1) if (ys[i] < 480) begin gap = ys[i+1] - ys[i]; if (gap < gmin_seen) gmin_seen = gap; if (gap > gmax_seen) gmax_seen = gap; gsum = gsum + gap; gcnt = gcnt + 1; end
        if (ys[0] > worst_top) worst_top = ys[0];
      end
    end
  end endtask
  // ---- event manager ----
  reg einit = 1, etick = 0; reg [3:0] ehl = 0; reg [1:0] esmax = 1; reg [31:0] ernd = 32'hACE1;
  wire [2:0] ev; wire [8:0] ev_f; wire [2:0] ev_wf; wire ewarn, fog, rev, rain, rl, rb, rm; wire signed [4:0] sdx;
  event_mgr evm(.clk(clk), .init(einit), .tick(etick), .rnd(ernd), .hl(ehl), .smax(esmax), .ev(ev), .ev_f(ev_f), .ev_wf(ev_wf), .warn(ewarn),
    .fog(fog), .shake_dx(sdx), .reversed(rev), .rain(rain), .rq_laser(rl), .rq_bird(rb), .rq_meteor(rm));
  always @(posedge clk) ernd <= {ernd[30:0], ernd[31] ^ ernd[21] ^ ernd[1] ^ ernd[0]};
  integer maxact, nact, dups, nl, nm, n; reg [2:0] a, b, c;
  task run_events(input [3:0] H, input [1:0] S, input integer ticks); begin
    ehl = H; esmax = S; einit = 1; repeat (3) @(posedge clk); einit = 0; maxact = 0; dups = 0; nl = 0; nm = 0;
    
    for (n = 0; n < ticks; n = n + 1) begin
      @(negedge clk); etick = 1; @(negedge clk); etick = 0;
      a = ev_f[2:0]; b = ev_f[5:3]; c = ev_f[8:6]; nact = (a != 0) + (b != 0) + (c != 0); if (nact > maxact) maxact = nact;
      if ((a != 0 && (a == b || a == c)) || (b != 0 && b == c)) dups = dups + 1;
      if (rl) nl = nl + 1; if (rm) nm = nm + 1;
      if (rl || rb || rm) begin end
    end
  end endtask
  initial begin
    repeat (4) @(posedge clk); dinit = 0;
    score = 799; repeat (3) @(posedge clk); chk(pl == 0, "platform level 0 below 800 points");
    score = 800; repeat (3) @(posedge clk); chk(pl == 1, "platform level rises at 800");
    score = 2900; repeat (40) @(posedge clk); chk(pl == 15, "platform level maxes at 15 by 2900");
    score = 9999; repeat (40) @(posedge clk); chk(pl == 15 && hl == 15, "levels saturate at 15");
    dinit = 1; score = 0; repeat (3) @(posedge clk); dinit = 0; repeat (3) @(posedge clk); chk(pl == 0 && hl == 0 && smax == 1, "levels reset at run start");
    score = 119; repeat (3) @(posedge clk); chk(hl == 0, "hazard level 0 before 120 points");
    score = 120; repeat (3) @(posedge clk); chk(hl == 1, "hazard level 1 at 120");
    score = 1499; repeat (40) @(posedge clk); chk(smax == 1, "events cannot stack below 1500");
    score = 1500; repeat (3) @(posedge clk); chk(smax == 2, "2 stacked events from 1500");
    score = 2500; repeat (3) @(posedge clk); chk(smax == 3, "3 stacked events from 2500");
    pinit = 1; repeat (3) @(posedge clk);
    run_level(0, 0); $display("lvl0 gaps %0d..%0d avg %0d, highest platform never lower than y=%0d", gmin_seen, gmax_seen, gsum / gcnt, worst_top);
    chk(gmin_seen >= 44 && gmax_seen <= 79, "level 0: gaps 44..79 px"); chk(worst_top < 100, "level 0: platforms always cover the top of the screen");
    begin : avg0 integer a0; a0 = gsum / gcnt;
    run_level(8, 0); $display("lvl8 gaps %0d..%0d avg %0d, top %0d", gmin_seen, gmax_seen, gsum / gcnt, worst_top); chk(gsum / gcnt > a0, "level 8 sparser than level 0"); end
    run_level(15, 0); $display("lvl15 gaps %0d..%0d avg %0d, top %0d", gmin_seen, gmax_seen, gsum / gcnt, worst_top);
    chk(gmin_seen >= 89 && gmax_seen <= 110, "level 15: gaps 89..110 px (jump height >= 130)"); chk(worst_top < 150, "level 15: top of screen still covered");
    run_level(15, 1); $display("lvl15 Clouds gaps %0d..%0d top %0d", gmin_seen, gmax_seen, worst_top); chk(gmax_seen <= 110, "Clouds (breakable) gaps stay reachable");
    run_events(0, 1, 6000); $display("hl0 smax1: max simultaneous %0d, laser requests %0d meteor %0d", maxact, nl, nm); chk(maxact == 1 && dups == 0, "smax 1: never two events");
    run_events(0, 3, 12000); chk(maxact <= 3 && dups == 0, "smax 3: at most 3 events, no duplicate types"); $display("smax3 hl0 max simultaneous %0d", maxact);
    run_events(15, 3, 12000); $display("hl15 smax3: max simultaneous %0d", maxact); chk(maxact == 3 && dups == 0, "hl15 smax3: three events overlap, never duplicates");
    run_events(15, 2, 12000); chk(maxact == 2 && dups == 0, "smax 2: exactly up to two at once");
        ehl = 0; esmax = 1; nl = 0; for (n = 0; n < 600; n = n + 1) begin evm.es[0] = 2; evm.ewt[0] = 0; evm.et[0] = 400; evm.es[1] = 0; evm.es[2] = 0; @(negedge clk); etick = 1; @(negedge clk); etick = 0; if (rl) nl = nl + 1; end
    $display("laser requests per 600 ticks: hl0 = %0d", nl);
    begin : cmp integer l0; l0 = nl; ehl = 15; nl = 0;
      for (n = 0; n < 600; n = n + 1) begin evm.es[0] = 2; evm.ewt[0] = 0; evm.et[0] = 400; evm.es[1] = 0; evm.es[2] = 0; @(negedge clk); etick = 1; @(negedge clk); etick = 0; if (rl) nl = nl + 1; end
      $display("laser requests per 600 ticks: hl15 = %0d", nl); chk(nl > 3 * l0, "laser request rate grows >3x from level 0 to 15"); end
    if (errs == 0) $display("ALL PROGRESS TESTS PASSED"); else $display("%0d PROGRESS TESTS FAILED", errs);
    $finish;
  end
endmodule
