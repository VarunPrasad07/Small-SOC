module instruction_decoder(

    input  wire [31:0] instruction,

    output reg [7:0] opcode,
    output reg [7:0] rd,
    output reg [7:0] rs1,
    output reg [7:0] rs2

);

always @(*) begin

    opcode = instruction[31:24];

    rd      = instruction[23:16];

    rs1     = instruction[15:8];

    rs2     = instruction[7:0];

end

endmodule