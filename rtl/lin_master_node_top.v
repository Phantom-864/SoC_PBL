// Synthesizable top-level wrapper for a LIN master node.
// `lin_io` is a single-wire, open-drain bus pin: the node pulls it low to
// drive a dominant bit and releases it (tri-state) to let an external
// pull-up (or LIN transceiver) return the bus to the recessive (high)
// state, matching a real LIN physical-layer connection.
module lin_master_node_top #(
    parameter CLK_FREQ_HZ       = 12_000_000,
    parameter BAUD_RATE         = 19_200,
    parameter RESP_TIMEOUT_BITS = 150
)(
    input  wire        clk,
    input  wire        rst_n,

    inout  wire        lin_io,

    input  wire         cmd_valid,
    input  wire [5:0]   cmd_id,
    input  wire         cmd_dir,
    input  wire [63:0]  cmd_data,
    input  wire [3:0]   cmd_len,
    input  wire         cmd_enhanced,
    output wire         cmd_ready,

    output wire          resp_valid,
    output wire [5:0]    resp_id,
    output wire [63:0]   resp_data,
    output wire [3:0]    resp_len,
    output wire          resp_checksum_err,
    output wire          resp_timeout_err
);
    wire tx_oe;
    wire rx_in = lin_io;

    assign lin_io = tx_oe ? 1'b0 : 1'bz;

    lin_master #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .BAUD_RATE(BAUD_RATE),
        .RESP_TIMEOUT_BITS(RESP_TIMEOUT_BITS)
    ) u_master (
        .clk(clk), .rst_n(rst_n),
        .tx_oe(tx_oe), .rx_in(rx_in),
        .cmd_valid(cmd_valid), .cmd_id(cmd_id), .cmd_dir(cmd_dir),
        .cmd_data(cmd_data), .cmd_len(cmd_len), .cmd_enhanced(cmd_enhanced),
        .cmd_ready(cmd_ready),
        .resp_valid(resp_valid), .resp_id(resp_id), .resp_data(resp_data),
        .resp_len(resp_len), .resp_checksum_err(resp_checksum_err),
        .resp_timeout_err(resp_timeout_err)
    );
endmodule
