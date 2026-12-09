# Synthesis & Place-and-Route Summary

Toolchain: Yosys 0.33, nextpnr-ice40 0.6, icestorm (all open-source). No
Xilinx Vivado/Vitis, Cadence Xcelium/Genus/Innovus license, or physical FPGA
board (e.g. PYNQ-Z2) was available in this environment; all numbers below
are from a real, reproducible run of the open-source flow
(`synth/run_synth.sh`), targeting a Lattice iCE40HX8K (CT256 package) at a
12 MHz reference clock (matching the RTL's default `CLK_FREQ_HZ`/`BAUD_RATE`
parameters, 625 clocks/bit).

## Device-independent (generic) synthesis — `yosys synth`

| Node | Cells (post-techmap, generic gates) | Flip-flops |
|------|---------------------------------------|------------|
| `lin_master_node_top` | 2234 | 260 |
| `lin_slave_node_top`  | 2831 | 244 |

## iCE40 FPGA synthesis + place-and-route — `synth_ice40` + `nextpnr-ice40`

| Node | ICESTORM_LC (logic cells) | SB_IO | SB_GB (global buffers) | Post-route Fmax | Target | Result |
|------|---------------------------|-------|-------------------------|------------------|--------|--------|
| `lin_master_node_top` | 822 / 7680 (10%) | 158 / 256 (61%) | 5 / 8 | **22.89 MHz** | 12.00 MHz | PASS |
| `lin_slave_node_top`  | 511 / 7680 (6%)  | 134 / 256 (52%) | 4 / 8 | **91.63 MHz** | 12.00 MHz | PASS |

Both nodes meet timing at the design's nominal 12 MHz reference clock with
comfortable margin (1.9x for the master, 7.6x for the slave). The high SB_IO
usage reflects the wide, un-packed 64-bit command/response register
interface exposed at each node's top level for standalone synthesis and is
not representative of a bus-attached integration, where that interface
would be multiplexed onto a narrower bus.

Raw logs:
- `lin_master_node_top_generic_synth.log`, `lin_slave_node_top_generic_synth.log`
- `lin_master_node_top_ice40_synth.log`, `lin_slave_node_top_ice40_synth.log`
- `lin_master_node_top_nextpnr.log`, `lin_slave_node_top_nextpnr.log`
