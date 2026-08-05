module control_unit(

    input  wire [7:0] opcode,

    output reg [3:0] alu_op,

    output reg reg_write,

    output reg mem_read,

    output reg mem_write,

    output reg branch

);

always @(*) begin

    // Default Values

    alu_op    = 4'b0000;

    reg_write = 1'b0;

    mem_read  = 1'b0;

    mem_write = 1'b0;

    branch    = 1'b0;

    case(opcode)

        // LOAD

        8'h01:
        begin
            mem_read  = 1'b1;
            reg_write = 1'b1;
        end

        // STORE

        8'h02:
        begin
            mem_write = 1'b1;
        end

        // ADD

        8'h03:
        begin
            alu_op    = 4'b0001;
            reg_write = 1'b1;
        end

        // SUB

        8'h04:
        begin
            alu_op    = 4'b0010;
            reg_write = 1'b1;
        end

        // MUL

        8'h05:
        begin
            alu_op    = 4'b0011;
            reg_write = 1'b1;
        end

        // DIV

        8'h06:
        begin
            alu_op    = 4'b0100;
            reg_write = 1'b1;
        end

        // BRANCH

        8'h07:
        begin
            branch = 1'b1;
        end

    endcase

end

endmodule