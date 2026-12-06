// ADXL362 accelerometer reader (SPI mode 0, ~1 MHz). Powers up measurement mode, then reads the
// 8-bit X register (0x08, +-2 g, ~16 mg/LSB) about once per millisecond.
module accel_spi #(parameter PWR_WAIT = 2000000, GAP = 100000)(
  input clk, input rst, output reg sclk, output reg csn, output reg mosi, input miso,
  output reg signed [7:0] ax, output reg signed [7:0] ay, output reg valid);
  localparam HALF = 50;                      // 100 MHz / (2*50) = 1 MHz SCLK
  reg [23:0] tx, rx; reg [4:0] bitn; reg [6:0] div; reg [21:0] wc; reg [1:0] st; reg init_done; reg cur_axis;
  always @(posedge clk) begin
    if (rst) begin sclk <= 0; csn <= 1; mosi <= 0; st <= 0; wc <= 0; div <= 0; bitn <= 0; valid <= 0; init_done <= 0; ax <= 0; ay <= 0; cur_axis <= 0; end
    else case (st)
      2'd0: begin                             // wait for the sensor to power up, then write POWER_CTL = measure
        csn <= 1; sclk <= 0;
        if (wc == PWR_WAIT) begin wc <= 0; tx <= {8'h0A, 8'h2D, 8'h02}; csn <= 0; bitn <= 0; div <= 0; mosi <= 0; st <= 2'd1; end
        else wc <= wc + 1'b1;
      end
      2'd1: begin                             // shift a 24-bit frame: data out on falling edge, sampled on rising edge
        if (div == HALF-1) begin
          div <= 0;
          if (!sclk) begin sclk <= 1; rx <= {rx[22:0], miso}; end
          else begin
            sclk <= 0;
            if (bitn == 5'd23) begin st <= 2'd2; csn <= 1; wc <= 0; bitn <= 0; end
            else begin bitn <= bitn + 1'b1; tx <= {tx[22:0], 1'b0}; mosi <= tx[22]; end
          end
        end else div <= div + 1'b1;
      end
      default: begin                          // gap between frames; first frame was the write, then keep reading X
        if (wc == GAP) begin
          if (init_done) begin if (cur_axis) ay <= rx[7:0]; else ax <= rx[7:0]; valid <= 1; end
          cur_axis <= init_done ? ~cur_axis : 1'b0;                              // alternate X (0x08) and Y (0x09)
          tx <= {8'h0B, (init_done && !cur_axis) ? 8'h09 : 8'h08, 8'h00};
          init_done <= 1; wc <= 0; csn <= 0; bitn <= 0; div <= 0; mosi <= 0; st <= 2'd1;
        end else wc <= wc + 1'b1;
      end
    endcase
  end
endmodule
