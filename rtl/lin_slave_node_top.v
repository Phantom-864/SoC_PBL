// Synthesizable top-level wrapper for a LIN slave node (open-drain bus pin,
// same convention as lin_master_node_top).
module lin_slave_node_top #(
    parameter CLK_FREQ_HZ   = 12_000_000,
    parameter BAUD_RATE     = 19_200,
    parameter PUBLISH_ID    = 6'h10,
    parameter SUBSCRIBE_ID  = 6'h11,
    parameter PUBLISH_LEN   = 4'd2,
    parameter SUBSCRIBE_LEN = 4'd1,
    parameter ENHANCED_CKS  = 1'b1
)(
    input  wire        clk,
    input  wire        rst_n,

    inout  wire        lin_io,

    input  wire [63:0]  publish_data,

    output wire [63:0]  subscribe_data,
    output wire          subscribe_valid,

    output wire          parity_err,
    output wire          checksum_err
);
    wire tx_oe;
    wire rx_in = lin_io;

    assign lin_io = tx_oe ? 1'b0 : 1'bz;

    lin_slave #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .BAUD_RATE(BAUD_RATE),
        .PUBLISH_ID(PUBLISH_ID),
        .SUBSCRIBE_ID(SUBSCRIBE_ID),
        .PUBLISH_LEN(PUBLISH_LEN),
        .SUBSCRIBE_LEN(SUBSCRIBE_LEN),
        .ENHANCED_CKS(ENHANCED_CKS)
    ) u_slave (
        .clk(clk), .rst_n(rst_n),
        .tx_oe(tx_oe), .rx_in(rx_in),
        .publish_data(publish_data),
        .subscribe_data(subscribe_data), .subscribe_valid(subscribe_valid),
        .parity_err(parity_err), .checksum_err(checksum_err)
    );
endmodule
