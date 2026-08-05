module data_memory(

    input  wire        clk,

    input  wire        mem_read,
    input  wire        mem_write,

    input  wire [31:0] address,
    input  wire [31:0] write_data,

    output reg  [31:0] read_data

);

    reg [31:0] memory [0:255];

    initial begin

        // Variables

        memory[128] = 90;   // Address 0x200
        memory[129] = 20;   // Address 0x204
        memory[130] = 0;    // Address 0x208

    end

    // Read

    always @(*) begin

        if(mem_read)
            read_data = memory[address[31:2]];
        else
            read_data = 32'd0;

    end

    // Write

    always @(posedge clk) begin

        if(mem_write)
            memory[address[31:2]] <= write_data;

    end

endmodule