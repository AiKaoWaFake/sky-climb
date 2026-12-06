// Platform array: spawn, scroll, moving/breakable types, landing detection.
// Vertical gap grows with lvl (see difficulty.v): lvl 0 = 44..79 px, lvl 15 = 89..109 px (jump height is >= 130 px in every stage).
// One platform is processed per clock after each game tick (keeps logic shallow and timing easy).
module platform_mgr #(parameter NP = 12)(
  input clk, input init, input tick, input [7:0] d, input [31:0] rnd, input mix, input [3:0] lvl,
  input [9:0] pl_x, input signed [11:0] prev_feet, input signed [11:0] new_feet, input falling,
  output reg land, output reg signed [11:0] land_y,
  output reg np_pulse, output reg [9:0] np_x, output reg signed [11:0] np_y,
  output [NP*10-1:0] px_f, output [NP*12-1:0] py_f, output [NP*2-1:0] pt_f, output [NP-1:0] pa_f);
  reg [9:0] px [0:NP-1]; reg signed [11:0] py [0:NP-1]; reg [1:0] pt [0:NP-1]; reg pa [0:NP-1]; reg pd [0:NP-1];
  reg signed [11:0] top_y, land_t; reg last_brk, run, ini, land_hit; reg [3:0] idx;
  wire [NP-1:0] lh;
  genvar gi;
  generate for (gi = 0; gi < NP; gi = gi + 1) begin : G
    land_detect #(.PW(24), .PLW(64)) u(.px({2'b0, pl_x}), .plx({2'b0, px[gi]}), .top(py[gi]),
      .prev_feet(prev_feet), .new_feet(new_feet), .falling(falling), .hit(lh[gi]));
    assign px_f[gi*10 +: 10] = px[gi]; assign py_f[gi*12 +: 12] = py[gi];
    assign pt_f[gi*2 +: 2] = pt[gi];   assign pa_f[gi] = pa[gi];
  end endgenerate
  // next platform x = previous x +/-128 px (wraps inside 0..575) so every platform stays within horizontal reach
  function [9:0] nxt(input [9:0] lx, input [7:0] r);
    reg signed [11:0] s;
    begin s = $signed({2'b0, lx}) + $signed({4'b0, r}) - 12'sd128;
      if (s < 0) s = s + 12'sd576; else if (s >= 12'sd576) s = s - 12'sd576; nxt = s[9:0]; end
  endfunction
  reg [9:0] last_x;
  wire signed [11:0] sd = $signed({4'b0, d});
  reg signed [11:0] ny; reg [9:0] nx; reg [1:0] nt; reg [6:0] gp;
  wire [6:0] gmin = 7'd44 + {lvl, 1'b0} + {3'b0, lvl};                    // 44 + 3*lvl
  wire [10:0] gprod = rnd[14:10] * (6'd36 - {2'b0, lvl});                  // random part 0..35-lvl
  wire [6:0] gap0 = gmin + gprod[10:5];
  always @(posedge clk) begin
    land <= 1'b0; np_pulse <= 1'b0;
    if (init) begin ini <= 1; run <= 1; idx <= 0; top_y <= 12'sd440; last_brk <= 0; land_hit <= 0; end
    else if (tick && !run) begin run <= 1; ini <= 0; idx <= 0; top_y <= top_y + sd; land_hit <= 0; end
    else if (run) begin
      if (idx < NP) begin
        if (ini) begin   // initial layout: platform 0 under the player, others stacked upward
          px[idx] <= (idx == 0) ? 10'd288 : nxt(last_x, rnd[7:0]); last_x <= (idx == 0) ? 10'd288 : nxt(last_x, rnd[7:0]);
          py[idx] <= 12'sd440 - $signed({8'b0, idx}) * 12'sd60;
          pt[idx] <= 0; pa[idx] <= 1; pd[idx] <= rnd[12];
          if (idx == NP-1) top_y <= 12'sd440 - 12'sd60 * (NP-1);
        end else begin
          if (lh[idx] && pa[idx]) begin
            if (pt[idx] == 2'd2) pa[idx] <= 0;                      // breakable: breaks, no bounce
            else begin land_hit <= 1; land_t <= py[idx]; end
          end
          if (pt[idx] == 2'd1) begin                                // moving platform
            if (pd[idx]) begin if (px[idx] >= 10'd570) pd[idx] <= 0; else px[idx] <= px[idx] + 10'd2; end
            else begin if (px[idx] <= 10'd2) pd[idx] <= 1; else px[idx] <= px[idx] - 10'd2; end
          end
          if (py[idx] + sd >= 12'sd480) begin                       // recycle above the top platform
            nt = mix ? ((rnd[17:16] == 2'd0) ? 2'd1 : ((rnd[17:16] == 2'd1 && !last_brk) ? 2'd2 : 2'd0)) : 2'd0;
            // keep Clouds fair: a breakable platform sits <= 80 px above its predecessor, the one after it <= 100 px
            gp = (nt == 2'd2 && gap0 > 7'd80) ? 7'd80 : (last_brk && gap0 > 7'd100) ? 7'd100 : gap0;
            ny = top_y - $signed({5'b0, gp});
            nx = nxt(last_x, rnd[7:0]); last_x <= nx;
            px[idx] <= nx; py[idx] <= ny; pt[idx] <= nt; pa[idx] <= 1; pd[idx] <= rnd[18];
            top_y <= ny; last_brk <= (nt == 2'd2);
            np_pulse <= 1; np_x <= nx; np_y <= ny;
          end else py[idx] <= py[idx] + sd;
        end
        idx <= idx + 1'b1;
      end else begin run <= 0; land <= land_hit; land_y <= land_t; end
    end
  end
endmodule
