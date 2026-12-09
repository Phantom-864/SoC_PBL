// LIN master controller FSM.
// Drives one complete LIN frame per command: break, sync (0x55), protected
// ID, then either transmits `cmd_len` data bytes + checksum (cmd_dir==0,
// a master-to-slave / "publish" frame) or releases the bus and waits for a
// slave to answer with `cmd_len` data bytes + checksum (cmd_dir==1, a
// slave-to-master / "subscribe" frame), flagging checksum errors and a
// response timeout if no slave answers in time.
module lin_master #(
    parameter CLK_FREQ_HZ      = 12_000_000,
    parameter BAUD_RATE        = 19_200,
    parameter RESP_TIMEOUT_BITS = 150
)(
    input  wire        clk,
    input  wire        rst_n,

    output wire         tx_oe,     // 1 = actively pull bus dominant (0)
    input  wire         rx_in,     // sampled bus level

    input  wire         cmd_valid,
    input  wire [5:0]   cmd_id,
    input  wire         cmd_dir,      // 0 = master transmits, 1 = master requests
    input  wire [63:0]  cmd_data,
    input  wire [3:0]   cmd_len,      // 1..8
    input  wire         cmd_enhanced, // 1 = enhanced checksum, 0 = classic
    output wire         cmd_ready,

    output reg          resp_valid,
    output reg  [5:0]   resp_id,
    output reg  [63:0]  resp_data,
    output reg  [3:0]   resp_len,
    output reg          resp_checksum_err,
    output reg          resp_timeout_err
);
    localparam CLKS_PER_BIT     = CLK_FREQ_HZ / BAUD_RATE;
    localparam WAIT_CW          = $clog2(RESP_TIMEOUT_BITS * CLKS_PER_BIT + 1);
    /* verilator lint_off WIDTHTRUNC */
    localparam [WAIT_CW-1:0] RESP_TIMEOUT_CYCLES = RESP_TIMEOUT_BITS * CLKS_PER_BIT;
    /* verilator lint_on WIDTHTRUNC */

    localparam S_IDLE   = 4'd0,  S_BREAK  = 4'd1, S_SYNC   = 4'd2, S_PID    = 4'd3,
               S_TXDATA = 4'd4,  S_TXCKS  = 4'd5,
               S_RXWAIT = 4'd6,  S_RXDATA = 4'd7, S_RXCKS  = 4'd8,
               S_DONE   = 4'd9;

    reg [3:0]  state;
    reg [5:0]  id_r;
    reg        dir_r;
    reg [63:0] data_r;
    reg [3:0]  len_r;
    reg        enh_r;
    reg [3:0]  byte_cnt;   // number of data bytes already sent/received
    reg [$clog2(RESP_TIMEOUT_CYCLES+1)-1:0] wait_cnt;

    wire [7:0] pid_w;
    lin_pid u_pid (.id(id_r), .pid(pid_w));

    wire [7:0] cks_w;
    lin_checksum u_cks (
        .pid(pid_w), .data(data_r), .len(len_r), .enhanced(enh_r), .checksum(cks_w)
    );

    reg       tx_send_break, tx_send_byte;
    reg [7:0] tx_byte;
    wire      tx_line, tx_done;
    /* verilator lint_off PINCONNECTEMPTY */
    lin_uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .send_break(tx_send_break), .send_byte(tx_send_byte), .tx_data(tx_byte),
        .tx_line(tx_line), .busy(), .done(tx_done)
    );
    assign tx_oe = ~tx_line;

    reg        rx_restart;
    wire       rx_byte_valid;
    wire [7:0] rx_byte;
    lin_uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx_line(rx_in), .restart(rx_restart),
        .byte_valid(rx_byte_valid), .rx_data(rx_byte), .frame_err()
    );
    /* verilator lint_on PINCONNECTEMPTY */

    assign cmd_ready = (state == S_IDLE);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state             <= S_IDLE;
            resp_valid        <= 1'b0;
            resp_id           <= 6'd0;
            resp_data         <= 64'd0;
            resp_len          <= 4'd0;
            resp_checksum_err <= 1'b0;
            resp_timeout_err  <= 1'b0;
            tx_send_break     <= 1'b0;
            tx_send_byte      <= 1'b0;
            tx_byte           <= 8'h00;
            id_r              <= 6'd0;
            dir_r             <= 1'b0;
            data_r            <= 64'd0;
            len_r             <= 4'd0;
            enh_r             <= 1'b0;
            byte_cnt          <= 4'd0;
            wait_cnt          <= 0;
            rx_restart        <= 1'b0;
        end else begin
            tx_send_break <= 1'b0;
            tx_send_byte  <= 1'b0;
            resp_valid    <= 1'b0;
            rx_restart    <= 1'b0;

            case (state)
                S_IDLE: begin
                    if (cmd_valid) begin
                        id_r              <= cmd_id;
                        dir_r             <= cmd_dir;
                        data_r            <= cmd_data;
                        len_r             <= cmd_len;
                        enh_r             <= cmd_enhanced;
                        resp_checksum_err <= 1'b0;
                        resp_timeout_err  <= 1'b0;
                        tx_send_break     <= 1'b1;
                        state             <= S_BREAK;
                    end
                end

                S_BREAK: begin
                    if (tx_done) begin
                        tx_byte      <= 8'h55;
                        tx_send_byte <= 1'b1;
                        state        <= S_SYNC;
                    end
                end

                S_SYNC: begin
                    if (tx_done) begin
                        tx_byte      <= pid_w;
                        tx_send_byte <= 1'b1;
                        state        <= S_PID;
                    end
                end

                S_PID: begin
                    if (tx_done) begin
                        if (dir_r == 1'b0) begin
                            byte_cnt     <= 4'd0;
                            tx_byte      <= data_r[7:0];
                            tx_send_byte <= 1'b1;
                            state        <= S_TXDATA;
                        end else begin
                            byte_cnt   <= 4'd0;
                            wait_cnt   <= 0;
                            rx_restart <= 1'b1;
                            state      <= S_RXWAIT;
                        end
                    end
                end

                S_TXDATA: begin
                    if (tx_done) begin
                        if (byte_cnt == len_r-1) begin
                            tx_byte      <= cks_w;
                            tx_send_byte <= 1'b1;
                            state        <= S_TXCKS;
                        end else begin
                            byte_cnt     <= byte_cnt + 1'b1;
                            tx_byte      <= data_r[(byte_cnt+1)*8 +: 8];
                            tx_send_byte <= 1'b1;
                        end
                    end
                end

                S_TXCKS: begin
                    if (tx_done) begin
                        state <= S_DONE;
                    end
                end

                S_RXWAIT: begin
                    if (rx_byte_valid) begin
                        data_r[7:0] <= rx_byte;
                        byte_cnt    <= 4'd1;
                        if (len_r == 4'd1) begin
                            state <= S_RXCKS;
                        end else begin
                            state <= S_RXDATA;
                        end
                    end else if (wait_cnt == RESP_TIMEOUT_CYCLES-1) begin
                        resp_timeout_err <= 1'b1;
                        state            <= S_DONE;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                S_RXDATA: begin
                    if (rx_byte_valid) begin
                        data_r[byte_cnt*8 +: 8] <= rx_byte;
                        if (byte_cnt == len_r-1) begin
                            state <= S_RXCKS;
                        end else begin
                            byte_cnt <= byte_cnt + 1'b1;
                        end
                    end
                end

                S_RXCKS: begin
                    if (rx_byte_valid) begin
                        resp_checksum_err <= (rx_byte != cks_w);
                        state             <= S_DONE;
                    end
                end

                S_DONE: begin
                    resp_valid <= 1'b1;
                    resp_id    <= id_r;
                    resp_data  <= data_r;
                    resp_len   <= len_r;
                    state      <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
