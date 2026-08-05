module uart_tx(
    input        clk,
    input        rst,
    input        tx_start,
    input [31:0] tx_data,
    output reg   tx,
    output reg   tx_done
);

    parameter IDLE  = 2'b00;
    parameter START = 2'b01;
    parameter DATA  = 2'b10;
    parameter STOP  = 2'b11;

    reg [1:0] state;
    reg [31:0] shift_reg;
    reg [5:0] bit_count;   

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state     <= IDLE;
            tx        <= 1'b1;
            tx_done   <= 1'b0;
            bit_count <= 6'd0;
            shift_reg <= 32'd0;
        end
        else begin
            case(state)

                IDLE: begin
                    tx <= 1'b1;
                    tx_done <= 1'b0;

                    if(tx_start) begin
                        shift_reg <= tx_data;
                        bit_count <= 0;
                        state <= START;
                    end
                end

                START: begin
                    tx <= 1'b0;          
                    state <= DATA;
                end

                DATA: begin
                    tx <= shift_reg[0];               
                    shift_reg <= shift_reg >> 1;      

                    if(bit_count == 31)
                        state <= STOP;
                    else
                        bit_count <= bit_count + 1;
                end

                STOP: begin
                    tx <= 1'b1;          
                    tx_done <= 1'b1;
                    state <= IDLE;
                end

            endcase
        end
    end
endmodule 
 
