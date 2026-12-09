`timescale 1ns/1ps
// Unit test for lin_pid / lin_pid_check:
//  1. Exhaustive round-trip over all 64 identifiers (parity must hold,
//     recovered ID must match).
//  2. Exhaustive single-bit-error injection over all 64 IDs x 8 PID bits
//     (512 cases) to confirm the 2-bit parity scheme flags every single-bit
//     corruption of the protected identifier byte.
module tb_pid;
    reg  [5:0] id;
    wire [7:0] pid;
    reg  [7:0] pid_corrupt;
    wire [5:0] id_chk;
    wire       parity_ok;
    wire [5:0] id_chk_c;
    wire       parity_ok_c;

    integer errors, i, b;
    integer fd;

    lin_pid       u_gen  (.id(id), .pid(pid));
    lin_pid_check u_chk  (.pid(pid), .id(id_chk), .parity_ok(parity_ok));
    lin_pid_check u_chkc (.pid(pid_corrupt), .id(id_chk_c), .parity_ok(parity_ok_c));

    initial begin
        errors = 0;
        fd = $fopen("pid_parity_test_vectors.csv", "w");
        $fwrite(fd, "case,id,pid,parity_ok,id_chk,result\n");

        for (i = 0; i < 64; i = i + 1) begin
            id = i[5:0];
            #1;
            if (!parity_ok || id_chk !== id) begin
                $display("FAIL round-trip id=%0d pid=%02h parity_ok=%b id_chk=%0d", id, pid, parity_ok, id_chk);
                errors = errors + 1;
            end
            $fwrite(fd, "round_trip_%0d,%0d,%02h,%0d,%0d,%-0s\n",
                    i, id, pid, parity_ok, id_chk, (parity_ok && id_chk===id)?"PASS":"FAIL");
        end
        $display("Round-trip check over all 64 IDs complete (%0d errors so far)", errors);

        for (i = 0; i < 64; i = i + 1) begin
            id = i[5:0];
            #1;
            for (b = 0; b < 8; b = b + 1) begin
                pid_corrupt = pid ^ (8'h01 << b);
                #1;
                if (parity_ok_c) begin
                    $display("FAIL missed single-bit error: id=%0d bit=%0d pid=%02h corrupt=%02h",
                              id, b, pid, pid_corrupt);
                    errors = errors + 1;
                end
                $fwrite(fd, "bitflip_id%0d_bit%0d,%0d,%02h,%0d,%0d,%-0s\n",
                        i, b, id, pid_corrupt, parity_ok_c, id_chk_c, parity_ok_c?"FAIL(missed)":"PASS(detected)");
            end
        end
        $display("Single-bit-error injection sweep complete: 512 cases exercised");
        $fclose(fd);

        if (errors == 0)
            $display("TB_PID: ALL TESTS PASSED (64 round-trip + 512 single-bit-error cases)");
        else
            $display("TB_PID: %0d FAILURES", errors);

        $finish;
    end
endmodule
