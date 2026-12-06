// Shared player data: 5 names (10 chars, ASCII, space padded) and banked (accumulated) scores
module player_data(input clk, input rst, input new_game, input commit, input [2:0] commit_idx, input [79:0] commit_name,
  input bank, input [2:0] bank_idx, input [13:0] bank_val, output [399:0] names_f, output [69:0] base_f);
  reg [79:0] nm [0:4]; reg [13:0] base [0:4]; integer i;
  wire [14:0] sum = {1'b0, base[bank_idx < 5 ? bank_idx : 3'd0]} + {1'b0, bank_val};
  always @(posedge clk) begin
    if (rst || new_game) begin
      for (i = 0; i < 5; i = i + 1) begin nm[i] <= {"PLAYER ", 8'h31 + i[7:0], 16'h2020}; base[i] <= 14'd0; end
    end else begin
      if (commit && commit_idx < 5) nm[commit_idx] <= commit_name;
      if (bank && bank_idx < 5) base[bank_idx] <= (sum > 15'd9999) ? 14'd9999 : sum[13:0];
    end
  end
  assign names_f = {nm[4], nm[3], nm[2], nm[1], nm[0]};
  assign base_f = {base[4], base[3], base[2], base[1], base[0]};
endmodule
