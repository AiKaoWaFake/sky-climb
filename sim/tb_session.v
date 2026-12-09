`timescale 1ns/1ps
// Session tests: menu flow, solo/multi, naming (DEL, blank default, 10-char limit), turn rotation, score banking,
// ranking with ties, pause -> main menu -> resume (Player 1), new game reset
module tb_session;
  reg clk = 0, rst = 1, frame_tick = 0, bc = 0, bu = 0, bd = 0, bl = 0, br = 0; always #5 clk = ~clk;
  wire [2:0] state, stage, ev, cur, n_players, next_player, cnt_sel, nidx; wire [9:0] x; wire signed [11:0] y; wire blink_vis; wire [2:0] hp;
  wire [15:0] sb, hb; wire fog, wa, ww, evw, menu_sel, mode_sel, pause_sel, session_valid, face_left, falling; wire signed [4:0] sdx; wire [6:0] eff;
  wire [119:0] px_f; wire [143:0] py_f; wire [23:0] pt_f; wire [11:0] pa_f; wire [29:0] ix_f; wire [35:0] iy_f; wire [11:0] it_f; wire [2:0] ia_f;
  wire [71:0] hx_f, hy_f; wire [11:0] ht_f, hs_f; wire [3:0] gcol; wire [1:0] grow; wire [79:0] nbuf, hud_name; wire [399:0] row_name_f;
  wire [79:0] row_bcd_f; wire [14:0] row_id_f; wire [4:0] row_valid, bgo;
  game_core dut(.clk(clk), .rst(rst), .frame_tick(frame_tick), .btnc_p(bc), .btnu_p(bu), .btnd_p(bd), .btnl_p(bl), .btnr_p(br),
    .btnl(1'b0), .btnr(1'b0), .tilt_t(7'sd0), .state(state), .x(x), .y(y), .blink_vis(blink_vis), .hp(hp), .score_bcd(sb), .hi_bcd(hb),
    .stage(stage), .ev(ev), .fog(fog), .shake_dx(sdx), .eff(eff), .warn_any(wa), .wind_warn(ww), .ev_warn(evw), .px_f(px_f), .py_f(py_f),
    .pt_f(pt_f), .pa_f(pa_f), .ix_f(ix_f), .iy_f(iy_f), .it_f(it_f), .ia_f(ia_f), .hx_f(hx_f), .hy_f(hy_f), .ht_f(ht_f), .hs_f(hs_f),
    .cur(cur), .n_players(n_players), .next_player(next_player), .menu_sel(menu_sel), .mode_sel(mode_sel), .pause_sel(pause_sel),
    .session_valid(session_valid), .cnt_sel(cnt_sel), .gcol(gcol), .grow(grow), .nbuf(nbuf), .nidx(nidx), .hud_name(hud_name),
    .row_name_f(row_name_f), .row_bcd_f(row_bcd_f), .row_id_f(row_id_f), .row_valid(row_valid), .bg_off(bgo), .face_left(face_left), .falling(falling));
  integer errs = 0, i;
  localparam MENU = 0, MODE = 1, COUNT = 2, NAME = 3, PLAY = 4, PAUSE = 5, DEAD = 6;
  task chk(input ok, input [8*64-1:0] n); begin if (ok) $display("PASS  %0s", n); else begin $display("FAIL  %0s", n); errs = errs + 1; end end endtask
  task C; begin @(negedge clk); bc = 1; @(negedge clk); bc = 0; repeat (3) @(posedge clk); end endtask
  task U; begin @(negedge clk); bu = 1; @(negedge clk); bu = 0; repeat (3) @(posedge clk); end endtask
  task D; begin @(negedge clk); bd = 1; @(negedge clk); bd = 0; repeat (3) @(posedge clk); end endtask
  task L; begin @(negedge clk); bl = 1; @(negedge clk); bl = 0; repeat (3) @(posedge clk); end endtask
  task R; begin @(negedge clk); br = 1; @(negedge clk); br = 0; repeat (3) @(posedge clk); end endtask
  task tick; begin @(negedge clk); frame_tick = 1; @(negedge clk); frame_tick = 0; repeat (40) @(posedge clk); end endtask
  task ticks(input integer n); integer j; begin for (j = 0; j < n; j = j + 1) tick; end endtask
  task kill; begin force dut.fell = 1'b1; tick; tick; release dut.fell; repeat (5) @(posedge clk); end endtask
  task goto_ok; begin U; L; end endtask                       // from (0,0) to the OK cell (row 3, col 9)
  function [79:0] nm(input integer p); nm = dut.pd.nm[p]; endfunction
  function [2:0] rid(input integer r); rid = row_id_f[3*r +: 3]; endfunction
  initial begin
    repeat (5) @(posedge clk); rst = 0; repeat (5) @(posedge clk);
    chk(state == MENU && !session_valid, "starts at main menu, no session");
    D; U; chk(menu_sel == 0, "RESUME cannot be selected without a session");
    C; chk(state == MODE && mode_sel == 0, "NEW GAME -> mode select, SOLO is the default");
    C; chk(state == NAME && n_players == 1, "SOLO -> name entry for one player");
    goto_ok; chk(gcol == 9 && grow == 3, "cursor wraps to the OK cell"); C;
    chk(state == PLAY && cur == 0 && nm(0) == "PLAYER 1  ", "blank solo name becomes PLAYER 1");
    ticks(3); dut.hsm.score = 14'd120; kill;
    chk(state == DEAD, "death -> DEAD state");
    ticks(200); chk(state == DEAD, "solo: no automatic player switch");
    C; chk(state == PLAY && cur == 0, "solo: BTNC restarts the same player");
    chk(dut.pd.base[0] == 120, "solo: finished run was banked (120)");
    // pause -> main menu -> resume
    ticks(2); U; chk(state == PAUSE, "BTNU pauses");
    D; chk(pause_sel == 1, "pause menu cursor moves to MAIN MENU");
    C; chk(state == MENU && session_valid && menu_sel == 1, "pause -> main menu keeps the session");
    C; chk(state == PLAY && cur == 0 && nm(0) == "PLAYER 1  " && dut.pd.base[0] == 120, "RESUME -> Player 1, name and score kept");
    // new game, multiplayer with 4 players
    U; D; C;  // pause then... (BTNU pause, BTND select, BTNC main menu)
    chk(state == MENU, "back at main menu");
    U; chk(menu_sel == 0, "cursor on NEW GAME"); C;
    chk(state == MODE && dut.pd.base[0] == 0 && nm(0) == "PLAYER 1  " && !session_valid, "NEW GAME clears scores and names");
    D; chk(mode_sel == 1, "MULTIPLAYER selected"); C;
    chk(state == COUNT && cnt_sel == 2, "player count starts at 2");
    R; R; chk(cnt_sel == 4, "count adjusted to 4"); C; chk(state == NAME && n_players == 4 && nidx == 0, "name entry for player 1 of 4");
    C; R; C; U; L; L; C;                                   // A, B, then OK
    chk(nidx == 1 && nm(0) == "AB        ", "player 1 named AB");
    C; U; L; L; C;                                          // A then DEL (cell 38)
    chk(nbuf == {10{8'h20}}, "DEL removes the last letter");
    R; C; chk(nidx == 2 && nm(1) == "PLAYER 2  ", "blank name becomes PLAYER 2");
    for (i = 0; i < 12; i = i + 1) C;
    chk(nbuf == "AAAAAAAAAA", "name limited to 10 characters");
    goto_ok; C; chk(nidx == 3 && nm(2) == "AAAAAAAAAA", "player 3 named with 10 characters");
    goto_ok; C; chk(state == PLAY && cur == 0 && nm(3) == "PLAYER 4  ", "last name blank -> PLAYER 4, game starts with Player 1");
    // turn rotation and scoreboard
    ticks(3); dut.hsm.score = 14'd100; kill; ticks(300); chk(state == DEAD, "multiplayer: death screen waits (no auto start)"); C; chk(state == PLAY && cur == 1, "P1 died + BTNC -> P2 plays");
    ticks(3); dut.hsm.score = 14'd300; kill; ticks(160); C; chk(state == PLAY && cur == 2, "P2 died -> P3");
    ticks(3); dut.hsm.score = 14'd200; kill; ticks(160); C; chk(state == PLAY && cur == 3, "P3 died -> P4");
    ticks(3); dut.hsm.score = 14'd300; kill; repeat (200) @(posedge clk);
    chk(state == DEAD && row_valid == 5'b01111, "only the 4 active players are shown");
    chk(rid(0) == 1 && rid(1) == 3 && rid(2) == 2 && rid(3) == 0, "descending order, tie (300) -> lower ID first");
    ticks(160); C; chk(state == PLAY && cur == 0, "after the last player the order loops back to P1");
    chk(dut.pd.base[0] == 100 && dut.pd.base[1] == 300 && dut.pd.base[2] == 200 && dut.pd.base[3] == 300, "scores kept between turns");
    ticks(3); dut.hsm.score = 14'd250; kill; ticks(160); C;
    chk(dut.pd.base[0] == 350 && cur == 1, "scores accumulate over laps (P1 = 350)");
    repeat (200) @(posedge clk); chk(rid(0) == 0 && rid(1) == 1 && rid(2) == 3 && rid(3) == 2, "ranking updates automatically (P1 now first)");
    // pause during P2's turn with a live score, back to menu, resume
    ticks(3); dut.hsm.score = 14'd40; ticks(1); U; chk(state == PAUSE, "pause in multiplayer");
    repeat (200) @(posedge clk); chk(rid(1) == 1, "live score shown while paused (P2 = 340 is ranked 2nd)");
    D; C; chk(state == MENU && dut.pd.base[1] == 340, "main menu banked the in-progress run (P2 = 340)");
    C; chk(state == PLAY && cur == 0, "RESUME returns to Player 1 in multiplayer");
    chk(nm(0) == "AB        " && nm(2) == "AAAAAAAAAA" && dut.pd.base[2] == 200 && n_players == 4, "names, scores and player count preserved");
    if (errs == 0) $display("ALL SESSION TESTS PASSED"); else $display("SESSION TESTS FAILED (%0d)", errs);
    $finish;
  end
endmodule
