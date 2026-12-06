// Power-up items + timed effects.
// types: 1 HP potion(+0.5), 2 heart container(+1), 3 jump boost, 4 spring shoes, 5 jetpack,
//        6 parachute, 7 shield, 8 invincibility star, 9 score x2
module powerup_mgr #(parameter NI = 3)(
  input clk, input init, input tick, input [7:0] d, input [31:0] rnd, input rain,
  input np_pulse, input [9:0] np_x, input signed [11:0] np_y,
  input [9:0] pl_x, input signed [11:0] pl_y, input shield_use, input bounce_used,
  output reg [1:0] hp_add, output signed [9:0] v0,
  output jet, output para, output star, output x2, output reg shield, output [6:0] eff,
  output [NI*10-1:0] ix_f, output [NI*12-1:0] iy_f, output [NI*4-1:0] it_f, output [NI-1:0] ia_f);
  reg [9:0] ix [0:NI-1]; reg signed [11:0] iy [0:NI-1]; reg [3:0] it [0:NI-1]; reg ia [0:NI-1];
  reg [7:0] jet_t, para_t; reg [8:0] star_t; reg [9:0] x2_t; reg [1:0] spring; reg boost;
  reg run, np_seen; reg [3:0] idx; reg [9:0] sx; reg signed [11:0] sy;
  wire [NI-1:0] ov;
  genvar gi;
  generate for (gi = 0; gi < NI; gi = gi + 1) begin : G
    collision_detect #(.AW(24), .AH(24)) u(.ax({2'b0, pl_x}), .ay(pl_y), .bx({2'b0, ix[gi]}), .by(iy[gi]),
      .bw(10'd16), .bh(10'd16), .ov(ov[gi]));
    assign ix_f[gi*10 +: 10] = ix[gi]; assign iy_f[gi*12 +: 12] = iy[gi];
    assign it_f[gi*4 +: 4] = it[gi];   assign ia_f[gi] = ia[gi];
  end endgenerate
  assign v0   = boost ? -10'sd352 : ((spring != 0) ? -10'sd288 : -10'sd224);   // 22 / 18 / 14 px per frame
  assign jet = (jet_t != 0); assign para = (para_t != 0); assign star = (star_t != 0); assign x2 = (x2_t != 0);
  assign eff = {x2, star, shield, para, jet, (spring != 0), boost};
  wire signed [11:0] sd = $signed({4'b0, d});
  wire [3:0] r = rnd[27:24];
  wire [7:0] r9 = r * 4'd9;
  wire [3:0] rt = r9[7:4] + 4'd1;   // 1..9, near-uniform
  wire free0 = !ia[0], free1 = !ia[1], free2 = !ia[2];
  always @(posedge clk) begin
    hp_add <= 2'd0;
    if (np_pulse) begin np_seen <= 1; sx <= np_x; sy <= np_y; end
    if (shield_use) shield <= 1'b0;
    if (bounce_used) begin if (boost) boost <= 1'b0; else if (spring != 0) spring <= spring - 1'b1; end
    if (init) begin
      jet_t <= 0; para_t <= 0; star_t <= 0; x2_t <= 0; shield <= 0; spring <= 0; boost <= 0;
      ia[0] <= 0; ia[1] <= 0; ia[2] <= 0; run <= 0; np_seen <= 0; idx <= 0;
    end else if (tick && !run) begin
      run <= 1; idx <= 0;
      if (jet_t != 0) jet_t <= jet_t - 1'b1;   if (para_t != 0) para_t <= para_t - 1'b1;
      if (star_t != 0) star_t <= star_t - 1'b1; if (x2_t != 0) x2_t <= x2_t - 1'b1;
    end else if (run) begin
      if (idx < NI) begin
        if (ia[idx] && ov[idx]) begin
          ia[idx] <= 0;
          case (it[idx])
            4'd1: hp_add <= 2'd1;  4'd2: hp_add <= 2'd2;  4'd3: boost <= 1'b1;  4'd4: spring <= 2'd3;
            4'd5: jet_t <= 8'd150; 4'd6: para_t <= 8'd240; 4'd7: shield <= 1'b1; 4'd8: star_t <= 9'd300;
            default: x2_t <= 10'd600;
          endcase
        end else if (iy[idx] + sd >= 12'sd480) ia[idx] <= 0;
        else iy[idx] <= iy[idx] + sd;
        idx <= idx + 1'b1;
      end else if (idx < 4'd15) idx <= idx + 1'b1;   // wait for platform_mgr (12 platforms) to finish spawning
      else begin
        if (np_seen && (rain || rnd[4:0] == 5'd0)   /* 1 in 32 new platforms (every new one during bonus rain) */ && (free0 || free1 || free2)) begin
          if (free0) begin ix[0] <= sx + 10'd24; iy[0] <= sy - 12'sd16; it[0] <= rt; ia[0] <= 1; end
          else if (free1) begin ix[1] <= sx + 10'd24; iy[1] <= sy - 12'sd16; it[1] <= rt; ia[1] <= 1; end
          else begin ix[2] <= sx + 10'd24; iy[2] <= sy - 12'sd16; it[2] <= rt; ia[2] <= 1; end
        end
        np_seen <= 0; run <= 0;
      end
    end
  end
endmodule
