`timescale 1ns/1ps
// Directed checks: damage/blink/shield, item pickups, jetpack, glacier slide, wind, pause
module tb_directed;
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
  integer errs = 0, k, xa, xb, ya, yb, dmin;
  task tick; begin @(negedge clk); frame_tick = 1; @(negedge clk); frame_tick = 0; repeat (60) @(posedge clk); end endtask
  task ticks(input integer n); integer j; begin for (j = 0; j < n; j = j + 1) tick; end endtask
  task chk(input ok, input [8*44-1:0] name); begin if (ok) $display("PASS  %0s", name); else begin $display("FAIL  %0s", name); errs = errs + 1; end end endtask
  task start; begin start_solo; end endtask
  task place_hazard(input [1:0] t); begin
    dut.hzm.ht[0] = t; dut.hzm.hs[0] = 2; dut.hzm.hx[0] = x; dut.hzm.hy[0] = y; dut.hzm.hw[0] = 10; dut.hzm.hv[0] = 0;
  end endtask
  initial begin
    repeat (5) @(posedge clk); rst = 0; repeat (5) @(posedge clk);
    start; chk(state == 4, "menu flow starts a solo game");
    // keep far hazards/events out of the way
    force dut.evm.cd = 11'd2000; force dut.fell = 1'b0;
    // --- damage, blink, shield
    ticks(2); place_hazard(0); ticks(2);
    chk(hp == 4, "ice shard costs 1 HP (2 half-hearts)");
    place_hazard(0); ticks(2); chk(hp == 4, "no second hit during invincibility blink");
    ticks(100); place_hazard(2); ticks(2); chk(hp == 2, "meteor hit after blink");
    ticks(100); force dut.pum.shield = 1'b1; #1; release dut.pum.shield; dut.pum.shield = 1'b1;
    place_hazard(1); ticks(2); chk(hp == 2 && dut.pum.shield == 0, "shield absorbs a hit");
    ticks(100); place_hazard(1); ticks(2); chk(hp == 0 && state == 6, "last HP lost -> DEAD state");
    pc; repeat (20) @(posedge clk); chk(state == 6, "BTNC ignored in the first 0.5 s"); ticks(31); pc; repeat (20) @(posedge clk); chk(state == 4 && hp == 6, "restart restores 3 HP");
    // --- items
    ticks(3); dut.hsm.hp = 3'd2;
    dut.pum.it[0] = 1; dut.pum.ix[0] = x; dut.pum.iy[0] = y; dut.pum.ia[0] = 1; ticks(2); chk(hp == 3, "HP potion restores 0.5 HP");
    dut.pum.it[1] = 2; dut.pum.ix[1] = x; dut.pum.iy[1] = y; dut.pum.ia[1] = 1; ticks(2); chk(hp == 5, "heart container gives +1 HP");
    dut.pum.it[2] = 3; dut.pum.ix[2] = x; dut.pum.iy[2] = y; dut.pum.ia[2] = 1; ticks(2); chk(dut.pum.boost == 1 && dut.pum.v0 == -352, "jump boost sets stronger bounce");
    dut.pum.it[0] = 5; dut.pum.ix[0] = x; dut.pum.iy[0] = y; dut.pum.ia[0] = 1; ya = y; ticks(2);
    chk(dut.pum.jet_t > 100, "jetpack timer starts"); ticks(20); chk(dut.pc.y_pre < ya || dut.pc.d > 0 || y == 200, "jetpack lifts the player");
    // --- glacier vs normal horizontal motion
    ticks(150); release dut.evm.cd; force dut.evm.cd = 11'd2000;
    force dut.stg.stage = 3'd0; btnr = 1; ticks(15); btnr = 0; xa = x; ticks(1); xb = x; ticks(8); k = x - xb; ticks(0);
    chk(k <= 1, "normal stage: stops quickly after releasing button");
    force dut.stg.stage = 3'd4; btnr = 1; ticks(15); btnr = 0; xa = x; ticks(10); xb = x;
    chk((xb - xa) > 20, "glacier stage: player keeps sliding after release");
    // --- wind
    force dut.stg.stage = 3'd3; release dut.stg.wind; ticks(2); dut.stg.wph = 2; dut.stg.wt = 60; dut.stg.wind = 6'sd6;
    btnr = 0; xa = x; ticks(20); chk((x - xa) > 15 || (xa - x) > 15, "stormy stage: wind pushes the player");
    // --- pause freezes the game
    release dut.stg.stage; @(negedge clk); btnu_p = 1; @(negedge clk); btnu_p = 0; repeat (5) @(posedge clk);
    ya = y; xa = x; ticks(10); chk(state == 5 && y == ya && x == xa, "pause freezes the game");
    @(negedge clk); btnu_p = 1; @(negedge clk); btnu_p = 0; repeat (5) @(posedge clk); chk(state == 4, "resume works");
    if (errs == 0) $display("ALL DIRECTED TESTS PASSED"); else $display("SOME TESTS FAILED (%0d)", errs);
    $finish;
  end
endmodule
