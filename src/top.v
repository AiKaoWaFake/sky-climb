// Sky Climb: Doodle Jump reimagined. Nexys A7-100T top level (Verilog, single 100 MHz clock domain)
module top #(parameter DEB = 20)(
  input CLK100MHZ, input CPU_RESETN, input BTNC, input BTNU, input BTNL, input BTNR, input BTND, input SW0, input SW1, input SW2,
  input ACL_MISO, output ACL_MOSI, output ACL_SCLK, output ACL_CSN,
  output [15:0] LED, output [6:0] SEG, output DP, output [7:0] AN,
  output [3:0] VGA_R, output [3:0] VGA_G, output [3:0] VGA_B, output VGA_HS, output VGA_VS);
  wire clk = CLK100MHZ;
  reg [2:0] rs = 3'b000; always @(posedge clk) rs <= {rs[1:0], CPU_RESETN};
  wire rst = ~rs[2];
  // inputs
  wire btnl, btnr, btnc_l, btnu_l, btnc_p, btnu_p, btnl_p, btnr_p;
  input_debounce #(DEB) dl(clk, rst, BTNL, btnl, btnl_p);
  input_debounce #(DEB) dr(clk, rst, BTNR, btnr, btnr_p);
  input_debounce #(DEB) dc(clk, rst, BTNC, btnc_l, btnc_p);
  input_debounce #(DEB) du(clk, rst, BTNU, btnu_l, btnu_p);
  // accelerometer tilt control (BTND = calibrate neutral position, SW0 = invert direction)
  wire btnd_l, btnd_p; wire signed [7:0] ax, ay; wire avalid; wire signed [6:0] tilt_t;
  input_debounce #(DEB) dd(clk, rst, BTND, btnd_l, btnd_p);
  accel_spi acl(.clk(clk), .rst(rst), .sclk(ACL_SCLK), .csn(ACL_CSN), .mosi(ACL_MOSI), .miso(ACL_MISO), .ax(ax), .ay(ay), .valid(avalid));
  reg [2:0] st_d; always @(posedge clk) st_d <= state; wire enter_play = (state == 3'd4) && (st_d != 3'd4); // auto-calibrate when play starts
  tilt_ctrl tc(.clk(clk), .rst(rst), .ax(ax), .ay(ay), .axis_y(SW1), .calib((btnd_p & (state == 3'd4)) | enter_play), .invert(SW0), .target(tilt_t));
  // video timing
  wire pix_en, hs, vs, video_on, frame_tick; wire [9:0] vx, vy;
  clock_gen cg(.clk(clk), .rst(rst), .pix_en(pix_en));
  vga_sync vga(.clk(clk), .rst(rst), .pix_en(pix_en), .hsync(hs), .vsync(vs), .x(vx), .y(vy), .video_on(video_on), .frame_tick(frame_tick));
  // game
  wire [2:0] state, stage, ev, hp, cur, n_players, next_player, cnt_sel, nidx; wire [9:0] x; wire signed [11:0] y; wire blink_vis;
  wire [15:0] sb, hb; wire fog, warn_any, wind_warn, ev_warn, menu_sel, mode_sel, pause_sel, session_valid, face_left, falling;
  wire signed [4:0] shake_dx; wire [6:0] eff; wire [3:0] gcol; wire [1:0] grow; wire [79:0] nbuf, hud_name; wire [4:0] bg_off;
  wire [119:0] px_f; wire [143:0] py_f; wire [23:0] pt_f; wire [11:0] pa_f;
  wire [29:0] ix_f; wire [35:0] iy_f; wire [11:0] it_f; wire [2:0] ia_f; wire [71:0] hx_f, hy_f; wire [11:0] ht_f, hs_f; wire [8:0] ev_f; wire [2:0] ev_wf;
  wire [399:0] row_name_f; wire [79:0] row_bcd_f; wire [14:0] row_id_f; wire [4:0] row_valid;
  game_core core(.clk(clk), .rst(rst), .frame_tick(frame_tick), .btnc_p(btnc_p), .btnu_p(btnu_p), .btnd_p(btnd_p), .btnl_p(btnl_p), .btnr_p(btnr_p),
    .btnl(btnl), .btnr(btnr), .tilt_t(tilt_t), .state(state), .x(x), .y(y), .blink_vis(blink_vis), .hp(hp), .score_bcd(sb), .hi_bcd(hb),
    .stage(stage), .ev(ev), .ev_f(ev_f), .ev_wf(ev_wf), .fog(fog), .shake_dx(shake_dx), .eff(eff), .warn_any(warn_any), .wind_warn(wind_warn), .ev_warn(ev_warn),
    .px_f(px_f), .py_f(py_f), .pt_f(pt_f), .pa_f(pa_f), .ix_f(ix_f), .iy_f(iy_f), .it_f(it_f), .ia_f(ia_f),
    .hx_f(hx_f), .hy_f(hy_f), .ht_f(ht_f), .hs_f(hs_f), .cur(cur), .n_players(n_players), .next_player(next_player),
    .menu_sel(menu_sel), .mode_sel(mode_sel), .pause_sel(pause_sel), .session_valid(session_valid), .cnt_sel(cnt_sel), .gcol(gcol),
    .grow(grow), .nbuf(nbuf), .nidx(nidx), .hud_name(hud_name), .row_name_f(row_name_f), .row_bcd_f(row_bcd_f), .row_id_f(row_id_f),
    .row_valid(row_valid), .bg_off(bg_off), .face_left(face_left), .falling(falling));
  // warning flash (any hazard / event / wind warning)
  reg [3:0] fcnt = 0; always @(posedge clk) if (frame_tick) fcnt <= fcnt + 1'b1;
  wire flash = fcnt[3];
  wire warn_on = flash & (warn_any | wind_warn);
  // display
  wire [11:0] rgb; wire hs_o, vs_o;
  renderer rend(.clk(clk), .pix_en(pix_en), .px(vx), .py(vy), .video_on(video_on), .hs_i(hs), .vs_i(vs), .state(state), .pl_x(x), .pl_y(y),
    .blink_vis(blink_vis), .hp(hp), .sb(sb), .hb(hb), .stage(stage), .fog(fog), .shake_dx(shake_dx), .eff(eff), .warn_on(warn_on),
    .flash(flash), .ev_f(ev_f), .ev_wf(ev_wf), .px_f(px_f), .py_f(py_f), .pt_f(pt_f), .pa_f(pa_f), .ix_f(ix_f), .iy_f(iy_f), .it_f(it_f),
    .ia_f(ia_f), .hx_f(hx_f), .hy_f(hy_f), .ht_f(ht_f), .hs_f(hs_f), .cur(cur), .n_players(n_players), .next_player(next_player),
    .menu_sel(menu_sel), .mode_sel(mode_sel), .pause_sel(pause_sel), .session_valid(session_valid), .cnt_sel(cnt_sel), .gcol(gcol),
    .grow(grow), .nbuf(nbuf), .nidx(nidx), .hud_name(hud_name), .row_name_f(row_name_f), .row_bcd_f(row_bcd_f), .row_id_f(row_id_f),
    .row_valid(row_valid), .bg_off(bg_off), .face_left(face_left), .falling(falling), .rgb(rgb), .hs_o(hs_o), .vs_o(vs_o));
  assign VGA_R = rgb[11:8]; assign VGA_G = rgb[7:4]; assign VGA_B = rgb[3:0]; assign VGA_HS = hs_o; assign VGA_VS = vs_o;
  seg7_driver sev(.clk(clk), .left(hb), .right(sb), .seg(SEG), .an(AN)); assign DP = 1'b1;
  // LEDs: [6:0] active effects, [7] wind warning, [8] event warning, [9] hazard warning, [15:10] HP (half-hearts)
  wire [15:0] led_game;
  led_driver leds(.eff(eff), .flash(flash), .wind_warn(wind_warn), .ev_warn(ev_warn), .hz_warn(warn_any), .hp(hp), .led(led_game));
  assign LED = SW2 ? {ay, ax} : led_game;     // SW2 = debug: LEDs show the raw accelerometer Y (left byte) and X (right byte)
endmodule

module led_driver(input [6:0] eff, input flash, input wind_warn, input ev_warn, input hz_warn, input [2:0] hp, output [15:0] led);
  assign led = {(hp > 3'd5), (hp > 3'd4), (hp > 3'd3), (hp > 3'd2), (hp > 3'd1), (hp > 3'd0),
                flash & hz_warn, flash & ev_warn, flash & wind_warn, eff};
endmodule
