// Simple SPI slave response model for verification.
//
// Behaviour: while the bus is idle (cs_n high) it preloads the response
// register with (byte received in the previous frame) + 1. On a sclk rising
// edge it drives the current response bit onto MISO; on a sclk falling edge
// it samples MOSI into its receive register.
//
// Because the response is derived from the PREVIOUS frame's byte, the byte
// the master reads back in frame k equals (tx of frame k-1) + 1, and the
// first frame after reset returns 0x01. The testbench predictor mirrors this.
`timescale 1ns/1ps

module spi_slave (
    input  clk,
    input  rst_n,
    input  sclk,
    input  mosi,
    input  cs_n,
    output reg miso
);

    reg [7:0] rx_from_master;
    reg [7:0] resp_shift;
    reg       sclk_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            miso          <= 0;
            rx_from_master <= 0;
            resp_shift    <= 0;
            sclk_d        <= 0;
        end else begin
            sclk_d <= sclk;

            if (cs_n) begin
                resp_shift <= rx_from_master + 8'h01;
            end else begin
                if (sclk && !sclk_d) begin
                    // sclk rising edge -> drive next response bit
                    miso       <= resp_shift[7];
                    resp_shift <= {resp_shift[6:0], 1'b0};
                end
                if (!sclk && sclk_d) begin
                    // sclk falling edge -> sample MOSI (MSB first)
                    rx_from_master <= {rx_from_master[6:0], mosi};
                end
            end
        end
    end
endmodule
