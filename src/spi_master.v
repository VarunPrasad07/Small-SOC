`timescale 1ns/1ps

module spi_master (
    input        clk,
    input        rst_n,
    input        start,
    input  [7:0] tx_data,
    output reg [7:0] rx_data,
    output reg   done,

    output reg   sclk,
    output reg   mosi,
    input        miso,
    output reg   cs_n
);

    parameter CLK_DIV = 4; // sclk = clk / (2*CLK_DIV)

    localparam IDLE     = 2'd0,
               TRANSFER = 2'd1,
               DONE     = 2'd2;
    reg [1:0] state;

    reg [3:0]  clk_cnt;
    reg [3:0]  bit_cnt;
    reg [7:0]  shift_out;
    reg [7:0]  shift_in;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= IDLE;
            sclk      <= 0;
            mosi      <= 0;
            cs_n      <= 1;
            done      <= 0;
            clk_cnt   <= 0;
            bit_cnt   <= 0;
            shift_out <= 0;
            shift_in  <= 0;
            rx_data   <= 0;
        end else begin
            case (state)
                IDLE: begin
                    done  <= 0;
                    cs_n  <= 1;
                    sclk  <= 0;
                    if (start) begin
                        shift_out <= tx_data;
                        bit_cnt   <= 8;
                        clk_cnt   <= 0;
                        cs_n      <= 0;
                        state     <= TRANSFER;
                    end
                end

                TRANSFER: begin
                    if (clk_cnt == CLK_DIV-1) begin
                        clk_cnt <= 0;
                        sclk    <= ~sclk;

                        if (sclk == 0) begin
                            // rising edge -> drive MOSI
                            mosi <= shift_out[7];
                        end else begin
                            // falling edge -> sample MISO, shift
                            shift_in  <= {shift_in[6:0], miso};
                            shift_out <= {shift_out[6:0], 1'b0};
                            bit_cnt   <= bit_cnt - 1;
                            if (bit_cnt == 1) state <= DONE;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 1;
                    end
                end

                DONE: begin
                    cs_n    <= 1;
                    rx_data <= shift_in;
                    done    <= 1;
                    state   <= IDLE;
                end
            endcase
        end
    end
endmodule
