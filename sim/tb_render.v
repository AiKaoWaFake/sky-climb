`timescale 1ns/1ps
// Renders frames of the full top level to PPM files (menu, gameplay with forced extras, pause)
module tb_render;
  reg clk = 0, rstn = 0, bc = 0, bu = 0, bl = 0, br = 0;
  always #5 clk = ~clk;
  wire [15:0] led; wire [6:0] seg; wire dp; wire [7:0] an; wire [3:0] vr, vg, vb; wire hs, vs;
  top #(.DEB(2)) dut(.CLK100MHZ(clk), .CPU_RESETN(rstn), .BTNC(bc), .BTNU(bu), .BTNL(bl), .BTNR(br), .BTND(1'b0), .SW0(1'b0), .ACL_MISO(1'b0),
    .LED(led), .SEG(seg), .DP(dp), .AN(an), .VGA_R(vr), .VGA_G(vg), .VGA_B(vb), .VGA_HS(hs), .VGA_VS(vs));
  reg [11:0] fb [0:307199]; integer cap = 0, f, i, errs = 0; reg [255:0] fname;
  integer hsyn_lo = 0, vsyn_lo = 0;
  always @(posedge clk) if (dut.pix_en && dut.video_on) fb[dut.vy*640 + dut.vx] <= {vr, vg, vb};
  always @(posedge clk) begin if (!hs) hsyn_lo <= hsyn_lo + 1; if (!vs) vsyn_lo <= vsyn_lo + 1; end
  task frame; begin @(posedge dut.frame_tick); end endtask
  task save(input integer n); integer fd, p; begin
    fd = (n == 0) ? $fopen("menu.ppm", "w") : (n == 1) ? $fopen("play.ppm", "w") : $fopen("pause.ppm", "w");
    $fwrite(fd, "P3\n640 480\n15\n");
    for (p = 0; p < 307200; p = p + 1) $fwrite(fd, "%0d %0d %0d\n", fb[p][11:8], fb[p][7:4], fb[p][3:0]);
    $fclose(fd); end endtask
  task press(input integer w); begin @(negedge clk); if (w == 0) bc = 1; else bu = 1; repeat (12) @(negedge clk); bc = 0; bu = 0; repeat (12) @(negedge clk); end endtask
  task startflow; begin press(0); press(0); press(1); @(negedge clk); bl = 1; repeat (12) @(negedge clk); bl = 0; repeat (12) @(negedge clk); press(0); end endtask
  initial begin
    repeat (20) @(posedge clk); rstn = 1;
    frame; frame; frame; save(0); $display("menu saved, state=%0d", dut.state);
    startflow; repeat (3) frame;
    $display("state after BTNC = %0d", dut.state);
    // force a busy scene: Clouds stage, items, hazards, fog off first for visibility
    dut.core.stg.stage = 3'd1; dut.core.hsm.hp = 3'd3;
    dut.core.pum.it[0] = 1; dut.core.pum.ix[0] = 200; dut.core.pum.iy[0] = 250; dut.core.pum.ia[0] = 1;
    dut.core.pum.it[1] = 7; dut.core.pum.ix[1] = 300; dut.core.pum.iy[1] = 330; dut.core.pum.ia[1] = 1;
    dut.core.pum.it[2] = 5; dut.core.pum.ix[2] = 460; dut.core.pum.iy[2] = 210; dut.core.pum.ia[2] = 1;
    dut.core.hzm.ht[0] = 0; dut.core.hzm.hs[0] = 2; dut.core.hzm.hx[0] = 100; dut.core.hzm.hy[0] = 90;
    dut.core.hzm.ht[1] = 1; dut.core.hzm.hs[1] = 1; dut.core.hzm.hx[1] = 400; dut.core.hzm.hw[1] = 100;
    dut.core.hzm.ht[2] = 3; dut.core.hzm.hs[2] = 2; dut.core.hzm.hx[2] = 380; dut.core.hzm.hy[2] = 150; dut.core.hzm.hv[2] = 0;
    dut.core.pum.jet_t = 0; dut.core.pum.shield = 1; dut.core.pum.x2_t = 500; dut.core.pum.spring = 2;
    dut.core.pum.ia[0] = 1;
    frame; save(1); $display("play saved, state=%0d hp=%0d", dut.state, dut.core.hp);
    press(1); frame; frame; save(2); $display("pause saved, state=%0d", dut.state);
    $display("hsync low clocks=%0d vsync low clocks=%0d", hsyn_lo, vsyn_lo);
    $finish;
  end
endmodule
