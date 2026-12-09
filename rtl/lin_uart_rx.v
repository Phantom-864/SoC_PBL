// Byte-level LIN receive engine: edge-synchronised, single sample point per
// bit (sampled at the nominal bit centre), standard start/8-data/stop
// framing. A 2-flip-flop synchroniser deglitches the incoming bus sample.
module lin_uart_rx #(
    parameter CLKS_PER_BIT = 625
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire        rx_line,
    input  wire        restart,    // pulse: abandon any in-flight byte and
                                    // wait for a fresh start-bit edge (used
                                    // to re-arm the receiver right after a
                                    // break field, whose long dominant run
                                    // would otherwise be mis-framed as data)
    output reg         byte_valid,
    output reg  [7:0]  rx_data,
    output reg         frame_err
);
    localparam HALF = CLKS_PER_BIT/2;
    localparam S_IDLE  = 2'd0,
               S_START  = 2'd1,
               S_DATA   = 2'd2,
               S_STOP   = 2'd3;

    localparam CW = (CLKS_PER_BIT <= 1) ? 1 : $clog2(CLKS_PER_BIT);

    reg [1:0]    state;
    reg [CW-1:0] cnt;
    reg [3:0]    bit_idx;
    reg [7:0]    shift;
    reg          rx_d1, rx_d2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_d1 <= 1'b1;
            rx_d2 <= 1'b1;
        end else begin
            rx_d1 <= rx_line;
            rx_d2 <= rx_d1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            cnt        <= {CW{1'b0}};
            bit_idx    <= 4'd0;
            shift      <= 8'h00;
            byte_valid <= 1'b0;
            rx_data    <= 8'h00;
            frame_err  <= 1'b0;
        end else if (restart) begin
            state      <= S_IDLE;
            cnt        <= {CW{1'b0}};
            byte_valid <= 1'b0;
        end else begin
            byte_valid <= 1'b0;
            case (state)
                S_IDLE: begin
                    cnt <= {CW{1'b0}};
                    if (rx_d2 == 1'b0) begin
                        state <= S_START;
                        cnt   <= {CW{1'b0}};
                    end
                end

                S_START: begin
                    if (cnt == CLKS_PER_BIT-1) begin
                        cnt     <= {CW{1'b0}};
                        bit_idx <= 4'd0;
                        state   <= S_DATA;
                    end else begin
                        cnt <= cnt + 1'b1;
                    end
                end

                S_DATA: begin
                    if (cnt == HALF) begin
                        shift <= {rx_d2, shift[7:1]};
                    end
                    if (cnt == CLKS_PER_BIT-1) begin
                        cnt <= {CW{1'b0}};
                        if (bit_idx == 4'd7) begin
                            state <= S_STOP;
                        end else begin
                            bit_idx <= bit_idx + 1'b1;
                        end
                    end else begin
                        cnt <= cnt + 1'b1;
                    end
                end

                S_STOP: begin
                    if (cnt == HALF) begin
                        frame_err <= ~rx_d2;
                    end
                    if (cnt == CLKS_PER_BIT-1) begin
                        cnt        <= {CW{1'b0}};
                        rx_data    <= shift;
                        byte_valid <= 1'b1;
                        state      <= S_IDLE;
                    end else begin
                        cnt <= cnt + 1'b1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
