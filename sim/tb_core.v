`timescale 1ns/1ps
// Self-checking game-logic testbench: a simple bot plays the game for many frames.
module tb_core;
  reg clk = 0, rst = 1, frame_tick = 0, btnc_p = 0, btnu_p = 0, btnl = 0, btnr = 0;
  always #5 clk = ~clk;
  wire [2:0] state; wire [9:0] x; wire signed [11:0] y; wire blink_vis; wire [2:0] hp;
  wire [15:0] sb, hb; wire [2:0] stage, ev; wire fog; wire signed [4:0] sdx; wire [6:0] eff; wire wa, ww, evw;
  wire [119:0] px_f; wire [143:0] py_f; wire [23:0] pt_f; wire [11:0] pa_f;
  wire [29:0] ix_f; wire [35:0] iy_f; wire [11:0] it_f; wire [2:0] ia_f; wire [71:0] hx_f, hy_f; wire [11:0] ht_f, hs_f;
  game_core dut(.clk(clk), .rst(rst), .frame_tick(frame_tick), .btnc_p(btnc_p), .btnu_p(btnu_p), .btnd_p(bd_p), .btnl_p(bl_p), .btnr_p(br_p), .btnl(btnl), .btnr(btnr), .tilt_t(7'sd0),
    .state(state), .x(x), .y(y), .blink_vis(blink_vis), .hp(hp), .score_bcd(sb), .hi_bcd(hb), .stage(stage), .ev(ev),
    .fog(fog), .shake_dx(sdx), .eff(eff), .warn_any(wa), .wind_warn(ww), .px_f(px_f), .py_f(py_f), .pt_f(pt_f), .pa_f(pa_f),
    .ix_f(ix_f), .iy_f(iy_f), .it_f(it_f), .ia_f(ia_f), .hx_f(hx_f), .hy_f(hy_f), .ht_f(ht_f), .hs_f(hs_f), .ev_warn(evw));
  reg bd_p = 0, bl_p = 0, br_p = 0;
  task pc; begin @(negedge clk); btnc_p = 1; @(negedge clk); btnc_p = 0; repeat (6) @(posedge clk); end endtask
  // MAIN MENU -> NEW GAME -> SOLO -> move cursor to OK -> blank name (PLAYER 1) -> gameplay
  task start_solo; begin pc; pc; @(negedge clk); btnu_p = 1; @(negedge clk); btnu_p = 0; repeat (6) @(posedge clk);
    @(negedge clk); bl_p = 1; @(negedge clk); bl_p = 0; repeat (6) @(posedge clk); pc; repeat (20) @(posedge clk); end endtask
  integer i, ticks = 0, bounces = 0, deaths = 0, errs = 0, maxscore = 0;
  integer stages_seen = 0, evs_seen = 0, items_seen = 0, hz_seen = 0, hpmin = 6, yminv = 999, ymaxv = -999;
  integer best, bd, dx, feet; reg [4:0] seen_st = 0; reg [7:0] seen_ev = 0; reg [3:0] seen_it = 0; reg [3:0] seen_hz = 0;
  reg signed [11:0] pyv;
  task do_tick; begin @(negedge clk); frame_tick = 1; @(negedge clk); frame_tick = 0; repeat (199) @(posedge clk); ticks = ticks + 1; end endtask
  task pulse_c; begin @(negedge clk); btnc_p = 1; @(negedge clk); btnc_p = 0; repeat (30) @(posedge clk); end endtask
  task pulse_u; begin @(negedge clk); btnu_p = 1; @(negedge clk); btnu_p = 0; repeat (5) @(posedge clk); end endtask
  // bot: steer toward the nearest platform below the feet (or the highest one if none)
  integer tgt = -1, bfeet, cdx;
  // on every bounce pick the next platform: 20..100 px higher than the one just used, horizontally closest
  task pick; begin
    tgt = -1; bd = 9999; bfeet = y + 24;
    for (i = 0; i < 8; i = i + 1) begin
      pyv = py_f[i*12 +: 12]; cdx = px_f[i*10 +: 10] + 32 - (x + 12); if (cdx < 0) cdx = -cdx;
      if (cdx > 320) cdx = 640 - cdx;
      if (pa_f[i] && pt_f[i*2 +: 2] != 2 && pyv <= bfeet - 20 && pyv >= bfeet - 100 && cdx < bd) begin bd = cdx; tgt = i; end
    end
  end endtask
  task bot; begin
    if (tgt >= 0 && pa_f[tgt]) begin
      dx = px_f[tgt*10 +: 10] + 32 - (x + 12);
      if (dx > 320) dx = dx - 640; else if (dx < -320) dx = dx + 640;
      btnl = (dx < -6); btnr = (dx > 6);
    end else begin btnl = 0; btnr = 0; end
  end endtask
  reg started = 0;
  always @(posedge clk) if (state == 4) started <= 1;
  always @(posedge clk) if (!rst && started) begin
    if (^{state, x, y, hp, stage, ev} === 1'bx) begin errs = errs + 1; if (errs < 5) $display("X detected at tick %0d", ticks); end
    if (dut.bounce) begin bounces = bounces + 1; end
    if (dut.bounce) pick;
    if (hp < hpmin) hpmin = hp;
    if (state == 4) begin if (y < yminv) yminv = y; if (y > ymaxv) ymaxv = y; end
    seen_st[stage] = 1; seen_ev[ev] = 1;
    for (i = 0; i < 3; i = i + 1) if (ia_f[i]) seen_it[0] = 1;
    for (i = 0; i < 6; i = i + 1) if (hs_f[i*2 +: 2] == 2) seen_hz[ht_f[i*2 +: 2]] = 1;
  end
  reg [1:0] pstate = 0;
  initial begin
    repeat (10) @(posedge clk); rst = 0; repeat (10) @(posedge clk);
    if (state !== 0) begin $display("FAIL: not in MENU after reset"); errs = errs + 1; end
    start_solo;
    if (state !== 4) begin $display("FAIL: BTNC did not start the game (state=%0d)", state); errs = errs + 1; end
    // pause test
    repeat (20) begin bot; do_tick; end
    pulse_u;
    if (state !== 5) begin $display("FAIL: BTNU did not pause"); errs = errs + 1; end
    begin : pz reg signed [11:0] y0; y0 = y; repeat (5) do_tick; if (y !== y0) begin $display("FAIL: game moved while paused"); errs = errs + 1; end end
    pulse_u;
    if (state !== 4) begin $display("FAIL: BTNU did not resume"); errs = errs + 1; end
    // long run with bot; restart on death
    repeat (30000) begin
      if (state == 4) begin bot; do_tick; end
      else if (state == 6) begin deaths = deaths + 1; if (deaths < 8) $display("death %0d at tick %0d: hp=%0d fell=%b y_pre=%0d score=%h ev=%0d stage=%0d", deaths, ticks, hp, dut.fell, dut.y_pre, sb, ev, stage); if (sb > maxscore) maxscore = sb; pulse_c; end
      else do_tick;
    end
    $display("ticks=%0d bounces=%0d deaths=%0d hpmin=%0d y_range=[%0d,%0d] stages_seen=%b events_seen=%b item_seen=%b hazards_seen=%b",
      ticks, bounces, deaths, hpmin, yminv, ymaxv, seen_st, seen_ev, seen_it[0], seen_hz);
    $display("score_bcd=%h hi_bcd=%h", sb, hb);
    if (errs == 0) $display("PASS"); else $display("FAIL errs=%0d", errs);
    $finish;
  end
endmodule
