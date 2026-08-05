`timescale 1ns/1ps
module gpio8 (
    input         clk,
    input         rst,

    input         wr_en,
    input  [1:0]  addr,
    input  [7:0]  wdata,

    input  [7:0]  gpio_in,
    output [7:0]  gpio_out,
    output [7:0]  gpio_oe,

    output reg [7:0] rdata
);

    reg [7:0] dir_reg;
    reg [7:0] out_reg;
    reg [7:0] in_reg;


    always @(posedge clk or posedge rst) begin
        if (rst) begin
            dir_reg <= 8'h00;
            out_reg <= 8'h00;
        end
        else if (wr_en) begin
          case(addr)
    2'b00: dir_reg <= wdata;
    2'b01: out_reg <= wdata;
    default: ;
endcase
        end
    end

    always @(posedge clk or posedge rst) begin
        if (rst)
            in_reg <= 8'h00;
        else
            in_reg <= gpio_in;
    end

  
    always @(*) begin
        case (addr)
            2'b00: rdata = dir_reg;
            2'b01: rdata = out_reg;
            2'b10: rdata = in_reg;
            default: rdata = 8'h00;
        endcase
    end


    assign gpio_out = out_reg;
    assign gpio_oe  = dir_reg;

endmodule
