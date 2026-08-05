module interrupt_controller(
    input clk,
    input rst,
    input [3:0] irq,
    input ack,

    output reg cpu_irq,
    output reg [1:0] irq_id
);

always @(posedge clk or posedge rst)
begin
    if(rst)
    begin
        cpu_irq <= 0;
        irq_id  <= 0;
    end
    else
    begin

        if(cpu_irq && ack)
        begin
            cpu_irq <= 0;
        end

        else if(!cpu_irq)
        begin

            if(irq[3])
            begin
                cpu_irq <= 1;
                irq_id <= 2'd3;
            end

            else if(irq[2])
            begin
                cpu_irq <= 1;
                irq_id <= 2'd2;
            end

            else if(irq[1])
            begin
                cpu_irq <= 1;
                irq_id <= 2'd1;
            end

            else if(irq[0])
            begin
                cpu_irq <= 1;
                irq_id <= 2'd0;
            end

        end
    end
end

endmodule
