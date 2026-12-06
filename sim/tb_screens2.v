`timescale 1ns/1ps
// Drives the real top level through the whole menu flow and dumps one frame per screen (screen0..8.ppm)
module tb_screens2;
  reg clk = 0, rstn = 0, bc = 0, bu = 0, bd = 0, bl = 0, br = 0; always #5 clk = ~clk;
  wire [15:0] led; wire [6:0] seg; wire dp; wire [7:0] an; wire [3:0] vr, vg, vb; wire hs, vs, am, as, ac;
  top #(.DEB(2)) dut(.CLK100MHZ(clk), .CPU_RESETN(rstn), .BTNC(bc), .BTNU(bu), .BTNL(bl), .BTNR(br), .BTND(bd), .SW0(1'b0),
    .ACL_MISO(1'b0), .ACL_MOSI(am), .ACL_SCLK(as), .ACL_CSN(ac), .LED(led), .SEG(seg), .DP(dp), .AN(an),
    .VGA_R(vr), .VGA_G(vg), .VGA_B(vb), .VGA_HS(hs), .VGA_VS(vs));
  reg [11:0] fb [0:307199];
  always @(posedge clk) if (dut.pix_en && dut.video_on) fb[dut.vy*640 + dut.vx] <= {vr, vg, vb};
  task frame; begin @(posedge dut.frame_tick); end endtask
  task save(input integer n); integer fd, p; reg [8*14-1:0] fn; begin
    fn = {"screen", 8'h30 + n[7:0], ".ppm"}; fd = $fopen(fn, "w"); $fwrite(fd, "P3\n640 480\n15\n");
    for (p = 0; p < 307200; p = p + 1) $fwrite(fd, "%0d %0d %0d\n", fb[p][11:8], fb[p][7:4], fb[p][3:0]);
    $fclose(fd); end endtask
  task cap(input integer n); begin frame; frame; save(n); $display("saved screen%0d state=%0d", n, dut.state); end endtask
  task C; begin @(negedge clk); bc = 1; repeat (12) @(negedge clk); bc = 0; repeat (12) @(negedge clk); end endtask
  task U; begin @(negedge clk); bu = 1; repeat (12) @(negedge clk); bu = 0; repeat (12) @(negedge clk); end endtask
  task D; begin @(negedge clk); bd = 1; repeat (12) @(negedge clk); bd = 0; repeat (12) @(negedge clk); end endtask
  task L; begin @(negedge clk); bl = 1; repeat (12) @(negedge clk); bl = 0; repeat (12) @(negedge clk); end endtask
  task R; begin @(negedge clk); br = 1; repeat (12) @(negedge clk); br = 0; repeat (12) @(negedge clk); end endtask
  initial begin
    repeat (20) @(posedge clk); rstn = 1; frame;
    cap(0);                         // main menu
    C; D; C; R; C;                  // NEW GAME, MULTIPLAYER, 3 players
    C; R; C; U; L; L; C;            // P1 = "AB"
    U; L; C; U; L; C;               // P2, P3 blank -> defaults, game starts
    repeat (2) frame; dut.core.pd.base[0] = 14'd120; dut.core.pd.base[1] = 14'd300; dut.core.pd.base[2] = 14'd300; dut.core.hsm.score = 14'd75;
    force dut.core.fell = 1'b1; repeat (20) @(posedge clk); release dut.core.fell;
    cap(5);                         // game over + scoreboard
    $finish;
  end
endmodule
