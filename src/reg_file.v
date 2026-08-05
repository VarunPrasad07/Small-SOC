module register_file(

    input wire clk,

    input wire reg_write,

    input wire [7:0] rs1,
    input wire [7:0] rs2,
    input wire [7:0] rd,

    input wire [31:0] write_data,

    output wire [31:0] read_data1,
    output wire [31:0] read_data2

);

reg [31:0] regfile [0:255];

assign read_data1 = regfile[rs1];

assign read_data2 = regfile[rs2];

always @(posedge clk)
begin

    if(reg_write)
        regfile[rd] <= write_data;

end

endmodule