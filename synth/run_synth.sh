#!/usr/bin/env bash
# Open-source synthesis flow for the LIN controller nodes.
#   1. Generic technology-independent synthesis (Yosys `synth`) -> gate/cell
#      area report, independent of any one FPGA family.
#   2. iCE40 FPGA synthesis (Yosys `synth_ice40`) + place-and-route
#      (nextpnr-ice40, Lattice iCE40HX8K / CT256 package) -> real LUT/FF
#      utilization and achieved Fmax on an actual open-source FPGA backend.
#
# No Vivado/Vitis or Cadence license and no physical FPGA board were
# available in this environment; this script uses only Yosys, nextpnr-ice40
# and icestorm, all free/open-source and installed locally. Run it from the
# repository root: ./synth/run_synth.sh
set -euo pipefail
cd "$(dirname "$0")/.."

RTL="rtl/baud_gen.v rtl/lin_uart_tx.v rtl/lin_uart_rx.v rtl/lin_break_detect.v \
     rtl/lin_checksum.v rtl/lin_pid.v rtl/lin_master.v rtl/lin_slave.v \
     rtl/lin_master_node_top.v rtl/lin_slave_node_top.v"

OUT_DATA="data/synthesis_reports"
mkdir -p "$OUT_DATA" synth/build

for TOP in lin_master_node_top lin_slave_node_top; do
    echo "=============================================================="
    echo " Generic synthesis: $TOP"
    echo "=============================================================="
    yosys -p "
        read_verilog -sv $RTL
        hierarchy -check -top $TOP
        synth -top $TOP
        stat
    " 2>&1 | tee "$OUT_DATA/${TOP}_generic_synth.log"

    echo "=============================================================="
    echo " iCE40 (HX8K/CT256) synthesis + PnR: $TOP"
    echo "=============================================================="
    yosys -p "
        read_verilog -sv $RTL
        hierarchy -check -top $TOP
        synth_ice40 -top $TOP -json synth/build/${TOP}.json
        stat
    " 2>&1 | tee "$OUT_DATA/${TOP}_ice40_synth.log"

    nextpnr-ice40 --hx8k --package ct256 \
        --json "synth/build/${TOP}.json" \
        --freq 12 \
        --asc "synth/build/${TOP}.asc" \
        --report "synth/build/${TOP}_pnr_report.json" \
        2>&1 | tee "$OUT_DATA/${TOP}_nextpnr.log"
done

echo "All synthesis logs written to $OUT_DATA/"
