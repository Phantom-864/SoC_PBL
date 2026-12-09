// LIN checksum: one's complement of an 8-bit sum with end-around carry.
// `enhanced` selects LIN 2.x enhanced checksum (sums the protected ID plus
// all data bytes) vs. the LIN 1.x classic checksum (data bytes only, always
// used for the two diagnostic frame IDs 0x3C/0x3D).
module lin_checksum (
    input  wire [7:0]  pid,
    input  wire [63:0] data,
    input  wire [3:0]  len,
    input  wire        enhanced,
    output reg  [7:0]  checksum
);
    integer    i;
    reg [8:0]  sum;
    reg [7:0]  byte_i;

    always @(*) begin
        sum    = enhanced ? {1'b0, pid} : 9'd0;
        byte_i = 8'h00;
        for (i = 0; i < 8; i = i + 1) begin
            if (i < len) begin
                byte_i = data[(i*8) +: 8];
                sum    = sum + byte_i;
                if (sum[8]) begin
                    sum = {1'b0, sum[7:0]} + 9'd1;
                end
            end
        end
        checksum = ~sum[7:0];
    end
endmodule
