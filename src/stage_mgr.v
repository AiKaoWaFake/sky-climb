// Random stage selection (every 2048 px climbed) + per-stage rules (stage_config)
// stage: 0 Grassland, 1 Clouds, 2 Space, 3 Stormy, 4 Glacier.  g in px/frame^2 *16, acc/dec in px/frame *4
module stage_mgr(input clk, input init, input tick, input [7:0] d, input [31:0] rnd,
  output reg [2:0] stage, output [4:0] g, output [4:0] acc, output [4:0] dec,
  output reg signed [5:0] wind, output reg wind_warn, output mix, output shard_en);
  reg [11:0] climb; reg sp_low; reg [8:0] sp_t, wt; reg [1:0] wph; reg wdir;
  wire [11:0] cn = climb + d;
  wire [2:0] r5   = (rnd[2:0] >= 3'd5) ? rnd[2:0] - 3'd5 : rnd[2:0];
  wire [2:0] pick = (r5 == stage) ? ((stage == 3'd4) ? 3'd0 : stage + 3'd1) : r5;   // never the same twice
  assign g   = (stage == 3'd2) ? (sp_low ? 5'd4 : 5'd12) : 5'd8;   // Space: random low/high gravity
  assign acc = (stage == 3'd4) ? 5'd2 : 5'd20;                      // Glacier: slippery
  assign dec = (stage == 3'd4) ? 5'd1 : 5'd20;
  assign mix = (stage == 3'd1);                                     // Clouds: moving + breakable platforms
  assign shard_en = (stage == 3'd4);                                // Glacier: ice shards
  always @(posedge clk) begin
    if (init) begin stage <= 0; climb <= 0; sp_low <= 0; sp_t <= 9'd100; wph <= 0; wt <= 9'd150; wind <= 0; wind_warn <= 0; wdir <= 0; end
    else if (tick) begin
      climb <= cn; if (cn[11] != climb[11]) stage <= pick;
      if (sp_t == 0) begin sp_low <= rnd[8]; sp_t <= 9'd120 + rnd[7:0]; end else sp_t <= sp_t - 1'b1;
      if (stage != 3'd3) begin wph <= 0; wind <= 0; wind_warn <= 0; wt <= 9'd100; end
      else case (wph)
        2'd0: if (wt == 0) begin wph <= 1; wt <= 9'd30; wdir <= rnd[0]; wind_warn <= 1; end else wt <= wt - 1'b1;
        2'd1: if (wt == 0) begin wph <= 2; wt <= 9'd90; wind_warn <= 0; wind <= wdir ? 6'sd6 : -6'sd6; end else wt <= wt - 1'b1;
        default: if (wt == 0) begin wph <= 0; wt <= 9'd100 + rnd[7:0]; wind <= 0; end else wt <= wt - 1'b1;
      endcase
    end
  end
endmodule
