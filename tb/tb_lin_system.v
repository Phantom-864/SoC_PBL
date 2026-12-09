`timescale 1ns/1ps
// System-level integration test: one LIN master node plus two LIN slave
// nodes (a "battery temperature sensor" publish node and a "door actuator"
// subscribe node) sharing a single open-drain bus, modelled with a weak
// pull-up exactly like a real LIN bus with an external pull-up/transceiver.
//
// Positive tests drive the bus only through the master's command
// interface (true end-to-end master+slave RTL operation). Negative/error
// tests use a bus-functional-model (BFM) task set that bit-bangs raw,
// deliberately malformed LIN frames (bad protected-ID parity, bad
// checksum) directly onto the bus, independent of the master RTL, to
// exercise the slave's error-detection paths without touching internal
// signals.
module tb_lin_system;

    localparam CLK_FREQ_HZ = 12_000_000;
    localparam BAUD_RATE   = 19_200;
    localparam CLKS_PER_BIT = CLK_FREQ_HZ / BAUD_RATE;
    localparam real CLK_PERIOD = 1_000_000_000.0 / CLK_FREQ_HZ; // ns
    localparam real BIT_PERIOD = CLKS_PER_BIT * CLK_PERIOD;     // ns

    localparam PUB_ID  = 6'h10; // battery-temperature sensor (slave -> master)
    localparam SUB_ID  = 6'h11; // door/window actuator command (master -> slave)

    reg clk;
    reg rst_n;

    wire lin_bus;
    pullup (lin_bus);

    // --- master node -------------------------------------------------
    reg         cmd_valid;
    reg  [5:0]  cmd_id;
    reg         cmd_dir;
    reg  [63:0] cmd_data;
    reg  [3:0]  cmd_len;
    reg         cmd_enhanced;
    wire        cmd_ready;
    wire        resp_valid;
    wire [5:0]  resp_id;
    wire [63:0] resp_data;
    wire [3:0]  resp_len;
    wire        resp_checksum_err;
    wire        resp_timeout_err;

    lin_master_node_top #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ), .BAUD_RATE(BAUD_RATE), .RESP_TIMEOUT_BITS(150)
    ) u_master_top (
        .clk(clk), .rst_n(rst_n), .lin_io(lin_bus),
        .cmd_valid(cmd_valid), .cmd_id(cmd_id), .cmd_dir(cmd_dir),
        .cmd_data(cmd_data), .cmd_len(cmd_len), .cmd_enhanced(cmd_enhanced),
        .cmd_ready(cmd_ready),
        .resp_valid(resp_valid), .resp_id(resp_id), .resp_data(resp_data),
        .resp_len(resp_len), .resp_checksum_err(resp_checksum_err),
        .resp_timeout_err(resp_timeout_err)
    );

    // --- slave 0: battery temperature sensor (publish, 2 bytes) ------
    reg  [63:0] slave0_publish_data;
    wire [63:0] slave0_subscribe_data;
    wire        slave0_subscribe_valid;
    wire        slave0_parity_err;
    wire        slave0_checksum_err;

    lin_slave_node_top #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ), .BAUD_RATE(BAUD_RATE),
        .PUBLISH_ID(PUB_ID), .SUBSCRIBE_ID(6'h3F /* unused by this node */),
        .PUBLISH_LEN(4'd2), .SUBSCRIBE_LEN(4'd1), .ENHANCED_CKS(1'b1)
    ) u_slave0_top (
        .clk(clk), .rst_n(rst_n), .lin_io(lin_bus),
        .publish_data(slave0_publish_data),
        .subscribe_data(slave0_subscribe_data), .subscribe_valid(slave0_subscribe_valid),
        .parity_err(slave0_parity_err), .checksum_err(slave0_checksum_err)
    );

    // --- slave 1: door/window actuator (subscribe, 1 byte) -----------
    reg  [63:0] slave1_publish_data;
    wire [63:0] slave1_subscribe_data;
    wire        slave1_subscribe_valid;
    wire        slave1_parity_err;
    wire        slave1_checksum_err;

    lin_slave_node_top #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ), .BAUD_RATE(BAUD_RATE),
        .PUBLISH_ID(6'h3E /* unused by this node */), .SUBSCRIBE_ID(SUB_ID),
        .PUBLISH_LEN(4'd1), .SUBSCRIBE_LEN(4'd1), .ENHANCED_CKS(1'b1)
    ) u_slave1_top (
        .clk(clk), .rst_n(rst_n), .lin_io(lin_bus),
        .publish_data(slave1_publish_data),
        .subscribe_data(slave1_subscribe_data), .subscribe_valid(slave1_subscribe_valid),
        .parity_err(slave1_parity_err), .checksum_err(slave1_checksum_err)
    );

    // --- bus-functional model: raw frame bit-banger -------------------
    reg bfm_dominant;
    reg bfm_active;
    assign lin_bus = (bfm_active && bfm_dominant) ? 1'b0 : 1'bz;

    task bfm_send_break;
        begin
            bfm_active = 1'b1;
            bfm_dominant = 1'b1;
            repeat (13) #(BIT_PERIOD);
            bfm_dominant = 1'b0;
            #(BIT_PERIOD); // break delimiter
        end
    endtask

    task bfm_send_byte(input [7:0] b);
        integer k;
        begin
            bfm_dominant = 1'b1; #(BIT_PERIOD); // start bit
            for (k = 0; k < 8; k = k + 1) begin
                bfm_dominant = ~b[k];
                #(BIT_PERIOD);
            end
            bfm_dominant = 1'b0; #(BIT_PERIOD); // stop bit (recessive)
        end
    endtask

    task bfm_release;
        begin
            bfm_dominant = 1'b0;
            bfm_active   = 1'b0;
        end
    endtask

    // Independent re-implementation of the protected-ID parity equations,
    // used only to build raw frames for the BFM negative tests - kept
    // separate from rtl/lin_pid.v so this testbench does not rely on any
    // DUT-internal signal to construct its stimulus.
    function [7:0] calc_pid(input [5:0] id);
        reg p0, p1;
        begin
            p0 = id[0] ^ id[1] ^ id[2] ^ id[4];
            p1 = ~(id[1] ^ id[3] ^ id[4] ^ id[5]);
            calc_pid = {p1, p0, id};
        end
    endfunction

    // --- clock / reset --------------------------------------------------
    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    integer errors;
    reg [7:0] good_pid, bad_pid;

    initial begin
        errors = 0;
        rst_n = 1'b0;
        cmd_valid = 1'b0; cmd_id = 6'd0; cmd_dir = 1'b0; cmd_data = 64'd0;
        cmd_len = 4'd1; cmd_enhanced = 1'b1;
        bfm_dominant = 1'b0; bfm_active = 1'b0;
        slave0_publish_data = 64'h0000_0000_0000_9A3C; // mock battery-temp reading
        slave1_publish_data = 64'd0;

        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);

        // -------------------------------------------------------------
        // Test 1: master requests sensor data from slave0 (publish frame)
        // -------------------------------------------------------------
        @(posedge clk);
        cmd_id = PUB_ID; cmd_dir = 1'b1; cmd_len = 4'd2; cmd_enhanced = 1'b1;
        cmd_valid = 1'b1;
        @(posedge clk);
        cmd_valid = 1'b0;

        wait (resp_valid);
        if (resp_data[15:0] !== slave0_publish_data[15:0] ||
            resp_checksum_err !== 1'b0 || resp_timeout_err !== 1'b0) begin
            $display("FAIL T1 publish-frame: data=%04h (exp %04h) cks_err=%b to_err=%b",
                      resp_data[15:0], slave0_publish_data[15:0], resp_checksum_err, resp_timeout_err);
            errors = errors + 1;
        end else begin
            $display("PASS T1 publish-frame: master read battery-temp sensor data=0x%04h", resp_data[15:0]);
        end
        @(posedge clk);

        // -------------------------------------------------------------
        // Test 2: master sends an actuator command to slave1 (subscribe)
        // -------------------------------------------------------------
        repeat (5) @(posedge clk);
        cmd_id = SUB_ID; cmd_dir = 1'b0; cmd_len = 4'd1; cmd_enhanced = 1'b1;
        cmd_data = 64'h0000_0000_0000_00A5;
        cmd_valid = 1'b1;
        @(posedge clk);
        cmd_valid = 1'b0;

        wait (resp_valid);
        repeat (3) @(posedge clk); // let the slave's own RXCKS->IDLE update settle
        if (slave1_subscribe_data[7:0] !== 8'hA5 || slave1_checksum_err !== 1'b0) begin
            $display("FAIL T2 subscribe-frame: data=%02h checksum_err=%b", slave1_subscribe_data[7:0], slave1_checksum_err);
            errors = errors + 1;
        end else begin
            $display("PASS T2 subscribe-frame: actuator latched command=0x%02h", slave1_subscribe_data[7:0]);
        end

        // -------------------------------------------------------------
        // Test 3: master requests data for an ID with no responder -> timeout
        // -------------------------------------------------------------
        repeat (5) @(posedge clk);
        cmd_id = 6'h05; cmd_dir = 1'b1; cmd_len = 4'd2; cmd_enhanced = 1'b1;
        cmd_valid = 1'b1;
        @(posedge clk);
        cmd_valid = 1'b0;

        wait (resp_valid);
        if (resp_timeout_err !== 1'b1) begin
            $display("FAIL T3 no-responder: expected resp_timeout_err=1, got %b", resp_timeout_err);
            errors = errors + 1;
        end else begin
            $display("PASS T3 no-responder: response timeout correctly flagged");
        end

        // -------------------------------------------------------------
        // Test 4 (BFM negative): corrupted protected-ID parity -> ignored
        // -------------------------------------------------------------
        repeat (5) @(posedge clk);
        bfm_send_break;
        bfm_send_byte(8'h55);              // sync field
        good_pid = calc_pid(PUB_ID);
        bad_pid  = {~good_pid[7], good_pid[6:0]}; // flip P1 -> bad parity
        bfm_send_byte(bad_pid);
        bfm_release;
        repeat (30) @(posedge clk);
        if (slave0_parity_err !== 1'b1) begin
            $display("FAIL T4 bad-parity: expected slave0_parity_err=1, got %b", slave0_parity_err);
            errors = errors + 1;
        end else begin
            $display("PASS T4 bad-parity: slave correctly rejected a corrupted protected ID");
        end

        // -------------------------------------------------------------
        // Test 5 (BFM negative): correct PID, data, but corrupted checksum
        // -------------------------------------------------------------
        repeat (5) @(posedge clk);
        bfm_send_break;
        bfm_send_byte(8'h55);
        bfm_send_byte(calc_pid(SUB_ID));               // valid PID for SUB_ID
        bfm_send_byte(8'h3C);                          // data byte
        bfm_send_byte(8'h00);                          // deliberately wrong checksum
        bfm_release;
        repeat (30) @(posedge clk);
        if (slave1_checksum_err !== 1'b1 || slave1_subscribe_valid === 1'b1) begin
            $display("FAIL T5 bad-checksum: checksum_err=%b", slave1_checksum_err);
            errors = errors + 1;
        end else begin
            $display("PASS T5 bad-checksum: slave correctly rejected a corrupted checksum");
        end

        repeat (10) @(posedge clk);

        if (errors == 0)
            $display("TB_LIN_SYSTEM: ALL TESTS PASSED");
        else
            $display("TB_LIN_SYSTEM: %0d FAILURES", errors);

        $finish;
    end

    initial begin
        $dumpfile("tb_lin_system.vcd");
        $dumpvars(0, tb_lin_system);
    end

    initial begin
        #200_000_000; // 200 ms logical-time safety timeout
        $display("TB_LIN_SYSTEM: TIMEOUT - simulation did not finish in time");
        $finish;
    end

endmodule
