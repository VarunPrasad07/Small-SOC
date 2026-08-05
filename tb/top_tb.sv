`timescale 1ns/1ps

`include "soc_tb_pkg.sv"
`include "interface.sv"
`include "transaction.sv"
`include "generator.sv"
`include "driver.sv"
`include "monitor.sv"
`include "scoreboard.sv"
`include "environment.sv"

//=====================================================================
// top_tb
//   Top-level verification module: clock generation, DUT instantiation
//   and environment launch.
//=====================================================================

module top_tb;

    soc_if vif();

    soc_top #(
        .UART_CLKS_PER_BIT (soc_tb_pkg::UART_CLKS_PER_BIT),
        .I2C_PRESCALER     (10),
        .SPI_CLK_DIV       (4)
    ) dut (
        .clk          (vif.clk),
        .rst_n        (vif.rst_n),
        .gpio_in      (vif.gpio_in),
        .gpio_out     (vif.gpio_out),
        .gpio_oe      (vif.gpio_oe),
        .pwm_out      (vif.pwm_out),
        .uart_txd     (vif.uart_txd),
        .uart_rxd     (vif.uart_rxd),
        .spi_sclk     (vif.spi_sclk),
        .spi_mosi     (vif.spi_mosi),
        .spi_miso     (vif.spi_miso),
        .spi_cs_n     (vif.spi_cs_n),
        .i2c_scl      (vif.i2c_scl),
        .i2c_sda      (vif.i2c_sda),
        .cpu_irq      (vif.cpu_irq),
        .irq_id       (vif.irq_id),
        .dbg_pc       (vif.dbg_pc),
        .dbg_mem_addr (vif.dbg_mem_addr),
        .dbg_mem_read (vif.dbg_mem_read),
        .dbg_mem_write(vif.dbg_mem_write),
        .dbg_mem_valid(vif.dbg_mem_valid),
        .dbg_hold     (vif.dbg_hold)
    );

    environment env;

    //------------------------------------------------------------
    // Clock
    //------------------------------------------------------------
    initial begin
        vif.clk = 1'b0;
        forever #(soc_tb_pkg::CLK_PERIOD_NS / 2) vif.clk = ~vif.clk;
    end

    //------------------------------------------------------------
    // Initial (idle) values
    //------------------------------------------------------------
    initial begin
        vif.rst_n    = 1'b1;
        vif.gpio_in  = 8'h00;
        vif.uart_rxd = 1'b1;
        vif.spi_miso = 1'b1;
        vif.sim_done = 1'b0;
    end

    //------------------------------------------------------------
    // Trace (optional): ./Vtop_tb +trace  ->  top_tb.vcd
    //------------------------------------------------------------
    initial begin
        if ($test$plusargs("trace")) begin
            $dumpfile("top_tb.vcd");
            $dumpvars(0, top_tb);
        end
    end

    //------------------------------------------------------------
    // Environment
    //------------------------------------------------------------
    initial begin
        env = new(vif);
        $display("[TB] ===================================================================");
        $display("[TB] soc_top verification started");
        $display("[TB] ===================================================================");
        env.run();
        $display("[TB] Environment finished, ending simulation");
        $finish;
    end

    //------------------------------------------------------------
    // Watchdog
    //------------------------------------------------------------
    initial begin
        #200_000;   // 200 us
        $display("[TB] TIMEOUT: watchdog fired - simulation did not finish");
        $finish;
    end

endmodule
