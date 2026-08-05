`timescale 1ns / 1ps

// I2C Master Controller
// Supports start/stop, byte write/read with ACK/NACK.
// scl is a 3-state tristate bus signal; sda is open-drain.

module i2c_master (
    input  wire        clk,
    input  wire        rst_n,

    // Host interface
    input  wire        start,        // pulse to start a transaction
    input  wire        rw,           // 0 = write, 1 = read
    input  wire [7:0]  addr,         // 7-bit slave address
    input  wire [7:0]  din,          // data to write
    output reg  [7:0]  dout,         // data read
    output reg         ack,          // 1 = ACK received from slave
    output reg         busy,         // 1 while transaction in progress

    // I2C bus (tristate)
    inout  wire        scl,
    inout  wire        sda
);

    // ---------------- Parameters ----------------
    parameter PRESCALER = 50;         // clk / (4 * PRESCALER) = scl freq
    parameter ADDR_WIDTH = 7;         // 7-bit or 10-bit addressing

    localparam SCL_DIV = 4 * PRESCALER;

    // ---------------- State machine ----------------
    localparam [3:0]
        IDLE    = 4'd0,
        START   = 4'd1,
        BITSEND = 4'd2,
        SENDACK = 4'd3,
        BITRECV = 4'd4,
        RECVACK = 4'd5,
        STOP    = 4'd6;

    reg [3:0]  state;
    reg [3:0]  next_state;

    // ---------------- Clock divider ----------------
    reg [$clog2(SCL_DIV)-1:0] cnt;
    reg        scl_en;             // toggles every PRESCALER clocks -> SCL pulse

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt <= 0;
            scl_en <= 1'b0;
        end else begin
            cnt <= (cnt == SCL_DIV - 1) ? 0 : cnt + 1;
            scl_en <= (cnt == SCL_DIV - 1) ? 1'b1 : 1'b0;
        end
    end

    // ---------------- Internal registers ----------------
    reg [7:0]  shift;              // shift register for tx/rx
    reg [3:0]  bit_cnt;            // 8 data bits + 1 ACK bit
    reg        scl_out;            // internal SCL drive
    reg        sda_out;            // internal SDA drive
    reg        sda_oe;             // SDA output enable (open drain)

    // Tristate outputs
    assign scl = scl_out ? 1'b1 : 1'bz;
    assign sda = sda_oe  ? sda_out : 1'bz;

    wire sda_in = sda;

    // ---------------- Byte counter ----------------
    reg [3:0] byte_cnt;
    parameter NUM_BYTES = 1;        // data bytes after address

    // ---------------- State machine ----------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= IDLE;
            shift    <= 8'd0;
            bit_cnt  <= 4'd0;
            dout     <= 8'd0;
            ack      <= 1'b0;
            busy     <= 1'b0;
            scl_out  <= 1'b1;
            sda_out  <= 1'b1;
            sda_oe   <= 1'b1;
            byte_cnt <= 4'd0;
        end else begin
            case (state)
                IDLE: begin
                    scl_out <= 1'b1;
                    sda_out <= 1'b1;
                    sda_oe  <= 1'b1;
                    if (start && !busy) begin
                        busy    <= 1'b1;
                        ack     <= 1'b0;
                        shift   <= {addr[ADDR_WIDTH-1:0], rw};
                        bit_cnt <= 4'd8;
                        byte_cnt<= 4'd0;
                        state   <= START;
                    end
                end

                // Generate START condition: SDA high->low while SCL high
                START: begin
                    scl_out <= 1'b1;
                    sda_out <= 1'b0;
                    state   <= BITSEND;
                end

                // Send 8 bits from shift register, MSB first
                BITSEND: begin
                    scl_out <= 1'b0;
                    if (scl_en) begin
                        if (bit_cnt == 4'd0) begin
                            sda_out <= 1'b1;         // release SDA
                            state   <= SENDACK;     // now check slave ACK
                        end else begin
                            sda_out <= shift[7];
                            shift   <= {shift[6:0], 1'b0};
                            bit_cnt <= bit_cnt - 1;
                        end
                    end
                end

                // Sample ACK bit (9th clock)
                SENDACK: begin
                    scl_out <= 1'b1;
                    if (scl_en) begin
                        ack     <= ~sda_in;         // ACK = SDA low
                        if (rw) begin
                            shift   <= 8'd0;
                            bit_cnt <= 4'd8;
                            state   <= BITRECV;
                        end else begin
                            shift   <= din;
                            bit_cnt <= 4'd8;
                            if (byte_cnt < NUM_BYTES - 1)
                                state <= BITSEND;
                            else
                                state <= STOP;
                        end
                    end
                end

                // Read 8 bits from slave, MSB first
                BITRECV: begin
                    scl_out <= 1'b0;
                    if (scl_en) begin
                        if (bit_cnt == 4'd0) begin
                            dout    <= shift;
                            sda_out <= 1'b1;         // master ACK to slave
                            state   <= RECVACK;
                        end else begin
                            shift   <= {shift[6:0], sda_in};
                            bit_cnt <= bit_cnt - 1;
                        end
                    end
                end

                // Master sends ACK/NACK after each read byte
                RECVACK: begin
                    scl_out <= 1'b1;
                    if (scl_en) begin
                        if (byte_cnt < NUM_BYTES - 1) begin
                            sda_out <= 1'b0;         // ACK, keep reading
                            byte_cnt<= byte_cnt + 1;
                            bit_cnt <= 4'd8;
                            state   <= BITRECV;
                        end else begin
                            sda_out <= 1'b1;         // NACK, last byte
                            state   <= STOP;
                        end
                    end
                end

                // Generate STOP condition: SDA low->high while SCL high
                STOP: begin
                    scl_out <= 1'b1;
                    sda_out <= 1'b0;
                    if (scl_en) begin
                        sda_out <= 1'b1;
                        state   <= IDLE;
                    end
                end
            endcase

            // Clear busy when returning to IDLE
            if (state == STOP && next_state == IDLE)
                busy <= 1'b0;
        end
    end

    always @(*) begin
        next_state = state;
        case (state)
            START:   next_state = BITSEND;
            BITSEND: next_state = SENDACK;
            SENDACK: next_state = (rw) ? BITRECV : (byte_cnt < NUM_BYTES - 1) ? BITSEND : STOP;
            BITRECV: next_state = RECVACK;
            RECVACK: next_state = (byte_cnt < NUM_BYTES - 1) ? BITRECV : STOP;
            STOP:    next_state = IDLE;
            default: next_state = IDLE;
        endcase
    end

endmodule
