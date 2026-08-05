`ifndef SOC_TB_PKG_SV
`define SOC_TB_PKG_SV

//=====================================================================
// soc_tb_pkg
//   Shared parameters used by the verification environment.
//=====================================================================

package soc_tb_pkg;

    // Must match soc_top default UART_CLKS_PER_BIT (used by the driver
    // to time the UART frame and by top_tb for the DUT parameter).
    parameter int UART_CLKS_PER_BIT = 100;

    // Clock period in ns (matches the top_tb clock generator).
    parameter int CLK_PERIOD_NS = 10;

endpackage

`endif
