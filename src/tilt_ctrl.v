// Accelerometer X or Y (SW1) -> target horizontal speed (px/frame*4, -20..20). Dead zone +-6 LSB (~5 deg), calibrate with BTND.
module tilt_ctrl #(parameter FB = 19)(input clk, input rst, input signed [7:0] ax, input signed [7:0] ay, input axis_y, input calib, input invert,
  output reg signed [6:0] target);
  reg signed [7:0] offx, offy; reg [FB-1:0] c; reg signed [11:0] fx, fy; wire signed [11:0] fxr = fx + 12'sd8, fyr = fy + 12'sd8;   // round, so rising and falling tilts settle on the same value
  wire signed [7:0] fxs = fxr[11:4], fys = fyr[11:4];
  wire signed [7:0] raw = axis_y ? fys : fxs; wire signed [7:0] off = axis_y ? offy : offx; reg signed [9:0] rel, t;
  always @(posedge clk) begin
    if (rst) begin offx <= 0; offy <= 0; target <= 0; c <= 0; fx <= 0; fy <= 0; end
    else begin
      c <= c + 1; // low-pass filter (~20 ms) removes sensor noise
      if (c == 0) begin fx <= fx + (($signed({ax,4'b0}) - fx) >>> 2); fy <= fy + (($signed({ay,4'b0}) - fy) >>> 2); end
      if (calib) begin offx <= fxs; offy <= fys; end
      rel = $signed({raw[7], raw[7], raw}) - $signed({off[7], off[7], off});
      if (invert) rel = -rel;
      if (rel > 10'sd6) t = (rel - 10'sd6) >>> 1; else if (rel < -10'sd6) t = (rel + 10'sd6) >>> 1; else t = 0;
      if (t > 10'sd20) t = 10'sd20; if (t < -10'sd20) t = -10'sd20;
      target <= t[6:0];
    end
  end
endmodule
