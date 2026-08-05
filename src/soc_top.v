`timescale 1ns/1ps

//======================================================================
// soc_top
//   Small 32-bit single-cycle SoC.
//
//   Memory map (word-aligned byte addresses):
//     0x0000_0000 - 0x0000_03FF : Data RAM        (data_memory)
//     0x0000_0400 - 0x0000_07FF : APB SRAM        (apb_top loopback)
//     0x0000_0800 - 0x0000_0FFF : Peripheral regs
//        +0x000 GPIO DIR         +0x050 SPI TX
//        +0x004 GPIO OUT         +0x054 SPI GO
//        +0x008 GPIO IN          +0x058 SPI RX
//        +0x010 PWM DUTY         +0x05C SPI DONE
//        +0x020 TIM CTRL         +0x060 I2C ADDR
//        +0x024 TIM LOAD         +0x064 I2C DIN
//        +0x028 TIM COUNT        +0x068 I2C RW
//        +0x02C TIM TIMEOUT      +0x06C I2C GO
//        +0x030 UART TX          +0x070 I2C DOUT
//        +0x034 UART TX GO       +0x074 I2C ACK
//        +0x038 UART TX DONE     +0x078 I2C BUSY
//        +0x03C UART RX          +0x080 IRQ ACK
//        +0x040 UART RX VALID    +0x084 IRQ STATUS
//                                +0x088 IRQ ID
//
//   The APB block is multi-cycle (APB 2-phase protocol), so a store
//   or load to 0x400-0x7FF asserts 'hold' on the CPU until the
//   transfer completes.  RAM and peripheral registers are reached in
//   a single cycle.
//======================================================================

module soc_top #(
    parameter UART_CLKS_PER_BIT = 100,   // simulation speed (9600 baud ~= 5208)
    parameter I2C_PRESCALER     = 10,
    parameter SPI_CLK_DIV       = 4
)(
    input  wire        clk,
    input  wire        rst_n,

    // GPIO
    input  wire [7:0]  gpio_in,
    output wire [7:0]  gpio_out,
    output wire [7:0]  gpio_oe,

    // PWM
    output wire        pwm_out,

    // UART
    output wire        uart_txd,
    input  wire        uart_rxd,

    // SPI
    output wire        spi_sclk,
    output wire        spi_mosi,
    input  wire        spi_miso,
    output wire        spi_cs_n,

    // I2C
    inout  wire        i2c_scl,
    inout  wire        i2c_sda,

    // Interrupts
    output wire        cpu_irq,
    output wire [1:0]  irq_id,

    // Debug / monitor
    output wire [31:0] dbg_pc,
    output wire [31:0] dbg_mem_addr,
    output wire        dbg_mem_read,
    output wire        dbg_mem_write,
    output wire        dbg_mem_valid,
    output wire        dbg_hold
);

    //------------------------------------------------------------
    // Reset (peripherals use an active-high reset)
    //------------------------------------------------------------
    wire rst = ~rst_n;

    //------------------------------------------------------------
    // CPU <-> bus
    //------------------------------------------------------------
    wire [31:0] pc;
    wire [31:0] mem_addr;
    wire [31:0] store_data;
    wire [31:0] mem_data;
    wire        mem_read;
    wire        mem_write;
    wire        mem_valid;
    wire        hold;

    wire [31:0] ram_read_data;

    //------------------------------------------------------------
    // Region decode
    //------------------------------------------------------------
    wire ram_region    = (mem_addr[31:10] == 22'd0);
    wire apb_region    = (mem_addr[31:11] == 21'd0) && mem_addr[10];
    wire periph_region = (mem_addr[31:12] == 20'd0) && mem_addr[11];

    //------------------------------------------------------------
    // CPU
    //------------------------------------------------------------
    cpu u_cpu (
        .clk        (clk),
        .rst_n      (rst_n),
        .hold       (hold),
        .mem_data   (mem_data),
        .pc         (pc),
        .mem_addr   (mem_addr),
        .store_data (store_data),
        .mem_read   (mem_read),
        .mem_write  (mem_write),
        .mem_valid  (mem_valid)
    );

    //------------------------------------------------------------
    // Data RAM @ 0x0000_0000
    //------------------------------------------------------------
    data_memory u_ram (
        .clk        (clk),
        .mem_read   (ram_region && mem_read),
        .mem_write  (ram_region && mem_write && !hold),
        .address    (mem_addr),
        .write_data (store_data),
        .read_data  (ram_read_data)
    );

    //------------------------------------------------------------
    // APB SRAM @ 0x0000_0400 (multi-cycle, holds the CPU)
    //------------------------------------------------------------
    wire [31:0] apb_paddr;
    wire [31:0] apb_pwdata;
    wire        apb_psel;
    wire        apb_penable;
    wire        apb_pwrite;
    wire [31:0] apb_prdata;
    wire        apb_pready;
    wire        apb_pslverr;

    wire apb_go = apb_region && mem_valid && !apb_busy;

    assign hold = apb_go || apb_busy;

    reg        apb_busy;
    reg  [3:0] apb_cnt;
    reg [31:0] apb_rdata_q;

    wire apb_read_done = apb_pready && apb_psel && apb_penable;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            apb_busy    <= 1'b0;
            apb_cnt     <= 4'd0;
            apb_rdata_q <= 32'd0;
        end else begin
            if (apb_go) begin
                apb_busy <= 1'b1;
                apb_cnt  <= 4'd0;
            end else if (apb_busy) begin
                if (apb_cnt == 4'd7)
                    apb_busy <= 1'b0;
                else
                    apb_cnt <= apb_cnt + 4'd1;
            end

            if (apb_read_done)
                apb_rdata_q <= apb_prdata;
        end
    end

    apb_top #(
        .ADDR_WIDTH (32),
        .DATA_WIDTH (32)
    ) u_apb (
        .PCLK       (clk),
        .PRESETn    (rst_n),
        .start      (apb_go),
        .trans_addr (mem_addr),
        .trans_wdata(store_data),
        .trans_write(mem_write),
        .PADDR      (apb_paddr),
        .PWDATA     (apb_pwdata),
        .PSEL       (apb_psel),
        .PENABLE    (apb_penable),
        .PWRITE     (apb_pwrite),
        .PRDATA     (apb_prdata),
        .PREADY     (apb_pready),
        .PSLVERR    (apb_pslverr)
    );

    //------------------------------------------------------------
    // Read data mux
    //------------------------------------------------------------
    assign mem_data = (apb_region && mem_read)    ? apb_rdata_q :
                      (periph_region && mem_read) ? periph_rdata :
                      (ram_region && mem_read)    ? ram_read_data :
                                                    32'd0;

    //============================================================
    // Peripherals
    //============================================================

    //------------------------------------------------------------
    // GPIO @ 0x800 (DIR/OUT/IN)
    //------------------------------------------------------------
    wire [7:0] gpio_rdata;
    wire [7:0] gpio_out_w;
    wire [7:0] gpio_oe_w;

    wire gpio_wr = periph_region && mem_write && !hold && (mem_addr[9:4] == 6'd0);

    gpio8 u_gpio (
        .clk     (clk),
        .rst     (rst),
        .wr_en   (gpio_wr),
        .addr    (mem_addr[3:2]),
        .wdata   (store_data[7:0]),
        .gpio_in (gpio_in),
        .gpio_out(gpio_out_w),
        .gpio_oe (gpio_oe_w),
        .rdata   (gpio_rdata)
    );

    assign gpio_out = gpio_out_w;
    assign gpio_oe  = gpio_oe_w;

    //------------------------------------------------------------
    // PWM @ 0x810 (duty)
    //------------------------------------------------------------
    reg [7:0] pwm_duty_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pwm_duty_reg <= 8'd0;
        else if (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h010))
            pwm_duty_reg <= store_data[7:0];
    end

    pwm u_pwm (
        .clk    (clk),
        .rst_n  (rst_n),
        .duty   (pwm_duty_reg),
        .pwm_out(pwm_out)
    );

    //------------------------------------------------------------
    // Timer @ 0x820
    //------------------------------------------------------------
    reg        timer_enable_reg;
    reg [31:0] timer_load_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            timer_enable_reg <= 1'b0;
            timer_load_reg   <= 32'd0;
        end else begin
            if (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h020))
                timer_enable_reg <= store_data[0];
            if (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h024))
                timer_load_reg <= store_data;
        end
    end

    wire [31:0] timer_count;
    wire        timer_timeout;

    timer #(
        .WIDTH (32)
    ) u_timer (
        .clk        (clk),
        .rst_n      (rst_n),
        .enable     (timer_enable_reg),
        .load       (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h024)),
        .load_value (timer_load_reg),
        .timeout    (timer_timeout),
        .count      (timer_count)
    );

    //------------------------------------------------------------
    // UART @ 0x830
    //------------------------------------------------------------
    reg [7:0] uart_tx_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            uart_tx_reg <= 8'd0;
        else if (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h030))
            uart_tx_reg <= store_data[7:0];
    end

    wire uart_tx_go = periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h034);
    wire uart_tx_done;

    uart_tx u_uart_tx (
        .clk     (clk),
        .rst     (rst),
        .tx_start(uart_tx_go),
        .tx_data ({24'd0, uart_tx_reg}),
        .tx      (uart_txd),
        .tx_done (uart_tx_done)
    );

    wire [7:0] uart_rx_data;
    wire       uart_rx_valid;

    uart_rx #(
        .CLKS_PER_BIT (UART_CLKS_PER_BIT)
    ) u_uart_rx (
        .clk       (clk),
        .rst       (rst),
        .rx        (uart_rxd),
        .data_out  (uart_rx_data),
        .data_valid(uart_rx_valid)
    );

    //------------------------------------------------------------
    // SPI @ 0x850
    //------------------------------------------------------------
    reg [7:0] spi_tx_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            spi_tx_reg <= 8'd0;
        else if (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h050))
            spi_tx_reg <= store_data[7:0];
    end

    wire spi_go = periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h054);
    wire [7:0] spi_rx_data;
    wire       spi_done;

    spi_master #(
        .CLK_DIV (SPI_CLK_DIV)
    ) u_spi_master (
        .clk    (clk),
        .rst_n  (rst_n),
        .start  (spi_go),
        .tx_data(spi_tx_reg),
        .rx_data(spi_rx_data),
        .done   (spi_done),
        .sclk   (spi_sclk),
        .mosi   (spi_mosi),
        .miso   (spi_miso),
        .cs_n   (spi_cs_n)
    );

    //------------------------------------------------------------
    // I2C @ 0x860
    //------------------------------------------------------------
    reg [7:0] i2c_addr_reg;
    reg [7:0] i2c_din_reg;
    reg       i2c_rw_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            i2c_addr_reg <= 8'd0;
            i2c_din_reg  <= 8'd0;
            i2c_rw_reg   <= 1'b0;
        end else begin
            if (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h060))
                i2c_addr_reg <= store_data[7:0];
            if (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h064))
                i2c_din_reg  <= store_data[7:0];
            if (periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h068))
                i2c_rw_reg   <= store_data[0];
        end
    end

    wire i2c_go = periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h06C);
    wire [7:0] i2c_dout;
    wire       i2c_ack;
    wire       i2c_busy;

    i2c_master #(
        .PRESCALER (I2C_PRESCALER)
    ) u_i2c (
        .clk   (clk),
        .rst_n (rst_n),
        .start (i2c_go),
        .rw    (i2c_rw_reg),
        .addr  (i2c_addr_reg),
        .din   (i2c_din_reg),
        .dout  (i2c_dout),
        .ack   (i2c_ack),
        .busy  (i2c_busy),
        .scl   (i2c_scl),
        .sda   (i2c_sda)
    );

    //------------------------------------------------------------
    // Interrupt controller
    //------------------------------------------------------------
    wire irq_ack = periph_region && mem_write && !hold && (mem_addr[9:0] == 12'h080);

    wire [3:0] irq;
    assign irq[0] = uart_rx_valid;
    assign irq[1] = spi_done;
    assign irq[2] = timer_timeout;
    assign irq[3] = uart_tx_done;

    interrupt_controller u_irq (
        .clk   (clk),
        .rst   (rst),
        .irq   (irq),
        .ack   (irq_ack),
        .cpu_irq(cpu_irq),
        .irq_id(irq_id)
    );

    //------------------------------------------------------------
    // Peripheral read mux
    //------------------------------------------------------------
    reg [31:0] periph_rdata;

    always @(*) begin
        case (mem_addr[9:0])
            12'h000, 12'h004, 12'h008: periph_rdata = {24'd0, gpio_rdata};
            12'h010:                   periph_rdata = {24'd0, pwm_duty_reg};
            12'h020:                   periph_rdata = {31'd0, timer_enable_reg};
            12'h024:                   periph_rdata = timer_load_reg;
            12'h028:                   periph_rdata = timer_count;
            12'h02C:                   periph_rdata = {31'd0, timer_timeout};
            12'h030:                   periph_rdata = {24'd0, uart_tx_reg};
            12'h038:                   periph_rdata = {31'd0, uart_tx_done};
            12'h03C:                   periph_rdata = {24'd0, uart_rx_data};
            12'h040:                   periph_rdata = {31'd0, uart_rx_valid};
            12'h050:                   periph_rdata = {24'd0, spi_tx_reg};
            12'h058:                   periph_rdata = {24'd0, spi_rx_data};
            12'h05C:                   periph_rdata = {31'd0, spi_done};
            12'h060:                   periph_rdata = {24'd0, i2c_addr_reg};
            12'h064:                   periph_rdata = {24'd0, i2c_din_reg};
            12'h068:                   periph_rdata = {31'd0, i2c_rw_reg};
            12'h070:                   periph_rdata = {24'd0, i2c_dout};
            12'h074:                   periph_rdata = {31'd0, i2c_ack};
            12'h078:                   periph_rdata = {31'd0, i2c_busy};
            12'h080:                   periph_rdata = {31'd0, irq_ack};
            12'h084:                   periph_rdata = {31'd0, cpu_irq};
            12'h088:                   periph_rdata = {30'd0, irq_id};
            default:                   periph_rdata = 32'd0;
        endcase
    end

    //------------------------------------------------------------
    // Debug outputs
    //------------------------------------------------------------
    assign dbg_pc         = pc;
    assign dbg_mem_addr   = mem_addr;
    assign dbg_mem_read   = mem_read;
    assign dbg_mem_write  = mem_write;
    assign dbg_mem_valid  = mem_valid;
    assign dbg_hold       = hold;

endmodule
