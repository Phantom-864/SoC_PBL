`timescale 1ns/1ps
// Unit test for lin_checksum: a set of hand-verified classic/enhanced
// vectors, plus a self-consistency sweep against an independently coded
// reference model for many pseudo-random inputs.
module tb_checksum;
    reg  [7:0]  pid;
    reg  [63:0] data;
    reg  [3:0]  len;
    reg         enhanced;
    wire [7:0]  checksum;

    integer errors;
    integer i, j;
    integer fd;
    reg [8:0] ref_sum;
    reg [7:0] ref_byte;
    reg [7:0] ref_checksum;

    lin_checksum dut (
        .pid(pid), .data(data), .len(len), .enhanced(enhanced), .checksum(checksum)
    );

    task check(input [127:0] name, input [7:0] exp);
        begin
            #1;
            if (checksum !== exp) begin
                $display("FAIL %-0s: pid=%02h data=%016h len=%0d enh=%0d got=%02h exp=%02h",
                          name, pid, data, len, enhanced, checksum, exp);
                errors = errors + 1;
            end else begin
                $display("PASS %-0s: checksum=%02h", name, checksum);
            end
            $fwrite(fd, "%-0s,%02h,%016h,%0d,%0d,%02h,%-0s\n",
                    name, pid, data, len, enhanced, checksum, (checksum===exp)?"PASS":"FAIL");
        end
    endtask

    initial begin
        errors = 0;
        fd = $fopen("checksum_test_vectors.csv", "w");
        $fwrite(fd, "case,pid,data,len,enhanced,checksum,result\n");

        // Hand-verified classic checksum vectors
        enhanced = 1'b0; pid = 8'h00;
        data = 64'h0000_0000_0000_0000; len = 4'd1; check("classic_zero", 8'hFF);

        data = 64'h0000_0000_0000_00FF; len = 4'd1; check("classic_0xff", 8'h00);

        data = 64'h0000_0000_0000_FFFF; len = 4'd2; check("classic_carry", 8'h00);

        // Hand-verified enhanced checksum vector (id=0 -> pid=0x80)
        enhanced = 1'b1; pid = 8'h80;
        data = 64'h0000_0000_0000_0001; len = 4'd1; check("enhanced_simple", 8'h7E);

        // Self-consistency sweep vs. an independently written reference loop
        for (i = 0; i < 200; i = i + 1) begin
            pid      = $random;
            data     = {$random, $random};
            len      = ($random % 8) + 1;
            enhanced = $random % 2;

            ref_sum = enhanced ? {1'b0, pid} : 9'd0;
            for (j = 0; j < 8; j = j + 1) begin
                if (j < len) begin
                    ref_byte = (data >> (j*8)) & 8'hFF;
                    ref_sum  = ref_sum + ref_byte;
                    if (ref_sum[8]) ref_sum = {1'b0, ref_sum[7:0]} + 9'd1;
                end
            end
            ref_checksum = ~ref_sum[7:0];
            #1;
            if (checksum !== ref_checksum) begin
                $display("FAIL random[%0d]: pid=%02h data=%016h len=%0d enh=%0d got=%02h exp=%02h",
                          i, pid, data, len, enhanced, checksum, ref_checksum);
                errors = errors + 1;
            end
            $fwrite(fd, "random_%0d,%02h,%016h,%0d,%0d,%02h,%-0s\n",
                    i, pid, data, len, enhanced, checksum, (checksum===ref_checksum)?"PASS":"FAIL");
        end

        $fclose(fd);

        if (errors == 0)
            $display("TB_CHECKSUM: ALL TESTS PASSED (200 random + 4 directed vectors)");
        else
            $display("TB_CHECKSUM: %0d FAILURES", errors);

        $finish;
    end
endmodule
