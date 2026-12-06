// All game logic (no VGA / board I/O): session FSM, shared player data, scoreboard, RNG, player, platforms,
// stages, items, hazards, events, HP/score
module game_core #(parameter NP = 12, parameter NH = 6)(
  input clk, input rst, input frame_tick,
  input btnc_p, input btnu_p, input btnd_p, input btnl_p, input btnr_p, input btnl, input btnr, input signed [6:0] tilt_t,
  output [2:0] state, output [9:0] x, output signed [11:0] y, output blink_vis, output [2:0] hp,
  output [15:0] score_bcd, output [15:0] hi_bcd, output [2:0] stage, output [2:0] ev,
  output fog, output signed [4:0] shake_dx, output [6:0] eff, output warn_any, output wind_warn, output ev_warn,
  output [NP*10-1:0] px_f, output [NP*12-1:0] py_f, output [NP*2-1:0] pt_f, output [NP-1:0] pa_f,
  output [29:0] ix_f, output [35:0] iy_f, output [11:0] it_f, output [2:0] ia_f,
  output [NH*12-1:0] hx_f, output [NH*12-1:0] hy_f, output [NH*2-1:0] ht_f, output [NH*2-1:0] hs_f,
  output [8:0] ev_f, output [2:0] ev_wf,
  // session / UI
  output [2:0] cur, output [2:0] n_players, output [2:0] next_player, output menu_sel, output mode_sel, output pause_sel,
  output session_valid, output [2:0] cnt_sel, output [3:0] gcol, output [1:0] grow, output [79:0] nbuf, output [2:0] nidx,
  output [79:0] hud_name, output [399:0] row_name_f, output [79:0] row_bcd_f, output [14:0] row_id_f, output [4:0] row_valid,
  output [4:0] bg_off, output face_left, output falling);
  wire game_tick, game_init, dead, tick_d;
  reg tick_q; always @(posedge clk) tick_q <= game_tick;  assign tick_d = tick_q;
  wire [31:0] rnd;
  lfsr_rng rng(.clk(clk), .rst(rst), .en(state != 3'd5), .rnd(rnd));
  // ---- session (menus, names, turns) and shared player data ----
  wire commit, new_game, bank; wire [2:0] commit_idx, bank_idx; wire [79:0] commit_name; wire [13:0] bank_val, run_score;
  session_ctrl ses(.clk(clk), .rst(rst), .frame_tick(frame_tick), .btnc(btnc_p), .btnu(btnu_p), .btnd(btnd_p), .btnl(btnl_p), .btnr(btnr_p),
    .dead(dead), .run_score(run_score), .state(state), .game_tick(game_tick), .game_init(game_init), .cur(cur), .n_players(n_players),
    .next_player(next_player), .menu_sel(menu_sel), .mode_sel(mode_sel), .pause_sel(pause_sel), .session_valid(session_valid),
    .cnt_sel(cnt_sel), .gcol(gcol), .grow(grow), .nbuf(nbuf), .nlen(), .nidx(nidx), .commit(commit), .commit_idx(commit_idx),
    .commit_name(commit_name), .new_game(new_game), .bank(bank), .bank_idx(bank_idx), .bank_val(bank_val));
  wire [399:0] names_f; wire [69:0] base_f;
  player_data pd(.clk(clk), .rst(rst), .new_game(new_game), .commit(commit), .commit_idx(commit_idx), .commit_name(commit_name),
    .bank(bank), .bank_idx(bank_idx), .bank_val(bank_val), .names_f(names_f), .base_f(base_f));
  scoreboard sb(.clk(clk), .frame_tick(frame_tick), .n_players(n_players), .cur(cur), .live_en(state == 3'd4 || state == 3'd5),
    .run_score(run_score), .names_f(names_f), .base_f(base_f), .row_name_f(row_name_f), .row_bcd_f(row_bcd_f),
    .row_id_f(row_id_f), .row_valid(row_valid));
  assign hud_name = names_f[80*cur +: 80];
  // ---- stage + events ----
  wire [4:0] g, acc, dec; wire signed [5:0] wind; wire mix, shard_en;
  wire reversed, rain, rq_laser, rq_bird, rq_meteor;
  wire [7:0] d;
  stage_mgr stg(.clk(clk), .init(game_init), .tick(tick_d), .d(d), .rnd(rnd), .stage(stage), .g(g), .acc(acc), .dec(dec),
    .wind(wind), .wind_warn(wind_warn), .mix(mix), .shard_en(shard_en));
  wire [3:0] pl_lvl, hz_lvl; wire [1:0] ev_max;
  difficulty dif(.clk(clk), .init(game_init), .score(run_score), .pl(pl_lvl), .hl(hz_lvl), .smax(ev_max));
  event_mgr evm(.clk(clk), .init(game_init), .tick(tick_d), .rnd(rnd), .hl(hz_lvl), .smax(ev_max), .ev(ev), .ev_f(ev_f), .ev_wf(ev_wf), .warn(ev_warn), .fog(fog),
    .shake_dx(shake_dx), .reversed(reversed), .rain(rain), .rq_laser(rq_laser), .rq_bird(rq_bird), .rq_meteor(rq_meteor));
  // ---- player ----
  wire signed [9:0] v0; wire jet, para, star, x2, shield; wire land, bounce, fell;
  wire signed [11:0] land_y, y_pre, feet_prev, feet_new; wire [1:0] tele;
  player_ctrl pc(.clk(clk), .init(game_init), .tick(game_tick), .btnl(btnl), .btnr(btnr), .tilt_t(tilt_t), .reversed(reversed),
    .g(g), .acc(acc), .dec(dec), .wind(wind), .v0(v0), .jet(jet), .para(para), .land(land), .land_y(land_y), .tele(tele),
    .x(x), .y(y), .y_pre(y_pre), .feet_prev(feet_prev), .feet_new(feet_new), .falling(falling), .d(d),
    .bounce(bounce), .fell(fell), .face_left(face_left));
  wire np_pulse; wire [9:0] np_x; wire signed [11:0] np_y;
  platform_mgr #(.NP(NP)) plm(.clk(clk), .init(game_init), .tick(tick_d), .d(d), .rnd(rnd), .mix(mix), .lvl(pl_lvl), .pl_x(x),
    .prev_feet(feet_prev), .new_feet(feet_new), .falling(falling), .land(land), .land_y(land_y),
    .np_pulse(np_pulse), .np_x(np_x), .np_y(np_y), .px_f(px_f), .py_f(py_f), .pt_f(pt_f), .pa_f(pa_f));
  wire [1:0] hp_add; wire shield_use;
  powerup_mgr pum(.clk(clk), .init(game_init), .tick(tick_d), .d(d), .rnd(rnd), .rain(rain), .np_pulse(np_pulse),
    .np_x(np_x), .np_y(np_y), .pl_x(x), .pl_y(y_pre), .shield_use(shield_use), .bounce_used(bounce),
    .hp_add(hp_add), .v0(v0), .jet(jet), .para(para), .star(star), .x2(x2), .shield(shield), .eff(eff),
    .ix_f(ix_f), .iy_f(iy_f), .it_f(it_f), .ia_f(ia_f));
  wire hit;
  hazard_mgr #(.NH(NH)) hzm(.clk(clk), .init(game_init), .tick(tick_d), .rnd(rnd), .shard_en(shard_en), .hl(hz_lvl), .rq_laser(rq_laser),
    .rq_bird(rq_bird), .rq_meteor(rq_meteor), .pl_x(x), .pl_y(y), .hit(hit), .tele(tele), .any_warn(warn_any),
    .hx_f(hx_f), .hy_f(hy_f), .ht_f(ht_f), .hs_f(hs_f));
  hp_score_mgr hsm(.clk(clk), .rst(rst), .init(game_init), .tick(tick_d), .frame_tick(frame_tick), .hit(hit),
    .hp_add(hp_add), .shield(shield), .star(star), .x2(x2), .fell(fell), .d(d), .hp(hp), .shield_use(shield_use),
    .dead(dead), .blink_vis(blink_vis), .score_bcd(score_bcd), .hi_bcd(hi_bcd), .score_bin(run_score));
  // slow background parallax (half of the climb speed)
  reg [7:0] bgacc; always @(posedge clk) if (game_init) bgacc <= 0; else if (tick_d) bgacc <= bgacc + d;
  assign bg_off = bgacc[5:1];
endmodule
