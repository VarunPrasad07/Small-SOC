`ifndef SOC_TB_DRIVER_SV
`define SOC_TB_DRIVER_SV

`include "soc_tb_pkg.sv"
`include "interface.sv"
`include "transaction.sv"

//=====================================================================
// driver
//   Applies stimulus from the generator onto the interface.  The data
//   bus is owned by the CPU, so the driver only drives the externally
//   controllable inputs: reset, gpio_in, uart_rxd and spi_miso.
//=====================================================================

class driver;

    virtual soc_if vif;
    mailbox#(transaction) stim_mbox;

    function new(virtual soc_if vif, mailbox#(transaction) stim_mbox);
        this.vif       = vif;
        this.stim_mbox = stim_mbox;
    endfunction

    task run();
        automatic transaction t;

        forever begin
            stim_mbox.get(t);

            case (t.kind)
                transaction::RESET_STIM: begin
                    vif.rst_n = 1'b0;
                    repeat (4) @(posedge vif.clk);
                    vif.rst_n = 1'b1;
                end

                transaction::WAIT_STIM: begin
                    repeat (t.wait_cycles) @(posedge vif.clk);
                end

                transaction::UART_STIM: begin
                    send_uart_byte(t.uart_byte);
                end

                transaction::DONE_STIM: begin
                    vif.sim_done = 1'b1;
                end

                default: begin
                    $display("[DRV] WARNING: unexpected stimulus kind %s", t.kind_name());
                end
            endcase
        end
    endtask

    //------------------------------------------------------------------
    // send_uart_byte: 8N1 frame, LSB first, timed with the same
    //                 CLKS_PER_BIT used by the DUT uart_rx.
    //------------------------------------------------------------------
    task send_uart_byte(logic [7:0] ubyte);
        automatic logic [7:0] d = ubyte;

        vif.uart_rxd = 1'b0;                          // start bit
        repeat (soc_tb_pkg::UART_CLKS_PER_BIT) @(posedge vif.clk);

        for (int i = 0; i < 8; i++) begin             // data bits, LSB first
            vif.uart_rxd = d[i];
            repeat (soc_tb_pkg::UART_CLKS_PER_BIT) @(posedge vif.clk);
        end

        vif.uart_rxd = 1'b1;                          // stop bit
        repeat (soc_tb_pkg::UART_CLKS_PER_BIT) @(posedge vif.clk);
    endtask

endclass

`endif
