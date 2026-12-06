// Session FSM: MAIN MENU -> MODE -> (COUNT) -> NAME entry -> PLAY <-> PAUSE, DEAD -> next turn.
// BTNU/BTND/BTNL/BTNR navigate, BTNC selects. game_tick only runs in PLAY (pause freezes the game).
module session_ctrl(
  input clk, input rst, input frame_tick, input btnc, input btnu, input btnd, input btnl, input btnr,
  input dead, input [13:0] run_score,
  output reg [2:0] state, output game_tick, output reg game_init,
  output reg [2:0] cur, output reg [2:0] n_players, output [2:0] next_player,
  output reg menu_sel, output reg mode_sel, output reg pause_sel, output reg session_valid, output reg [2:0] cnt_sel,
  output reg [3:0] gcol, output reg [1:0] grow, output reg [79:0] nbuf, output reg [3:0] nlen, output reg [2:0] nidx,
  output reg commit, output reg [2:0] commit_idx, output reg [79:0] commit_name, output reg new_game,
  output reg bank, output reg [2:0] bank_idx, output reg [13:0] bank_val);
  localparam MENU = 3'd0, MODE = 3'd1, COUNT = 3'd2, NAME = 3'd3, PLAY = 3'd4, PAUSE = 3'd5, DEAD = 3'd6;
  localparam [79:0] SPACES = {10{8'h20}};
  assign game_tick = frame_tick & (state == PLAY);
  assign next_player = (cur + 3'd1 == n_players) ? 3'd0 : cur + 3'd1;
  reg [7:0] dtimer;
  wire [5:0] cidx = {2'b0, grow} * 6'd10 + {2'b0, gcol};
  wire [7:0] cx8 = {2'b0, cidx};
  reg [7:0] ch;                                   // character under the cursor: 0 = DEL, 1 = OK
  always @* begin
    if (cidx < 26) ch = 8'h41 + cx8;
    else if (cidx < 36) ch = 8'h30 + (cx8 - 8'd26);
    else if (cidx == 36) ch = ".";
    else if (cidx == 37) ch = "-";
    else if (cidx == 38) ch = 8'h00;
    else ch = 8'h01;
  end
  wire [79:0] defname = {"PLAYER ", 8'h31 + {5'b0, nidx}, 16'h2020};
  wire last_name = (nidx + 3'd1 == n_players);
  always @(posedge clk) begin
    game_init <= 1'b0; commit <= 1'b0; new_game <= 1'b0; bank <= 1'b0;
    if (frame_tick && dtimer != 8'hFF) dtimer <= dtimer + 1'b1;
    if (rst) begin
      state <= MENU; session_valid <= 0; cur <= 0; n_players <= 1; menu_sel <= 0; mode_sel <= 0; pause_sel <= 0;
      cnt_sel <= 3'd2; gcol <= 0; grow <= 0; nbuf <= SPACES; nlen <= 0; nidx <= 0; dtimer <= 0;
    end else case (state)
      MENU: begin
        if (btnu || btnd) menu_sel <= session_valid ? ~menu_sel : 1'b0;
        if (btnc) begin
          if (menu_sel == 1'b0 || !session_valid) begin new_game <= 1; session_valid <= 0; mode_sel <= 0; state <= MODE; end   // NEW GAME
          else begin cur <= 0; game_init <= 1; state <= PLAY; end                                                             // RESUME -> Player 1
        end
      end
      MODE: begin
        if (btnu || btnd) mode_sel <= ~mode_sel;
        if (btnc) begin
          nidx <= 0; nbuf <= SPACES; nlen <= 0; gcol <= 0; grow <= 0;
          if (mode_sel) begin cnt_sel <= 3'd2; state <= COUNT; end
          else begin n_players <= 3'd1; state <= NAME; end                                                                    // SOLO is the default
        end
      end
      COUNT: begin
        if (btnr || btnd) cnt_sel <= (cnt_sel == 3'd5) ? 3'd2 : cnt_sel + 1'b1;
        if (btnl || btnu) cnt_sel <= (cnt_sel == 3'd2) ? 3'd5 : cnt_sel - 1'b1;
        if (btnc) begin n_players <= cnt_sel; state <= NAME; end
      end
      NAME: begin
        if (btnl) gcol <= (gcol == 0) ? 4'd9 : gcol - 1'b1;
        if (btnr) gcol <= (gcol == 4'd9) ? 4'd0 : gcol + 1'b1;
        if (btnu) grow <= (grow == 0) ? 2'd3 : grow - 1'b1;
        if (btnd) grow <= (grow == 2'd3) ? 2'd0 : grow + 1'b1;
        if (btnc) begin
          if (ch == 8'h00) begin                                                    // DEL
            if (nlen != 0) begin nbuf[8*(10 - nlen) +: 8] <= 8'h20; nlen <= nlen - 1'b1; end
          end else if (ch == 8'h01) begin                                           // OK (blank -> PLAYER n)
            commit <= 1; commit_idx <= nidx; commit_name <= (nlen == 0) ? defname : nbuf;
            nbuf <= SPACES; nlen <= 0; gcol <= 0; grow <= 0;
            if (last_name) begin cur <= 0; game_init <= 1; session_valid <= 1; state <= PLAY; end
            else nidx <= nidx + 1'b1;
          end else if (nlen < 4'd10) begin                                          // letter / digit
            nbuf[8*(9 - nlen) +: 8] <= ch; nlen <= nlen + 1'b1;
          end
        end
      end
      PLAY: begin
        if (dead && !game_init) begin
          state <= DEAD; dtimer <= 0; bank <= 1; bank_idx <= cur; bank_val <= run_score;
        end else if (btnu) begin state <= PAUSE; pause_sel <= 0; end
      end
      PAUSE: begin
        if (btnu) state <= PLAY;
        else if (btnd || btnl || btnr) pause_sel <= ~pause_sel;
        else if (btnc) begin
          if (!pause_sel) state <= PLAY;                                            // CONTINUE
          else begin bank <= 1; bank_idx <= cur; bank_val <= run_score; menu_sel <= 1'b1; state <= MENU; end   // MAIN MENU (progress is banked)
        end
      end
      default: begin   // DEAD
        if (btnc && dtimer >= 8'd30) begin                                         // wait on the death screen until BTNC (ignored for the first 0.5 s)
          if (n_players > 3'd1) cur <= next_player;                                 // multiplayer: next player's turn; solo: same player again
          game_init <= 1; state <= PLAY;
        end
      end
    endcase
  end
endmodule
