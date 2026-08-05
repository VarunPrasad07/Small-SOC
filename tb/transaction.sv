`ifndef SOC_TB_TRANSACTION_SV
`define SOC_TB_TRANSACTION_SV

//=====================================================================
// transaction
//   Generic item exchanged between generator / driver / monitor /
//   scoreboard.  A single class carries both stimulus (what the driver
//   must apply) and observations (what the monitor saw), distinguished
//   by the 'kind' field.
//=====================================================================

class transaction;

    typedef enum {
        RESET_STIM,   // generator -> driver : apply reset, then release
        WAIT_STIM,    // generator -> driver : wait 'wait_cycles' clocks
        UART_STIM,    // generator -> driver : transmit 'uart_byte' on uart_rxd
        DONE_STIM,    // generator -> driver : signal end of stimulus

        BUS_READ,     // monitor -> scoreboard : CPU issued a bus read
        BUS_WRITE,    // monitor -> scoreboard : CPU issued a bus write
        RESET_DONE,   // monitor -> scoreboard : reset released and settled
        IRQ_ASSERT,   // monitor -> scoreboard : cpu_irq went high
        FINAL_CHECK   // monitor -> scoreboard : end-of-test snapshot
    } kind_e;

    static int global_id = 0;

    int          id;          // unique item id (debug only)
    kind_e       kind;
    logic [31:0] pc;          // instruction PC associated with the item
    logic [31:0] addr;        // bus address (read / write)
    logic [31:0] data;        // write data / payload
    logic [1:0]  irq_id;      // observed irq id
    logic [7:0]  uart_byte;   // UART byte to transmit
    int          wait_cycles; // number of clock cycles to wait

    function new(kind_e k = WAIT_STIM);
        id          = global_id++;
        kind        = k;
        pc          = 32'd0;
        addr        = 32'd0;
        data        = 32'd0;
        irq_id      = 2'd0;
        uart_byte   = 8'd0;
        wait_cycles = 0;
    endfunction

    function string kind_name();
        case (kind)
            RESET_STIM : return "RESET_STIM";
            WAIT_STIM  : return "WAIT_STIM";
            UART_STIM  : return "UART_STIM";
            DONE_STIM  : return "DONE_STIM";
            BUS_READ   : return "BUS_READ";
            BUS_WRITE  : return "BUS_WRITE";
            RESET_DONE : return "RESET_DONE";
            IRQ_ASSERT : return "IRQ_ASSERT";
            FINAL_CHECK: return "FINAL_CHECK";
            default    : return "UNKNOWN";
        endcase
    endfunction

    function void print();
        $display("[%0t] txn#%0d kind=%-12s pc=%08h addr=%08h data=%08h irq_id=%0d uart=%02h wait=%0d",
                 $time, id, kind_name(), pc, addr, data, irq_id, uart_byte, wait_cycles);
    endfunction

endclass

`endif
