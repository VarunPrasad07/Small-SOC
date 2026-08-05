module program_counter (
    input  wire        clk,
    input  wire        rst_n,

    // Branch Control
    input  wire        branch_taken,
    input  wire [31:0] branch_target,

    // Pipeline hold: freeze the PC while a bus transaction is in flight
    input  wire        hold,

    output reg [31:0]  pc
);

always @(posedge clk or negedge rst_n) begin

    // Reset
    if (!rst_n)
        pc <= 32'h0000_0000;

    // Held: keep the current instruction for wait-state bus access
    else if (hold)
        pc <= pc;

    // Branch Taken
    else if (branch_taken)
        pc <= branch_target;

    // Normal Sequential Execution
    else
        pc <= pc + 32'd4;

end

endmodule
