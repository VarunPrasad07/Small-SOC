module apb_top #(
  parameter ADDR_WIDTH = 32,
  parameter DATA_WIDTH = 32
)(
  input  wire                     PCLK,
  input  wire                     PRESETn,
  input  wire                     start,
  input  wire [ADDR_WIDTH-1:0]    trans_addr,
  input  wire [DATA_WIDTH-1:0]    trans_wdata,
  input  wire                     trans_write,
  output [ADDR_WIDTH-1:0]         PADDR,
  output [DATA_WIDTH-1:0]         PWDATA,
  output                          PSEL,
  output                          PENABLE,
  output                          PWRITE,
  output [DATA_WIDTH-1:0]         PRDATA,
  output                          PREADY,
  output                          PSLVERR
);

  wire [ADDR_WIDTH-1:0]  paddr_int;
  wire [DATA_WIDTH-1:0]  pwdata_int;
  wire                   psel_int;
  wire                   penable_int;
  wire                   pwrite_int;
  wire [DATA_WIDTH-1:0]  prdata_int;
  wire                   pready_int;
  wire                   pslverr_int;

  assign PADDR    = paddr_int;
  assign PWDATA   = pwdata_int;
  assign PSEL     = psel_int;
  assign PENABLE  = penable_int;
  assign PWRITE   = pwrite_int;
  assign PRDATA   = prdata_int;
  assign PREADY   = pready_int;
  assign PSLVERR  = pslverr_int;

  apb_master #(
    .ADDR_WIDTH(ADDR_WIDTH),
    .DATA_WIDTH(DATA_WIDTH)
  ) u_master (
    .PCLK        (PCLK),
    .PRESETn     (PRESETn),
    .start       (start),
    .trans_addr  (trans_addr),
    .trans_wdata (trans_wdata),
    .trans_write (trans_write),
    .PADDR       (paddr_int),
    .PWDATA      (pwdata_int),
    .PSEL        (psel_int),
    .PENABLE     (penable_int),
    .PWRITE      (pwrite_int),
    .PRDATA      (prdata_int),
    .PREADY      (pready_int),
    .PSLVERR     (pslverr_int)
  );

  apb_slave #(
    .SLAVE_ADDR_WIDTH(ADDR_WIDTH),
    .SLAVE_DATA_WIDTH(DATA_WIDTH),
    .MEMORY_SIZE(1024)
  ) u_slave (
    .PCLK    (PCLK),
    .PRESETn (PRESETn),
    .PADDR   (paddr_int),
    .PWDATA  (pwdata_int),
    .PSEL    (psel_int),
    .PENABLE (penable_int),
    .PWRITE  (pwrite_int),
    .PRDATA  (prdata_int),
    .PREADY  (pready_int),
    .PSLVERR (pslverr_int)
  );

endmodule
