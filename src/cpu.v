module cpu(

    input  wire        clk,
    input  wire        rst_n,

    // Bus handshake
    //   hold     : wait-state request from the SoC bus (freezes the core)
    //   mem_data : read data returned by the memory system / peripherals
    input  wire        hold,
    input  wire [31:0] mem_data,

    output wire [31:0] pc,
    output wire [31:0] mem_addr,
    output wire [31:0] store_data,
    output wire        mem_read,
    output wire        mem_write,
    output wire        mem_valid

);

//--------------------------------------------------
// Internal Wires
//--------------------------------------------------

wire [31:0] instruction;
wire [31:0] alu_result;

wire [7:0] opcode;
wire [7:0] rd;
wire [7:0] rs1;
wire [7:0] rs2;

wire [3:0] alu_op;

wire reg_write;
wire branch;

wire [31:0] read_data1;
wire [31:0] read_data2;

//--------------------------------------------------
// Bus request tracking
//   A memory request is presented only until it has been
//   accepted and completed. If the bus asserts 'hold' the
//   transaction is in flight; once 'hold' drops the writeback
//   (if any) completes on the following cycle and the request
//   is withdrawn so it is never re-issued.
//--------------------------------------------------

wire mem_req = mem_read | mem_write;

reg trans_done;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        trans_done <= 1'b0;
    else if (hold && mem_req && !trans_done)
        trans_done <= 1'b1;
    else if (trans_done && !hold)
        trans_done <= 1'b0;
end

assign mem_valid = mem_req && !trans_done;

//--------------------------------------------------
// Program Counter
//--------------------------------------------------

program_counter PC(

    .clk(clk),
    .rst_n(rst_n),

    .branch_taken(1'b0),
    .branch_target(32'd0),

    .hold(hold),

    .pc(pc)

);

//--------------------------------------------------
// Instruction ROM
//--------------------------------------------------

instruction_rom ROM(

    .pc(pc),

    .instruction(instruction)

);

//--------------------------------------------------
// Decoder
//--------------------------------------------------

instruction_decoder DEC(

    .instruction(instruction),

    .opcode(opcode),
    .rd(rd),
    .rs1(rs1),
    .rs2(rs2)

);

//--------------------------------------------------
// Control Unit
//--------------------------------------------------

control_unit CU(

    .opcode(opcode),

    .alu_op(alu_op),

    .reg_write(reg_write),

    .mem_read(mem_read),

    .mem_write(mem_write),

    .branch(branch)

);

//--------------------------------------------------
// Register File
//   Write-back data = loaded data (mem_data) for LOAD,
//   ALU result for everything else.  Writes are frozen
//   while the core is held waiting for a bus transfer.
//--------------------------------------------------

wire reg_write_eff = reg_write && !hold;
wire [31:0] rf_write_data = mem_read ? mem_data : alu_result;

register_file RF(

    .clk(clk),

    .reg_write(reg_write_eff),

    .rs1(rs1),

    .rs2(rs2),

    .rd(rd),

    .write_data(rf_write_data),

    .read_data1(read_data1),

    .read_data2(read_data2)

);

//--------------------------------------------------
// ALU
//--------------------------------------------------

alu ALU(

    .A(read_data1),

    .B(read_data2),

    .alu_op(alu_op),

    .result(alu_result)

);

//--------------------------------------------------
// Bus interface (data memory now lives in soc_top)
//--------------------------------------------------

assign mem_addr    = alu_result;
assign store_data  = read_data2;

endmodule
