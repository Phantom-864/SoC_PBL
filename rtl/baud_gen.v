// Bit-period tick generator shared by the LIN byte-level transmitter.
// Produces one `bit_tick` pulse every CLKS_PER_BIT clock cycles while `enable`
// is asserted. The counter is held at 0 whenever `enable` is low so that a
// freshly-started byte/break always begins a full bit period away from its
// first tick.
module baud_gen #(
    parameter CLKS_PER_BIT = 625
)(
    input  wire clk,
    input  wire rst_n,
    input  wire enable,
    output reg  bit_tick
);
    localparam CW = (CLKS_PER_BIT <= 1) ? 1 : $clog2(CLKS_PER_BIT);
    reg [CW-1:0] cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt      <= {CW{1'b0}};
            bit_tick <= 1'b0;
        end else if (!enable) begin
            cnt      <= {CW{1'b0}};
            bit_tick <= 1'b0;
        end else if (cnt == CLKS_PER_BIT-1) begin
            cnt      <= {CW{1'b0}};
            bit_tick <= 1'b1;
        end else begin
            cnt      <= cnt + 1'b1;
            bit_tick <= 1'b0;
        end
    end
endmodule
