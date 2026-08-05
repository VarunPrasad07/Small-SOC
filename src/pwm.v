module pwm(
    input clk,
    input rst_n,
    input [7:0] duty,
    output reg pwm_out
);
    reg [7:0] count;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= 0;
        end else begin
            count <= count + 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pwm_out <= 1'b0;
        end else begin
            pwm_out <= (count < duty) ? 1'b1 : 1'b0;
        end
    end
endmodule 
