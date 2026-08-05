module apb_slave #(
  parameter SLAVE_ADDR_WIDTH = 32,
  parameter SLAVE_DATA_WIDTH = 32,
  parameter MEMORY_SIZE      = 1024
)(
  input  wire                     PCLK,
  input  wire                     PRESETn,
  input  wire [SLAVE_ADDR_WIDTH-1:0] PADDR,
  input  wire [SLAVE_DATA_WIDTH-1:0] PWDATA,
  input  wire                     PSEL,
  input  wire                     PENABLE,
  input  wire                     PWRITE,
  output wire [SLAVE_DATA_WIDTH-1:0] PRDATA,
  output wire                     PREADY,
  output wire                     PSLVERR
);

  reg [SLAVE_DATA_WIDTH-1:0] mem [0:MEMORY_SIZE-1];
  reg [SLAVE_DATA_WIDTH-1:0] prdata_reg;
  reg                        pready_reg;
  reg                        pslverr_reg;
  reg                        sel_d, sel_d2;
  reg                        en_d, en_d2;

  assign PREADY  = pready_reg;
  assign PRDATA  = prdata_reg;
  assign PSLVERR = pslverr_reg;

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      prdata_reg  <= {SLAVE_DATA_WIDTH{1'b0}};
      pready_reg  <= 1'b0;
      pslverr_reg <= 1'b0;
      sel_d       <= 1'b0;
      sel_d2      <= 1'b0;
      en_d        <= 1'b0;
      en_d2       <= 1'b0;
    end else begin
      sel_d  <= PSEL;
      sel_d2 <= sel_d;
      en_d   <= PENABLE;
      en_d2  <= en_d;

      if (sel_d2 && en_d2) begin
        pready_reg <= 1'b1;
        if (PWRITE) begin
          mem[PADDR[11:2]] <= PWDATA;
          pslverr_reg <= 1'b0;
        end else begin
          prdata_reg <= mem[PADDR[11:2]];
          pslverr_reg <= 1'b0;
        end
      end else begin
        pready_reg <= 1'b0;
        pslverr_reg <= 1'b0;
      end
    end
  end

endmodule
