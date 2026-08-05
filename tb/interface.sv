`ifndef SOC_TB_INTERFACE_SV
`define SOC_TB_INTERFACE_SV

//=====================================================================
// soc_if
//   Bundle of every soc_top port plus test-control signals.
//   The I2C lines are tri1 (weak pull-up) because the I2C master is
//   open-drain.
//=====================================================================

interface soc_if;

    // Clock / reset
    logic        clk;
    logic        rst_n;

    // GPIO
    logic [7:0]  gpio_in;
    logic [7:0]  gpio_out;
    logic [7:0]  gpio_oe;

    // PWM
    logic        pwm_out;

    // UART
    logic        uart_txd;
    logic        uart_rxd;

    // SPI
    logic        spi_sclk;
    logic        spi_mosi;
    logic        spi_miso;
    logic        spi_cs_n;

    // I2C (open drain -> tri1)
    tri1         i2c_scl;
    tri1         i2c_sda;

    // Interrupts
    logic        cpu_irq;
    logic [1:0]  irq_id;

    // Debug / monitor bus exposed by soc_top
    logic [31:0] dbg_pc;
    logic [31:0] dbg_mem_addr;
    logic        dbg_mem_read;
    logic        dbg_mem_write;
    logic        dbg_mem_valid;
    logic        dbg_hold;

    // Test control
    logic        sim_done;

endinterface

`endif
