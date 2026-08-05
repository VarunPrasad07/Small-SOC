module timer #(
    parameter WIDTH = 32
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire              enable,
    input  wire              load,
    input  wire [WIDTH-1:0]  load_value,
    output reg               timeout,
    output reg  [WIDTH-1:0]  count
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count   <= {WIDTH{1'b0}};
            timeout <= 1'b0;
        end else if (load) begin
            count   <= load_value;
            timeout <= 1'b0;
        end else if (enable && (count > 0)) begin
            count   <= count - 1'b1;
            timeout <= (count == 1);
        end else begin
            timeout <= 1'b0;
        end
    end

endmodule
