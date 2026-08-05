module apb_master #(
  parameter ADDR_WIDTH = 32,
  parameter DATA_WIDTH = 32
)(
  input  wire                     PCLK,
  input  wire                     PRESETn,
  input  wire                     start,
  input  wire [ADDR_WIDTH-1:0]    trans_addr,
  input  wire [DATA_WIDTH-1:0]    trans_wdata,
  input  wire                     trans_write,
  output reg [ADDR_WIDTH-1:0]     PADDR,
  output reg [DATA_WIDTH-1:0]     PWDATA,
  output reg                      PSEL,
  output reg                      PENABLE,
  output reg                      PWRITE,
  input  wire [DATA_WIDTH-1:0]    PRDATA,
  input  wire                     PREADY,
  input  wire                     PSLVERR
);

  localparam STATE_IDLE   = 3'd0;
  localparam STATE_SETUP  = 3'd1;
  localparam STATE_ACCESS = 3'd2;
  localparam STATE_DONE   = 3'd3;

  reg [2:0] state;

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      state   <= STATE_IDLE;
      PADDR   <= {ADDR_WIDTH{1'b0}};
      PWDATA  <= {DATA_WIDTH{1'b0}};
      PSEL    <= 1'b0;
      PENABLE <= 1'b0;
      PWRITE  <= 1'b0;
    end else begin
      case (state)
        STATE_IDLE: begin
          PSEL    <= 1'b0;
          PENABLE <= 1'b0;
          if (start) begin
            PADDR   <= trans_addr;
            PWDATA  <= trans_wdata;
            PWRITE  <= trans_write;
            PSEL    <= 1'b1;
            state   <= STATE_SETUP;
          end
        end
        STATE_SETUP: begin
          PENABLE <= 1'b1;
          state   <= STATE_ACCESS;
        end
        STATE_ACCESS: begin
          if (PREADY) begin
            PSEL    <= 1'b0;
            PENABLE <= 1'b0;
            state   <= STATE_DONE;
          end
        end
        STATE_DONE: begin
          state <= STATE_IDLE;
        end
        default: state <= STATE_IDLE;
      endcase
    end
  end

endmodule
