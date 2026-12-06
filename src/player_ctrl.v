// Player physics: vertical FSM (rise/fall/bounce), horizontal velocity with friction + wind, scrolling
// Units: vy in px/frame*16, vx in px/frame*4. Screen scrolls when the player rises above LINE.
module player_ctrl(input clk, input init, input tick, input btnl, input btnr, input signed [6:0] tilt_t, input reversed,
  input [4:0] g, input [4:0] acc, input [4:0] dec, input signed [5:0] wind,
  input signed [9:0] v0, input jet, input para, input land, input signed [11:0] land_y, input [1:0] tele,
  output reg [9:0] x, output reg signed [11:0] y, output reg signed [11:0] y_pre,
  output reg signed [11:0] feet_prev, output reg signed [11:0] feet_new,
  output reg falling, output reg [7:0] d, output reg bounce, output reg fell, output reg face_left);
  localparam signed [11:0] LINE = 12'sd200;
  reg [11:0] xq; reg signed [6:0] vx; reg signed [15:0] yq; reg signed [9:0] vy; reg [1:0] tele_r;
  wire dl = reversed ? btnr : btnl, dr = reversed ? btnl : btnr;
  reg signed [8:0] vxn, tgt; reg signed [14:0] xn; reg signed [10:0] vyn; reg signed [15:0] yn; reg signed [11:0] yp;
  wire signed [8:0] sacc = $signed({4'b0, acc}), sdec = $signed({4'b0, dec});
  always @(posedge clk) begin
    bounce <= 1'b0;
    if (tele != 0) tele_r <= tele;
    if (init) begin
      xq <= 12'd1232; vx <= 0; yq <= {12'sd416, 4'b0}; vy <= -10'sd224; y <= 12'sd416; y_pre <= 12'sd416;
      feet_prev <= 12'sd440; feet_new <= 12'sd440; falling <= 0; d <= 0; fell <= 0; tele_r <= 0; x <= 10'd308; face_left <= 0;
    end else if (tick) begin
      // target speed from tilt (buttons still work and override); approach it at the stage's acceleration
      tgt = {{2{tilt_t[6]}}, tilt_t}; if (reversed) tgt = -tgt;
      if (dr && !dl) tgt = 9'sd20; else if (dl && !dr) tgt = -9'sd20;
      if (tgt == 0) begin if (vx > sdec) vxn = vx - sdec; else if (vx < -sdec) vxn = vx + sdec; else vxn = 0; end
      else if (vx < tgt) begin vxn = vx + sacc; if (vxn > tgt) vxn = tgt; end
      else if (vx > tgt) begin vxn = vx - sacc; if (vxn < tgt) vxn = tgt; end
      else vxn = tgt;
      xn = $signed({3'b0, xq}) + vxn + wind;
      if (xn < 0) xn = xn + 15'sd2560; else if (xn >= 15'sd2560) xn = xn - 15'sd2560;
      xq <= xn[11:0]; vx <= vxn[6:0]; x <= xn[11:2];
      if (vxn < 0) face_left <= 1'b1; else if (vxn > 0) face_left <= 1'b0;
      if (jet) vyn = -11'sd144;
      else begin vyn = vy + $signed({1'b0, g}); if (para && vyn > 11'sd48) vyn = 11'sd48; if (vyn > 11'sd400) vyn = 11'sd400; end
      yn = yq + vyn;
      if (tele_r == 2'd1) yn = yn - 16'sd1920; else if (tele_r == 2'd2) yn = yn + 16'sd1920;
      yp = yn >>> 4;
      feet_prev <= (tele_r != 0) ? yp + 12'sd24 : y + 12'sd24;
      feet_new <= yp + 12'sd24; y_pre <= yp; vy <= vyn[9:0];
      falling <= (vyn > 0) && (tele_r == 0); fell <= (yp >= 12'sd480); tele_r <= 0;
      if (yp < LINE) begin d <= ((LINE - yp) > 12'sd255) ? 8'd255 : (LINE - yp); yq <= {LINE, 4'b0}; y <= LINE; end
      else begin d <= 0; yq <= yn; y <= yp; end
    end
    if (land) begin vy <= v0; yq <= {land_y - 12'sd24, 4'b0}; y <= land_y - 12'sd24; bounce <= 1'b1; end
  end
endmodule
