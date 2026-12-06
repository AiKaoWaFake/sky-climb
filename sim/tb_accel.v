`timescale 1ns/1ps
// ADXL362 behavioural model + accel_spi + tilt_ctrl check
module tb_accel;
  reg clk = 0, rst = 1; always #5 clk = ~clk;
  wire sclk, csn, mosi; reg miso = 0; wire signed [7:0] ax, ay; wire valid; reg axis_y = 0; wire signed [6:0] tgt;
  reg signed [7:0] xdata = 8'sd0, ydata = 8'sd0; reg calib = 0, invert = 0; integer errs = 0;
  accel_spi #(.PWR_WAIT(2000), .GAP(500)) dut(.clk(clk), .rst(rst), .sclk(sclk), .csn(csn), .mosi(mosi), .miso(miso), .ax(ax), .ay(ay), .valid(valid));
  tilt_ctrl #(.FB(8)) tc(   // short filter period so the filter settles within the test waits
   .clk(clk), .rst(rst), .ax(ax), .ay(ay), .axis_y(axis_y), .calib(calib), .invert(invert), .target(tgt));
  // slave model (SPI mode 0)
  reg [7:0] cmd, addr, pwr = 0; integer bc = 0; reg [23:0] sh;
  always @(negedge csn) begin bc = 0; sh = 0; end
  always @(posedge sclk) if (!csn) begin
    sh = {sh[22:0], mosi}; bc = bc + 1;
    if (bc == 8) cmd = sh[7:0];
    if (bc == 16) addr = sh[7:0];
    if (bc == 24 && cmd == 8'h0A && addr == 8'h2D) pwr = sh[7:0];
  end
  always @(negedge sclk) if (!csn && cmd == 8'h0B && (addr == 8'h08 || addr == 8'h09) && bc >= 16 && bc < 24) miso <= (addr == 8'h08) ? xdata[7 - (bc - 16)] : ydata[7 - (bc - 16)];
  task chk(input ok, input [8*40-1:0] n); begin if (ok) $display("PASS  %0s", n); else begin $display("FAIL  %0s", n); errs = errs + 1; end end endtask
  initial begin
    repeat (4) @(posedge clk); rst = 0;
    repeat (20000) @(posedge clk);
    chk(pwr == 8'h02, "POWER_CTL written with measure mode");
    chk(valid && ax == 0 && tgt == 0, "flat board: ax=0, no movement");
    xdata = 8'sd30; repeat (14000) @(posedge clk);
    chk(ax == 30, "SPI read returns X = +30");
    chk(tgt == 12, "tilt +30 -> target speed +12");
    xdata = -8'sd60; repeat (14000) @(posedge clk);
    chk(ax == -60 && tgt == -20, "tilt -60 -> target clamped to -20");
    xdata = 8'sd4; repeat (14000) @(posedge clk); chk(tgt == 0, "small tilt inside dead zone ignored");
    xdata = 8'sd20; repeat (14000) @(posedge clk); @(negedge clk); calib = 1; @(negedge clk); calib = 0; repeat (14000) @(posedge clk);
    chk(tgt == 0, "BTND calibration sets neutral position");
    invert = 1; xdata = 8'sd50; repeat (14000) @(posedge clk); chk(tgt == -12, "SW0 inverts direction");
    ydata = -8'sd40; invert = 0; axis_y = 1; repeat (12000) @(posedge clk); chk(ay == -40, "SPI also reads the Y axis (0x09)");
    chk(tgt == -17, "SW1 selects Y: tilt -40 -> target -17");
    axis_y = 0; xdata = 8'sd0; repeat (12000) @(posedge clk); chk(ax == 0, "X axis still read after Y");
    if (errs == 0) $display("ALL ACCEL TESTS PASSED"); else $display("ACCEL TESTS FAILED (%0d)", errs);
    $finish;
  end
endmodule
