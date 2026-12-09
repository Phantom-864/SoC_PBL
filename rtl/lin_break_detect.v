// Continuously monitors the bus for a LIN break field: a slave node uses
// this to wake up and re-synchronise to a new frame regardless of its own
// internal state. A break is declared once the bus has been held dominant
// for at least BREAK_DET_BITS nominal bit periods and then releases
// (rising edge = break delimiter).
module lin_break_detect #(
    parameter CLKS_PER_BIT   = 625,
    parameter BREAK_DET_BITS = 11
)(
    input  wire clk,
    input  wire rst_n,
    input  wire rx_line,
    output reg  break_detected
);
    localparam CW  = (CLKS_PER_BIT   <= 1) ? 1 : $clog2(CLKS_PER_BIT);
    localparam BCW = (BREAK_DET_BITS <= 1) ? 1 : $clog2(BREAK_DET_BITS+1);

    reg rx_d1, rx_d2;
    reg [CW-1:0]  low_clk_cnt;
    reg [BCW-1:0] low_bit_cnt;
    reg           armed;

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
            low_clk_cnt    <= {CW{1'b0}};
            low_bit_cnt    <= {BCW{1'b0}};
            armed          <= 1'b0;
            break_detected <= 1'b0;
        end else begin
            break_detected <= 1'b0;
            if (rx_d2 == 1'b0) begin
                if (low_clk_cnt == CLKS_PER_BIT-1) begin
                    low_clk_cnt <= {CW{1'b0}};
                    if (low_bit_cnt == BREAK_DET_BITS-1) begin
                        armed <= 1'b1;
                    end else begin
                        low_bit_cnt <= low_bit_cnt + 1'b1;
                    end
                end else begin
                    low_clk_cnt <= low_clk_cnt + 1'b1;
                end
            end else begin
                if (armed) begin
                    break_detected <= 1'b1;
                end
                low_clk_cnt <= {CW{1'b0}};
                low_bit_cnt <= {BCW{1'b0}};
                armed       <= 1'b0;
            end
        end
    end
endmodule
