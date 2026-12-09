// Protected-identifier generation (master) and checking (slave), per the
// LIN 2.x parity equations:
//   P0 = ID0 ^ ID1 ^ ID2 ^ ID4
//   P1 = ~(ID1 ^ ID3 ^ ID4 ^ ID5)
//   PID = {P1, P0, ID5, ID4, ID3, ID2, ID1, ID0}
module lin_pid (
    input  wire [5:0] id,
    output wire [7:0] pid
);
    wire p0 = id[0] ^ id[1] ^ id[2] ^ id[4];
    wire p1 = ~(id[1] ^ id[3] ^ id[4] ^ id[5]);
    assign pid = {p1, p0, id};
endmodule

module lin_pid_check (
    input  wire [7:0] pid,
    output wire [5:0] id,
    output wire       parity_ok
);
    wire [5:0] id_w = pid[5:0];
    wire p0c = id_w[0] ^ id_w[1] ^ id_w[2] ^ id_w[4];
    wire p1c = ~(id_w[1] ^ id_w[3] ^ id_w[4] ^ id_w[5]);

    assign id        = id_w;
    assign parity_ok = (pid[6] == p0c) && (pid[7] == p1c);
endmodule
