// Axis-aligned rectangle overlap (player is AWxAH) and platform landing test
module collision_detect #(parameter AW = 24, AH = 24)(
  input signed [11:0] ax, ay, bx, by, input [9:0] bw, bh, output ov);
  assign ov = (ax < bx + $signed({2'b0, bw})) && (bx < ax + AW) &&
              (ay < by + $signed({2'b0, bh})) && (by < ay + AH);
endmodule

module land_detect #(parameter PW = 24, PLW = 64)(
  input signed [11:0] px, plx, top, prev_feet, new_feet, input falling, output hit);
  assign hit = falling && (prev_feet <= top) && (new_feet >= top) && (px + PW > plx) && (px < plx + PLW);
endmodule
