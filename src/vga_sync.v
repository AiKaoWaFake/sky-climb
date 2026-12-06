// 640x480 @ 60 Hz timing (800x525 total, 25 MHz pixel enable)
module vga_sync(input clk, input rst, input pix_en,
  output reg hsync, output reg vsync, output [9:0] x, output [9:0] y,
  output video_on, output frame_tick);
  reg [9:0] hc, vc;
  always @(posedge clk) begin
    if (rst) begin hc <= 0; vc <= 0; end
    else if (pix_en) begin
      if (hc == 10'd799) begin hc <= 0; vc <= (vc == 10'd524) ? 10'd0 : vc + 1'b1; end
      else hc <= hc + 1'b1;
    end
    hsync <= ~(hc >= 10'd656 && hc < 10'd752);
    vsync <= ~(vc >= 10'd490 && vc < 10'd492);
  end
  assign x = hc; assign y = vc;
  assign video_on = (hc < 10'd640) && (vc < 10'd480);
  assign frame_tick = pix_en && hc == 10'd799 && vc == 10'd479;   // 1 pulse per frame, 60 Hz
endmodule
