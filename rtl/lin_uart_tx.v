// Byte/break-level LIN transmit engine.
// The LIN bus is modelled idle-high (recessive = 1), dominant = 0, exactly
// like a standard UART byte (1 start bit, 8 data bits LSB-first, 1 stop bit)
// plus a dedicated "break" mode that holds the line dominant for BREAK_BITS
// bit periods followed by one recessive break-delimiter bit.
module lin_uart_tx #(
    parameter CLKS_PER_BIT = 625,
    parameter BREAK_BITS   = 13
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire        send_break,
    input  wire        send_byte,
    input  wire [7:0]  tx_data,
    output reg         tx_line,
    output reg         busy,
    output reg         done
);
    localparam S_IDLE   = 3'd0,
               S_BREAK   = 3'd1,
               S_BRKDEL  = 3'd2,
               S_START   = 3'd3,
               S_DATA    = 3'd4,
               S_STOP    = 3'd5;

    reg [2:0] state;
    reg [3:0] bit_idx;
    reg [3:0] break_cnt;
    reg [7:0] shift_reg;
    reg       gen_en;
    wire      tick;

    baud_gen #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_bg (
        .clk(clk), .rst_n(rst_n), .enable(gen_en), .bit_tick(tick)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= S_IDLE;
            tx_line   <= 1'b1;
            busy      <= 1'b0;
            done      <= 1'b0;
            gen_en    <= 1'b0;
            bit_idx   <= 4'd0;
            break_cnt <= 4'd0;
            shift_reg <= 8'h00;
        end else begin
            done <= 1'b0;
            case (state)
                S_IDLE: begin
                    tx_line <= 1'b1;
                    busy    <= 1'b0;
                    gen_en  <= 1'b0;
                    if (send_break) begin
                        state     <= S_BREAK;
                        tx_line   <= 1'b0;
                        busy      <= 1'b1;
                        gen_en    <= 1'b1;
                        break_cnt <= 4'd0;
                    end else if (send_byte) begin
                        state     <= S_START;
                        tx_line   <= 1'b0;
                        busy      <= 1'b1;
                        gen_en    <= 1'b1;
                        shift_reg <= tx_data;
                        bit_idx   <= 4'd0;
                    end
                end

                S_BREAK: begin
                    tx_line <= 1'b0;
                    if (tick) begin
                        if (break_cnt == BREAK_BITS-1) begin
                            state     <= S_BRKDEL;
                            break_cnt <= 4'd0;
                        end else begin
                            break_cnt <= break_cnt + 1'b1;
                        end
                    end
                end

                S_BRKDEL: begin
                    tx_line <= 1'b1;
                    if (tick) begin
                        state  <= S_IDLE;
                        busy   <= 1'b0;
                        gen_en <= 1'b0;
                        done   <= 1'b1;
                    end
                end

                S_START: begin
                    tx_line <= 1'b0;
                    if (tick) begin
                        state   <= S_DATA;
                        bit_idx <= 4'd0;
                    end
                end

                S_DATA: begin
                    tx_line <= shift_reg[0];
                    if (tick) begin
                        shift_reg <= {1'b0, shift_reg[7:1]};
                        if (bit_idx == 4'd7) begin
                            state <= S_STOP;
                        end else begin
                            bit_idx <= bit_idx + 1'b1;
                        end
                    end
                end

                S_STOP: begin
                    tx_line <= 1'b1;
                    if (tick) begin
                        state  <= S_IDLE;
                        busy   <= 1'b0;
                        gen_en <= 1'b0;
                        done   <= 1'b1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
