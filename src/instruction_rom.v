module instruction_rom(

    input  wire [31:0] pc,
    output reg  [31:0] instruction

);

    reg [31:0] rom [0:255];

    initial begin

        // Opcode | Destination | Source1 | Source2/Immediate

        rom[0] = 32'h01010200;   // LOAD  R1, [0x200]
        rom[1] = 32'h01020204;   // LOAD  R2, [0x204]
        rom[2] = 32'h03030102;   // ADD   R3, R1, R2
        rom[3] = 32'h05030304;   // MUL   R3, R3, R4
        rom[4] = 32'h06050302;   // DIV   R5, R3, R2
        rom[5] = 32'h02050308;   // STORE R5, [0x208]
        rom[6] = 32'h07000010;   // BRANCH 0x0010
        rom[7] = 32'h00000000;   // NOP

    end

    always @(*) begin
        instruction = rom[pc[31:2]];
    end

endmodule