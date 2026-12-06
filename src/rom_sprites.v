// Sprite memory: 4-bit palette indices (synchronous read -> block RAM) and 12-bit RGB444 palettes (distributed ROM).
// Index 0 = transparent for sprites/character. Edit the PNGs and re-run tools/png2mem.py to change the .mem files.
module rom4 #(parameter AW = 13, parameter FILE = "spr16.mem")(input clk, input [AW-1:0] a, output reg [3:0] q);
  reg [3:0] mem [0:(1<<AW)-1];
  initial $readmemh(FILE, mem);
  always @(posedge clk) q <= mem[a];
endmodule

module rom12 #(parameter AW = 9, parameter FILE = "spr16_pal.mem")(input [AW-1:0] a, output [11:0] q);
  reg [11:0] mem [0:(1<<AW)-1];
  initial $readmemh(FILE, mem);
  assign q = mem[a];
endmodule
