# System-level integration test cases (tb/tb_lin_system.v)

| # | Scenario | Stimulus | Expected result | Observed result |
|---|----------|----------|------------------|------------------|
| T1 | Publish frame | Master issues `cmd_id=0x10, cmd_dir=1 (request), len=2` to the battery-temperature-sensor slave | `resp_data[15:0]` == slave's `publish_data[15:0]` (0x9A3C), no checksum/timeout error | PASS |
| T2 | Subscribe frame | Master issues `cmd_id=0x11, cmd_dir=0 (send), len=1, data=0xA5` to the door-actuator slave | Slave's `subscribe_data[7:0]` == 0xA5, `subscribe_valid` pulses, no checksum error | PASS |
| T3 | No responder | Master issues `cmd_id=0x05, cmd_dir=1` (an ID no node answers) | `resp_timeout_err` == 1 after `RESP_TIMEOUT_BITS` bit periods | PASS |
| T4 | Corrupted protected-ID parity (BFM) | A bus-functional-model task bit-bangs BREAK + SYNC(0x55) + PID for ID 0x10 with bit P1 flipped, bypassing the master RTL entirely | Slave's `parity_err` asserts; frame is dropped (no TX response) | PASS |
| T5 | Corrupted checksum (BFM) | BFM sends BREAK + SYNC + a valid PID for ID 0x11 + one valid data byte (0x3C) + a deliberately wrong checksum byte (0x00 instead of the correct 0xF1) | Slave's `checksum_err` asserts; `subscribe_valid` does **not** assert (data rejected) | PASS |

All five cases passed in the Icarus Verilog 12.0 run recorded in
`data/sim_logs/tb_lin_system.log`; the corresponding waveform is in
`data/waveforms/tb_lin_system.vcd.gz`.
