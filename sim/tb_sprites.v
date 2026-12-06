`timescale 1ns/1ps
// Renders 3 gameplay frames showing the power-up, hazard and event sprites
module tb_sprites;
  reg clk = 0, rstn = 0, bc = 0, bu = 0, bl = 0; always #5 clk = ~clk;
  wire [15:0] led; wire [6:0] seg; wire dp; wire [7:0] an; wire [3:0] vr, vg, vb; wire hs, vs, am, as, ac;
  top #(.DEB(2)) dut(.CLK100MHZ(clk), .CPU_RESETN(rstn), .BTNC(bc), .BTNU(bu), .BTNL(bl), .BTNR(1'b0), .BTND(1'b0), .SW0(1'b0),
    .ACL_MISO(1'b0), .ACL_MOSI(am), .ACL_SCLK(as), .ACL_CSN(ac),
    .LED(led), .SEG(seg), .DP(dp), .AN(an), .VGA_R(vr), .VGA_G(vg), .VGA_B(vb), .VGA_HS(hs), .VGA_VS(vs));
  reg [11:0] fb [0:307199];
  always @(posedge clk) if (dut.pix_en && dut.video_on) fb[dut.vy*640 + dut.vx] <= {vr, vg, vb};
  task frame; begin @(posedge dut.frame_tick); end endtask
  task save(input integer n); integer fd, p; begin
    fd = (n == 0) ? $fopen("spr_a.ppm", "w") : (n == 1) ? $fopen("spr_b.ppm", "w") : $fopen("spr_c.ppm", "w");
    $fwrite(fd, "P3\n640 480\n15\n");
    for (p = 0; p < 307200; p = p + 1) $fwrite(fd, "%0d %0d %0d\n", fb[p][11:8], fb[p][7:4], fb[p][3:0]);
    $fclose(fd); end endtask
  task item(input integer s, input [3:0] t, input integer x, input integer y); begin
    dut.core.pum.it[s] = t; dut.core.pum.ix[s] = x; dut.core.pum.iy[s] = y; dut.core.pum.ia[s] = 1; end endtask
  task haz(input integer s, input [1:0] t, input [1:0] st, input integer x, input integer y); begin
    dut.core.hzm.ht[s] = t; dut.core.hzm.hs[s] = st; dut.core.hzm.hx[s] = x; dut.core.hzm.hy[s] = y; dut.core.hzm.hw[s] = 15; dut.core.hzm.hv[s] = 0; end endtask
  initial begin
    repeat (20) @(posedge clk); rstn = 1; frame; frame;
    begin : flow
      @(negedge clk); bc = 1; repeat (12) @(negedge clk); bc = 0; repeat (12) @(negedge clk);   // NEW GAME
      @(negedge clk); bc = 1; repeat (12) @(negedge clk); bc = 0; repeat (12) @(negedge clk);   // SOLO
      @(negedge clk); bu = 1; repeat (12) @(negedge clk); bu = 0; repeat (12) @(negedge clk);   // cursor up
      @(negedge clk); bl = 1; repeat (12) @(negedge clk); bl = 0; repeat (12) @(negedge clk);   // cursor left -> OK
      @(negedge clk); bc = 1; repeat (12) @(negedge clk); bc = 0; repeat (3) frame; end
    force dut.core.evm.cd = 11'd2000; force dut.core.fell = 1'b0;
    item(0, 1, 60, 190); item(1, 2, 120, 190); item(2, 3, 180, 190);
    haz(0, 1, 2, 450, 0); haz(1, 2, 2, 300, 100); haz(2, 3, 2, 120, 300);
    dut.core.evm.es[0] = 3; dut.core.evm.ewt[0] = 0; dut.core.evm.et[0] = 300; dut.core.evm.es[1] = 1; dut.core.evm.ewt[1] = 0; dut.core.evm.et[1] = 300; frame; save(0);
    item(0, 4, 60, 190); item(1, 5, 120, 190); item(2, 6, 180, 190); haz(0, 0, 2, 300, 60); haz(1, 0, 0, 0, 0); haz(2, 0, 0, 0, 0);
    dut.core.evm.es[0] = 4; frame; save(1);
    item(0, 7, 60, 190); item(1, 8, 120, 190); item(2, 9, 180, 190);
    dut.core.evm.es[0] = 6; frame; save(2);
    $finish;
  end
endmodule
