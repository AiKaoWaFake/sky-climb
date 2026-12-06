// Pixel renderer. Stage 1: geometry flags and ROM addresses (registered). Stage 2: sprite/character/background ROM
// reads (block RAM) and naming-grid glyphs. Final priority mux is sampled once per pixel (pix_en).
// Sprites come from spr16.mem (16x16, ids 0..20), char.mem (24x24 x 2 frames), bg.mem (32x32 tile per stage); see README.
module renderer #(parameter NP = 12, parameter NH = 6)(
  input clk, input pix_en, input [9:0] px, input [9:0] py, input video_on, input hs_i, input vs_i, input [2:0] state,
  input [9:0] pl_x, input signed [11:0] pl_y, input blink_vis, input [2:0] hp, input [15:0] sb, input [15:0] hb,
  input [2:0] stage, input fog, input signed [4:0] shake_dx, input [6:0] eff, input warn_on, input flash,
  input [8:0] ev_f, input [2:0] ev_wf,
  input [NP*10-1:0] px_f, input [NP*12-1:0] py_f, input [NP*2-1:0] pt_f, input [NP-1:0] pa_f,
  input [29:0] ix_f, input [35:0] iy_f, input [11:0] it_f, input [2:0] ia_f,
  input [NH*12-1:0] hx_f, input [NH*12-1:0] hy_f, input [NH*2-1:0] ht_f, input [NH*2-1:0] hs_f,
  input [2:0] cur, input [2:0] n_players, input [2:0] next_player, input menu_sel, input mode_sel, input pause_sel,
  input session_valid, input [2:0] cnt_sel, input [3:0] gcol, input [1:0] grow, input [79:0] nbuf, input [2:0] nidx,
  input [79:0] hud_name, input [399:0] row_name_f, input [79:0] row_bcd_f, input [14:0] row_id_f, input [4:0] row_valid,
  input [4:0] bg_off, input face_left, input falling,
  output reg [11:0] rgb, output reg hs_o, output reg vs_o);
  localparam ST_MENU = 3'd0, ST_MODE = 3'd1, ST_COUNT = 3'd2, ST_NAME = 3'd3, ST_PLAY = 3'd4, ST_PAUSE = 3'd5, ST_DEAD = 3'd6;
  localparam NS = 24;
  wire in_play = (state == ST_PLAY);
  // =============== text slots (layout table per screen) ===============
  localparam [103:0] S_SKY = {"SKY CLIMB", 32'd0}, S_SEL = {"SELECT MODE", 16'd0}, S_PLS = {"PLAYERS", 48'd0}, S_ENT = {"ENTER NAME", 24'd0},
    S_PAU = {"PAUSED", 56'd0}, S_GO = {"GAME OVER", 32'd0}, S_NEW = {"NEW GAME", 40'd0}, S_RES = {"RESUME", 56'd0}, S_SOLO = {"SOLO", 72'd0},
    S_MULTI = {"MULTIPLAYER", 16'd0}, S_CONT = {"CONTINUE", 40'd0}, S_MM = {"MAIN MENU", 32'd0}, S_CUR = {">", 96'd0},
    S_PRESS = {"PRESS BTNC", 24'd0}, S_SCORE = {"SCORE", 64'd0}, S_HI = {"HI", 88'd0};
  localparam [11:0] C_GOLD = 12'hFD2, C_WHITE = 12'hFFF, C_CYAN = 12'h4FF, C_GRAY = 12'h777;
  localparam [55:0] N0 = "GRASS  ", N1 = "CLOUDS ", N2 = "SPACE  ", N3 = "STORM  ", N4 = "GLACIER";
  wire [55:0] sname = (stage == 0) ? N0 : (stage == 1) ? N1 : (stage == 2) ? N2 : (stage == 3) ? N3 : N4;
  wire [103:0] w_sname = {sname, 48'd0}, w_hud = {hud_name, 24'd0};
  wire [103:0] w_sdig = {4'h3, sb[15:12], 4'h3, sb[11:8], 4'h3, sb[7:4], 4'h3, sb[3:0], 72'd0};
  wire [103:0] w_hdig = {4'h3, hb[15:12], 4'h3, hb[11:8], 4'h3, hb[7:4], 4'h3, hb[3:0], 72'd0};
  wire [103:0] w_cnt = {8'h3C, 8'h20, 8'h30 + {5'b0, cnt_sel}, 8'h20, 8'h3E, 64'd0};
  wire [103:0] w_plab = {"PLAYER ", 8'h31 + {5'b0, nidx}, 40'd0};
  wire [103:0] w_next = {"NEXT PLAYER ", 8'h31 + {5'b0, next_player}};
  wire [103:0] w_best = {"BEST ", 4'h3, hb[15:12], 4'h3, hb[11:8], 4'h3, hb[7:4], 4'h3, hb[3:0], 32'd0};
  wire [79:0] nshow; genvar k;
  generate for (k = 0; k < 10; k = k + 1) begin : NS_
    assign nshow[8*k +: 8] = (nbuf[8*k +: 8] == 8'h20) ? 8'h5F : nbuf[8*k +: 8];
  end endgenerate
  wire [103:0] w_nbuf = {nshow, 24'd0};
  wire [11:0] hudcol = (stage == 3'd2 || stage == 3'd3) ? 12'hFFF : 12'h013;
  reg [NS-1:0] sen; reg [NS*10-1:0] sx, sy; reg [NS*2-1:0] ssh; reg [NS*4-1:0] sln; reg [NS*104-1:0] sstr; reg [NS*12-1:0] scol;
  `define SLOT(K, X, Y, SH, LN, STR, COL) begin sen[K] = 1'b1; sx[(K)*10 +: 10] = X; sy[(K)*10 +: 10] = Y; ssh[(K)*2 +: 2] = SH; sln[(K)*4 +: 4] = LN; sstr[(K)*104 +: 104] = STR; scol[(K)*12 +: 12] = COL; end
  integer r; reg [2:0] rid; reg [11:0] rcol;
  always @* begin
    sen = 0; sx = 0; sy = 0; ssh = 0; sln = 0; sstr = 0; scol = 0; rid = 0; rcol = 0;
    case (state)
      ST_MENU: begin
        `SLOT(0, 176, 90, 2, 9, S_SKY, C_GOLD)  `SLOT(1, 256, 230, 1, 8, S_NEW, C_WHITE)
        `SLOT(2, 256, 270, 1, 6, S_RES, session_valid ? C_WHITE : C_GRAY)  `SLOT(3, 232, menu_sel ? 270 : 230, 1, 1, S_CUR, C_GOLD)
      end
      ST_MODE: begin
        `SLOT(0, 144, 70, 2, 11, S_SEL, C_GOLD)  `SLOT(1, 256, 200, 1, 4, S_SOLO, C_WHITE)
        `SLOT(2, 256, 240, 1, 11, S_MULTI, C_WHITE)  `SLOT(3, 232, mode_sel ? 240 : 200, 1, 1, S_CUR, C_GOLD)
      end
      ST_COUNT: begin `SLOT(0, 208, 90, 2, 7, S_PLS, C_GOLD)  `SLOT(1, 240, 200, 2, 5, w_cnt, C_WHITE) end
      ST_NAME: begin `SLOT(0, 160, 20, 2, 10, S_ENT, C_GOLD)  `SLOT(1, 256, 68, 1, 8, w_plab, C_CYAN)  `SLOT(2, 160, 104, 2, 10, w_nbuf, C_WHITE) end
      ST_PLAY: begin
        `SLOT(0, 8, 8, 1, 5, S_SCORE, hudcol)  `SLOT(1, 96, 8, 1, 4, w_sdig, hudcol)  `SLOT(2, 8, 30, 1, 2, S_HI, hudcol)
        `SLOT(3, 96, 30, 1, 4, w_hdig, hudcol)  `SLOT(4, 264, 8, 1, 7, w_sname, hudcol)  `SLOT(5, 8, 52, 1, 10, w_hud, hudcol)
      end
      ST_PAUSE: begin
        `SLOT(0, 224, 15, 2, 6, S_PAU, C_GOLD)  `SLOT(1, 256, 290, 1, 8, S_CONT, C_WHITE)  `SLOT(2, 256, 326, 1, 9, S_MM, C_WHITE)
        `SLOT(3, 232, pause_sel ? 326 : 290, 1, 1, S_CUR, C_GOLD)
      end
      default: begin
        `SLOT(0, 176, 15, 2, 9, S_GO, C_GOLD)
        if (n_players > 3'd1) `SLOT(1, 216, 290, 1, 13, w_next, C_CYAN) else `SLOT(1, 248, 290, 1, 9, w_best, C_WHITE)
        `SLOT(2, 240, 336, 1, 10, S_PRESS, C_GRAY)
      end
    endcase
    if (state == ST_PAUSE || state == ST_DEAD)       // scoreboard rows: rank, ID, name, score (descending, active players only)
      for (r = 0; r < 5; r = r + 1) if (row_valid[r]) begin
        rid = row_id_f[3*r +: 3]; rcol = (rid == cur) ? C_CYAN : (r == 0) ? C_GOLD : C_WHITE;
        sen[4+4*r] = 1; sx[(4+4*r)*10 +: 10] = 164; sy[(4+4*r)*10 +: 10] = 80 + 34*r; ssh[(4+4*r)*2 +: 2] = 1; sln[(4+4*r)*4 +: 4] = 1;
        sstr[(4+4*r)*104 +: 104] = {8'h31 + r[7:0], 96'd0}; scol[(4+4*r)*12 +: 12] = rcol;
        sen[5+4*r] = 1; sx[(5+4*r)*10 +: 10] = 190; sy[(5+4*r)*10 +: 10] = 80 + 34*r; ssh[(5+4*r)*2 +: 2] = 1; sln[(5+4*r)*4 +: 4] = 2;
        sstr[(5+4*r)*104 +: 104] = {"P", 8'h31 + {5'b0, rid}, 88'd0}; scol[(5+4*r)*12 +: 12] = rcol;
        sen[6+4*r] = 1; sx[(6+4*r)*10 +: 10] = 240; sy[(6+4*r)*10 +: 10] = 80 + 34*r; ssh[(6+4*r)*2 +: 2] = 1; sln[(6+4*r)*4 +: 4] = 10;
        sstr[(6+4*r)*104 +: 104] = {row_name_f[80*r +: 80], 24'd0}; scol[(6+4*r)*12 +: 12] = rcol;
        sen[7+4*r] = 1; sx[(7+4*r)*10 +: 10] = 420; sy[(7+4*r)*10 +: 10] = 80 + 34*r; ssh[(7+4*r)*2 +: 2] = 1; sln[(7+4*r)*4 +: 4] = 4;
        sstr[(7+4*r)*104 +: 104] = {4'h3, row_bcd_f[16*r+12 +: 4], 4'h3, row_bcd_f[16*r+8 +: 4], 4'h3, row_bcd_f[16*r+4 +: 4], 4'h3, row_bcd_f[16*r +: 4], 72'd0};
        scol[(7+4*r)*12 +: 12] = rcol;
      end
  end
  wire [NS-1:0] ton;
  generate for (k = 0; k < NS; k = k + 1) begin : TX
    dtxt t(.px(px), .py(py), .x0(sx[k*10 +: 10]), .y0(sy[k*10 +: 10]), .sh(ssh[k*2 +: 2]), .len(sln[k*4 +: 4]), .str(sstr[k*104 +: 104]), .on(ton[k]));
  end endgenerate
  reg t_on; reg [11:0] t_col; integer q;
  always @* begin t_on = 0; t_col = 0; for (q = NS-1; q >= 0; q = q - 1) if (sen[q] && ton[q]) begin t_on = 1; t_col = scol[q*12 +: 12]; end end
  // =============== stage 1: geometry ===============
  wire signed [11:0] wx = $signed({2'b0, px}) + shake_dx, wy = $signed({2'b0, py});
  function heart(input [2:0] rr, input [2:0] cc);
    reg [24:0] h; begin h = 25'b01010_11111_11111_01110_00100; heart = (rr < 5 && cc < 5) ? h[24 - (5*rr + cc)] : 1'b0; end
  endfunction
  integer j; reg signed [11:0] ax, ay, rx, ry; reg pv, hon, hrt, spv, spev, sphud, chv; reg [11:0] hcol, hrc; reg [1:0] ptyp; reg [5:0] prx; reg [3:0] pry; reg [3:0] ne, cn; reg signed [11:0] hx0s; reg [1:0] hh;
  reg [4:0] spid; reg [3:0] spx, spy; reg [10:0] chaddr; reg [4:0] cxx; reg [9:0] hx0; reg [2:0] r4, c4;
  always @* begin
    pv = 0; ptyp = 0; prx = 0; pry = 0; hon = 0; hcol = 0; hrt = 0; hrc = 0; sphud = 0; spv = 0; spev = 0; spid = 0; spx = 0; spy = 0; chv = 0; chaddr = 0; cxx = 0;
    for (j = 0; j < NP; j = j + 1) begin
      ax = px_f[j*10 +: 10]; ay = py_f[j*12 +: 12];
      if (pa_f[j] && wx >= ax && wx < ax + 64 && wy >= ay && wy < ay + 10) begin   // platform sprite: 0 normal, 1 moving, 2 breakable, 3 ice (normal on Glacier)
        pv = 1; ptyp = (pt_f[j*2 +: 2] == 2'd0 && stage == 3'd4) ? 2'd3 : pt_f[j*2 +: 2]; prx = wx - ax; pry = wy - ay;
      end
    end
    for (j = 0; j < 3; j = j + 1) begin                       // later assignments win: items < hazard sprites < event icon
      ax = ix_f[j*10 +: 10]; ay = iy_f[j*12 +: 12]; rx = wx - ax; ry = wy - ay;
      if (ia_f[j] && rx >= 0 && rx < 16 && ry >= 0 && ry < 16) begin spv = 1; spev = 0; spid = {1'b0, it_f[j*4 +: 4]} - 5'd1; spx = rx[3:0]; spy = ry[3:0]; end
    end
    for (j = 0; j < NH; j = j + 1) begin
      ax = hx_f[j*12 +: 12]; ay = hy_f[j*12 +: 12]; hh = ht_f[j*2 +: 2];
      if (hs_f[j*2 +: 2] == 2'd1) begin
        if (hh == 2'd1) begin if (wx >= ax + 3 && wx < ax + 5) begin hon = 1; hcol = 12'hF66; end end
        else if (hh != 2'd3 && flash) begin rx = wx - ax; ry = wy;                 // falling-hazard warning: flashing danger sign at the top
          if (rx >= 0 && rx < 16 && ry >= 0 && ry < 16) begin spv = 1; spev = 0; spid = 5'd19; spx = rx[3:0]; spy = ry[3:0]; end end
      end else if (hs_f[j*2 +: 2] == 2'd2) begin
        rx = wx - ax; ry = wy - ay;
        case (hh)
          2'd1: if (wx >= ax && wx < ax + 8) begin hon = 1; hcol = 12'hFFF; end
          default: ;
        endcase
      end
      if (hs_f[j*2 +: 2] != 0 && hh == 2'd1) begin rx = wx - (ax - 4); ry = wy;               // UFO above a laser
        if (rx >= 0 && rx < 16 && ry >= 0 && ry < 16) begin spv = 1; spev = 0; spid = 5'd9; spx = rx[3:0]; spy = ry[3:0]; end end
      if (hs_f[j*2 +: 2] == 2'd2 && hh == 2'd0) begin rx = wx - (ax - 2); ry = wy - ay;        // ice shard (hitbox 12x16)
        if (rx >= 0 && rx < 16 && ry >= 0 && ry < 16) begin spv = 1; spev = 0; spid = 5'd20; spx = rx[3:0]; spy = ry[3:0]; end end
      if (hs_f[j*2 +: 2] == 2'd2 && hh == 2'd2) begin rx = wx - (ax + 2); ry = wy - (ay + 2);   // meteor
        if (rx >= 0 && rx < 16 && ry >= 0 && ry < 16) begin spv = 1; spev = 0; spid = 5'd10; spx = rx[3:0]; spy = ry[3:0]; end end
      if (hs_f[j*2 +: 2] == 2'd2 && hh == 2'd3) begin rx = wx - ax; ry = wy - (ay - 1);        // bird flock (two birds)
        if (rx >= 0 && rx < 32 && ry >= 0 && ry < 16) begin spv = 1; spev = 0; spid = 5'd11; spx = rx[3:0]; spy = ry[3:0]; end end
    end
    if (warn_on && flash && px >= 324 && px < 340 && py >= 40 && py < 56) begin spv = 1; spev = 1; spid = 5'd19; spx = px - 324; spy = py - 40; end   // HUD danger sign
    for (j = 0; j < 3; j = j + 1)                                                          // event icons (up to 3 at once), flash during the warning
      if (ev_f[j*3 +: 3] != 0 && (!ev_wf[j] || flash) && px >= 264 + 20*j && px < 280 + 20*j && py >= 40 && py < 56) begin
        spv = 1; spev = 1; spid = 5'd11 + {2'b0, ev_f[j*3 +: 3]}; spx = px - 264 - 20*j; spy = py - 40; end
    rx = wx - $signed({2'b0, pl_x}); ry = wy - pl_y;                                           // character 24x24, 2 frames, mirrored when moving left
    if (rx >= 0 && rx < 24 && ry >= 0 && ry < 24 && !blink_vis) begin
      chv = 1; cxx = face_left ? (5'd23 - rx[4:0]) : rx[4:0];
      chaddr = (falling ? 11'd576 : 11'd0) + {ry[4:0], 4'b0} + {ry[4:0], 3'b0} + {6'b0, cxx};
    end
    for (j = 0; j < 3; j = j + 1) begin
      hx0 = 560 + 26*j;
      if (px >= hx0 && px < hx0 + 20 && py >= 8 && py < 28) begin
        c4 = (px - hx0) >> 2; r4 = (py - 8) >> 2;
        if (heart(r4, c4)) begin hrt = 1; hrc = (hp >= 2*j + 2 || (hp == 2*j + 1 && c4 <= 2)) ? 12'hF22 : 12'h555; end
      end
    end
    ne = 0; for (j = 0; j < 7; j = j + 1) if (eff[j]) ne = ne + 1'b1;                      // active power-ups: sprites right-aligned under the hearts
    cn = 0; hx0s = 12'sd638 - 12'sd18 * ne;
    for (j = 0; j < 7; j = j + 1) if (eff[j]) begin
      rx = $signed({2'b0, px}) - (hx0s + 12'sd18 * cn); ry = $signed({2'b0, py}) - 12'sd32;
      if (rx >= 0 && rx < 16 && ry >= 0 && ry < 16) begin spv = 1; sphud = 1; spev = 0; spid = j + 2; spx = rx[3:0]; spy = ry[3:0]; end
      cn = cn + 1'b1;
    end
  end
  // naming grid geometry (10 x 4 cells of 40 x 36 px at (120,170))
  wire [9:0] gx = px - 10'd120, gy = py - 10'd170;
  wire g_in = (state == ST_NAME) && px >= 120 && px < 520 && py >= 170 && py < 314;
  wire [3:0] g_c = gx / 40; wire [1:0] g_r = gy / 36; wire [5:0] g_lx = gx % 40; wire [5:0] g_ly = gy % 36;
  wire signed [11:0] fdx = $signed({2'b0, px}) - $signed({2'b0, pl_x}) - 12'sd12, fdy = $signed({2'b0, py}) - pl_y - 12'sd12;
  reg s_vid, s_hs, s_vs, s_pv, s_hon, s_hrt, s_warn, s_ton, s_gin, s_spv, s_spev, s_sphud, s_chv; reg [1:0] s_ptyp; reg [11:0] s_paddr;
  reg [11:0] s_hcol, s_hrc, s_tcol; reg signed [21:0] s_dx2, s_dy2; reg [4:0] s_spid; reg [3:0] s_spx, s_spy; reg [10:0] s_chaddr; reg [12:0] s_bgaddr;
  reg [3:0] s_gc; reg [1:0] s_gr; reg [5:0] s_glx, s_gly;
  always @(posedge clk) begin
    s_vid <= video_on; s_hs <= hs_i; s_vs <= vs_i; s_pv <= pv; s_ptyp <= ptyp; s_paddr <= {ptyp, pry, prx}; s_sphud <= sphud; s_hon <= hon; s_hcol <= hcol;
    s_hrt <= hrt; s_hrc <= hrc; s_ton <= t_on; s_tcol <= t_col;
    s_warn <= warn_on && px >= 324 && px < 340 && py >= 40 && py < 56;
    s_spv <= spv; s_spev <= spev; s_spid <= spid; s_spx <= spx; s_spy <= spy; s_chv <= chv; s_chaddr <= chaddr;
    s_bgaddr <= {stage, py[4:0] - bg_off, px[4:0]};
    s_gin <= g_in; s_gc <= g_c; s_gr <= g_r; s_glx <= g_lx; s_gly <= g_ly;
    s_dx2 <= fdx * fdx; s_dy2 <= fdy * fdy;
  end
  // =============== stage 2: ROM reads + grid glyph ===============
  wire [3:0] q_sp, q_ch, q_bg, q_pl; wire [11:0] c_pl;
  rom4 #(13, "spr16.mem") rsp(.clk(clk), .a({s_spid, s_spy, s_spx}), .q(q_sp));
  rom4 #(11, "char.mem")  rch(.clk(clk), .a(s_chaddr), .q(q_ch));
  rom4 #(13, "bg.mem")    rbg(.clk(clk), .a(s_bgaddr), .q(q_bg));
  rom4 #(12, "plat.mem")  rpl(.clk(clk), .a(s_paddr), .q(q_pl));
  reg s2_spv, s2_spev, s2_sphud, s2_chv, s2_gin; reg [4:0] s2_spid; reg [2:0] s2_stage; reg [1:0] s2_ptyp;
  wire [11:0] c_sp, c_ch, c_bg;
  rom12 #(9, "spr16_pal.mem") psp(.a({s2_spid, q_sp}), .q(c_sp));
  rom12 #(4, "char_pal.mem")  pch(.a(q_ch), .q(c_ch));
  rom12 #(6, "plat_pal.mem")  ppl(.a({s2_ptyp, q_pl}), .q(c_pl));
  rom12 #(7, "bg_pal.mem")    pbg(.a({s2_stage, q_bg}), .q(c_bg));
  // grid cell glyph
  wire [5:0] gcell = {4'b0, s_gr} * 6'd10 + {2'b0, s_gc};
  reg [7:0] gasc; reg [2:0] gu, gv; reg ginb;
  always @* begin
    gasc = 8'h20; gu = 0; gv = 0; ginb = 0;
    if (gcell == 6'd38) begin                                             // DEL (3 small letters)
      if (s_glx >= 8 && s_glx < 32 && s_gly >= 15 && s_gly < 20) begin
        ginb = ((s_glx - 6'd8) & 6'd7) < 5; gu = (s_glx - 6'd8) & 6'd7; gv = s_gly - 6'd15;
        gasc = (s_glx < 16) ? "D" : (s_glx < 24) ? "E" : "L";
      end
    end else if (gcell == 6'd39) begin                                    // OK
      if (s_glx >= 12 && s_glx < 28 && s_gly >= 15 && s_gly < 20) begin
        ginb = ((s_glx - 6'd12) & 6'd7) < 5; gu = (s_glx - 6'd12) & 6'd7; gv = s_gly - 6'd15; gasc = (s_glx < 20) ? "O" : "K";
      end
    end else if (s_glx >= 15 && s_glx < 25 && s_gly >= 13 && s_gly < 23) begin   // letters, digits, . -  (scale 2)
      ginb = 1; gu = (s_glx - 6'd15) >> 1; gv = (s_gly - 6'd13) >> 1;
      gasc = (gcell < 26) ? 8'h41 + {2'b0, gcell} : (gcell < 36) ? 8'h30 + {2'b0, gcell} - 8'd26 : (gcell == 36) ? 8'h2E : 8'h2D;
    end
  end
  wire [24:0] ggl; glyph_rom ggr(.c(gasc), .g(ggl));
  wire [5:0] gbi = {3'b0, gv} * 6'd5 + {3'b0, gu};
  wire g_hi = s_gin && (s_gc == gcol) && (s_gr == grow);
  reg s2_gbit, s2_gbox, s2_ghi;
  always @(posedge clk) begin
    s2_spv <= s_spv; s2_spev <= s_spev; s2_sphud <= s_sphud; s2_ptyp <= s_ptyp; s2_spid <= s_spid; s2_chv <= s_chv; s2_stage <= stage;
    s2_gbit <= s_gin && ginb && ggl[24 - gbi]; s2_ghi <= g_hi; s2_gbox <= g_hi && s_glx >= 2 && s_glx < 38 && s_gly >= 2 && s_gly < 34;
  end
  // =============== final mux, sampled once per pixel ===============
  reg [11:0] c;
  always @* begin
    case (state) ST_DEAD: c = 12'h300; default: c = 12'h114; endcase
    if (in_play) begin
      c = c_bg;
      if (s_pv && q_pl != 0) c = c_pl;
      if (s2_spv && !s2_spev && q_sp != 0) c = c_sp;
      if (s_hon) c = s_hcol;
      if (s2_chv && q_ch != 0) c = c_ch;
      if (fog && (s_dx2 + s_dy2 > 22'sd8100)) c = 12'h111;
      if (s_hrt) c = s_hrc;
      if (s2_spv && (s2_spev || s2_sphud) && q_sp != 0) c = c_sp;   // HUD power-up icons and event icons
    end
    if (s2_gbox) c = 12'hFD2;
    if (s2_gbit) c = s2_ghi ? 12'h013 : 12'hFFF;
    if (s_ton) c = s_tcol;
  end
  always @(posedge clk) if (pix_en) begin
    hs_o <= s_hs; vs_o <= s_vs; rgb <= s_vid ? c : 12'h000;
  end
endmodule
