`timescale 1ns/1ps

module uart_rx #(
    parameter CLKS_PER_BIT = 5208   // 50MHz / 9600 baud
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    output reg [7:0]  data_out,
    output reg        data_valid
);

    // State Encoding
    localparam IDLE  = 2'b00;
    localparam START = 2'b01;
    localparam DATA  = 2'b10;
    localparam STOP  = 2'b11;

    reg [1:0] state;

    reg [12:0] baud_count;
    reg [2:0]  bit_count;
    reg [7:0]  shift_reg;

    always @(posedge clk or posedge rst)
    begin
        if (rst)
        begin
            state      <= IDLE;
            baud_count <= 0;
            bit_count  <= 0;
            shift_reg  <= 0;
            data_out   <= 0;
            data_valid <= 0;
        end
        else
        begin
            // data_valid is HIGH for only one clock
            data_valid <= 0;

            case(state)

            //-----------------------------------
            // IDLE STATE
            //-----------------------------------
            IDLE:
            begin
                baud_count <= 0;
                bit_count  <= 0;

                if(rx == 0)
                    state <= START;
            end

            //-----------------------------------
            // START BIT
            //-----------------------------------
            START:
            begin
                if(baud_count == (CLKS_PER_BIT/2)-1)
                begin
                    baud_count <= 0;

                    if(rx == 0)
                        state <= DATA;
                    else
                        state <= IDLE;
                end
                else
                    baud_count <= baud_count + 1;
            end

            //-----------------------------------
            // DATA BITS
            //-----------------------------------
            DATA:
            begin
                if(baud_count == CLKS_PER_BIT-1)
                begin
                    baud_count <= 0;

                    // Store received bit
                    shift_reg[bit_count] <= rx;

                    if(bit_count == 7)
                    begin
                        bit_count <= 0;
                        state <= STOP;
                    end
                    else
                        bit_count <= bit_count + 1;
                end
                else
                    baud_count <= baud_count + 1;
            end

            //-----------------------------------
            // STOP BIT
            //-----------------------------------
            STOP:
            begin
                if(baud_count == CLKS_PER_BIT-1)
                begin
                    baud_count <= 0;

                    if(rx == 1)
                    begin
                        data_out   <= shift_reg;
                        data_valid <= 1;
                    end

                    state <= IDLE;
                end
                else
                    baud_count <= baud_count + 1;
            end

            default:
                state <= IDLE;

            endcase
        end
    end

endmodule