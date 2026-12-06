// Live totals (banked + current run), descending order, ties broken by lower player ID, only active players shown
module scoreboard(input clk, input frame_tick, input [2:0] n_players, input [2:0] cur, input live_en, input [13:0] run_score,
  input [399:0] names_f, input [69:0] base_f,
  output reg [399:0] row_name_f, output reg [79:0] row_bcd_f, output reg [14:0] row_id_f, output reg [4:0] row_valid);
  reg [13:0] tot [0:4]; wire [15:0] bcd [0:4]; reg [14:0] rank; reg [14:0] rid; integer i, j, r;
  reg [14:0] s;
  always @* begin
    for (i = 0; i < 5; i = i + 1) begin
      s = {1'b0, base_f[14*i +: 14]} + ((live_en && cur == i) ? {1'b0, run_score} : 15'd0);
      tot[i] = (s > 15'd9999) ? 14'd9999 : s[13:0];
    end
  end
  genvar g;
  generate for (g = 0; g < 5; g = g + 1) begin : B
    bin2bcd_seq b(.clk(clk), .start(frame_tick), .bin(tot[g]), .bcd(bcd[g]));
  end endgenerate
  always @* begin
    rank = 0; rid = 0;
    for (i = 0; i < 5; i = i + 1)
      for (j = 0; j < 5; j = j + 1)
        if (i < n_players && j < n_players && (tot[j] > tot[i] || (tot[j] == tot[i] && j < i))) rank[3*i +: 3] = rank[3*i +: 3] + 1'b1;
    for (r = 0; r < 5; r = r + 1)
      for (i = 0; i < 5; i = i + 1)
        if (i < n_players && rank[3*i +: 3] == r) rid[3*r +: 3] = i;
  end
  always @(posedge clk) begin
    for (r = 0; r < 5; r = r + 1) begin
      row_id_f[3*r +: 3] <= rid[3*r +: 3];
      row_name_f[80*r +: 80] <= names_f[80*rid[3*r +: 3] +: 80];
      row_bcd_f[16*r +: 16] <= bcd[rid[3*r +: 3]];
      row_valid[r] <= (r < n_players);
    end
  end
endmodule
