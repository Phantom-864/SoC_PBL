// LIN slave node FSM.
// Continuously monitors the bus for a break field, then re-synchronises to
// the frame header (sync byte + protected ID). If the received ID matches
// PUBLISH_ID, the node answers with `publish_len` bytes taken from
// `publish_data` (e.g. a sensor reading). If it matches SUBSCRIBE_ID, the
// node instead receives `subscribe_len` bytes from the master and latches
// them to `subscribe_data` (e.g. an actuator command), checking the
// checksum. Any other ID, or a protected-ID parity failure, is ignored and
// the node goes back to listening for the next break.
module lin_slave #(
    parameter CLK_FREQ_HZ    = 12_000_000,
    parameter BAUD_RATE      = 19_200,
    parameter PUBLISH_ID     = 6'h10,
    parameter SUBSCRIBE_ID   = 6'h11,
    parameter PUBLISH_LEN    = 4'd2,
    parameter SUBSCRIBE_LEN  = 4'd1,
    parameter ENHANCED_CKS   = 1'b1
)(
    input  wire        clk,
    input  wire        rst_n,

    output wire         tx_oe,
    input  wire         rx_in,

    input  wire [63:0]  publish_data,

    output reg  [63:0]  subscribe_data,
    output reg          subscribe_valid,

    output reg          parity_err,
    output reg          checksum_err
);
    localparam CLKS_PER_BIT = CLK_FREQ_HZ / BAUD_RATE;

    localparam S_IDLE    = 4'd0, S_SYNC   = 4'd1, S_PID    = 4'd2,
               S_TXDATA  = 4'd3, S_TXCKS  = 4'd4,
               S_RXDATA  = 4'd5, S_RXCKS  = 4'd6;

    reg [3:0]  state;
    reg [5:0]  id_r;
    reg [3:0]  byte_cnt;
    reg [63:0] rx_data_r;

    wire break_pulse;
    lin_break_detect #(.CLKS_PER_BIT(CLKS_PER_BIT), .BREAK_DET_BITS(11)) u_brk (
        .clk(clk), .rst_n(rst_n), .rx_line(rx_in), .break_detected(break_pulse)
    );

    /* verilator lint_off PINCONNECTEMPTY */
    wire       rx_byte_valid;
    wire [7:0] rx_byte;
    lin_uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx_line(rx_in), .restart(break_pulse),
        .byte_valid(rx_byte_valid), .rx_data(rx_byte), .frame_err()
    );

    reg       tx_send_byte;
    reg [7:0] tx_byte;
    wire      tx_line, tx_done;
    lin_uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .send_break(1'b0), .send_byte(tx_send_byte), .tx_data(tx_byte),
        .tx_line(tx_line), .busy(), .done(tx_done)
    );
    /* verilator lint_on PINCONNECTEMPTY */
    assign tx_oe = ~tx_line;

    wire [5:0] pid_id_w;
    wire       pid_ok_w;
    lin_pid_check u_pidchk (.pid(rx_byte), .id(pid_id_w), .parity_ok(pid_ok_w));

    wire [7:0] pid_gen_w;
    lin_pid u_pidgen (.id(id_r), .pid(pid_gen_w));

    wire [7:0] cks_tx_w;
    lin_checksum u_cks_tx (
        .pid(pid_gen_w), .data(publish_data), .len(PUBLISH_LEN),
        .enhanced(ENHANCED_CKS), .checksum(cks_tx_w)
    );

    wire [7:0] cks_rx_w;
    lin_checksum u_cks_rx (
        .pid(pid_gen_w), .data(rx_data_r), .len(SUBSCRIBE_LEN),
        .enhanced(ENHANCED_CKS), .checksum(cks_rx_w)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state           <= S_IDLE;
            id_r            <= 6'd0;
            byte_cnt        <= 4'd0;
            rx_data_r       <= 64'd0;
            tx_send_byte    <= 1'b0;
            tx_byte         <= 8'h00;
            subscribe_data  <= 64'd0;
            subscribe_valid <= 1'b0;
            parity_err      <= 1'b0;
            checksum_err    <= 1'b0;
        end else begin
            tx_send_byte    <= 1'b0;
            subscribe_valid <= 1'b0;

            if (break_pulse) begin
                state        <= S_SYNC;
                parity_err   <= 1'b0;
                checksum_err <= 1'b0;
            end else begin
                case (state)
                    S_IDLE: begin
                        // just listening for the next break
                    end

                    S_SYNC: begin
                        if (rx_byte_valid) begin
                            // sync byte (nominally 0x55) - not re-checked here,
                            // bit timing is assumed shared with the master
                            state <= S_PID;
                        end
                    end

                    S_PID: begin
                        if (rx_byte_valid) begin
                            if (!pid_ok_w) begin
                                parity_err <= 1'b1;
                                state      <= S_IDLE;
                            end else begin
                                id_r <= pid_id_w;
                                if (pid_id_w == PUBLISH_ID) begin
                                    byte_cnt     <= 4'd0;
                                    tx_byte      <= publish_data[7:0];
                                    tx_send_byte <= 1'b1;
                                    state        <= S_TXDATA;
                                end else if (pid_id_w == SUBSCRIBE_ID) begin
                                    byte_cnt <= 4'd0;
                                    state    <= S_RXDATA;
                                end else begin
                                    state <= S_IDLE;
                                end
                            end
                        end
                    end

                    S_TXDATA: begin
                        if (tx_done) begin
                            if (byte_cnt == PUBLISH_LEN-1) begin
                                tx_byte      <= cks_tx_w;
                                tx_send_byte <= 1'b1;
                                state        <= S_TXCKS;
                            end else begin
                                byte_cnt     <= byte_cnt + 1'b1;
                                tx_byte      <= publish_data[(byte_cnt+1)*8 +: 8];
                                tx_send_byte <= 1'b1;
                            end
                        end
                    end

                    S_TXCKS: begin
                        if (tx_done) begin
                            state <= S_IDLE;
                        end
                    end

                    S_RXDATA: begin
                        if (rx_byte_valid) begin
                            rx_data_r[byte_cnt*8 +: 8] <= rx_byte;
                            if (byte_cnt == SUBSCRIBE_LEN-1) begin
                                state <= S_RXCKS;
                            end else begin
                                byte_cnt <= byte_cnt + 1'b1;
                            end
                        end
                    end

                    S_RXCKS: begin
                        if (rx_byte_valid) begin
                            if (rx_byte == cks_rx_w) begin
                                subscribe_data  <= rx_data_r;
                                subscribe_valid <= 1'b1;
                            end else begin
                                checksum_err <= 1'b1;
                            end
                            state <= S_IDLE;
                        end
                    end

                    default: state <= S_IDLE;
                endcase
            end
        end
    end
endmodule
