#!/usr/bin/env bash
# Reproduces every result in this project from scratch: RTL simulation,
# lint, synthesis/place-and-route, the paper PDF and the slide deck.
#
# Requires (all free/open-source):
#   iverilog, vvp        (Icarus Verilog 12.0)
#   verilator             (5.020)
#   yosys                 (0.33)
#   nextpnr-ice40         (0.6, package "fpga-icestorm")
#   pdflatex              (TeX Live, with the IEEEtran class:
#                          apt package texlive-publishers)
#   python3 + python-pptx (for the slide deck)
#
# On Debian/Ubuntu:
#   sudo apt-get install iverilog verilator yosys nextpnr-ice40 \
#       fpga-icestorm texlive-latex-base texlive-latex-recommended \
#       texlive-latex-extra texlive-fonts-recommended texlive-publishers
#   pip install python-pptx
set -euo pipefail
cd "$(dirname "$0")/.."

echo "=== 1. RTL simulation (Icarus Verilog) ==="
mkdir -p sim/build data/sim_logs data/test_vectors data/waveforms
iverilog -g2001 -o sim/build/tb_checksum.vvp rtl/lin_checksum.v tb/tb_checksum.v
iverilog -g2001 -o sim/build/tb_pid.vvp rtl/lin_pid.v tb/tb_pid.v
iverilog -g2001 -o sim/build/tb_lin_system.vvp rtl/*.v tb/tb_lin_system.v

{
  echo "=== LIN Checksum Unit Test ==="; echo "Tool: Icarus Verilog 12.0 (stable)"
  echo "Run date: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"; echo
  ( cd sim/build && vvp tb_checksum.vvp )
} > data/sim_logs/tb_checksum.log 2>&1
mv sim/build/checksum_test_vectors.csv data/test_vectors/ 2>/dev/null || true

{
  echo "=== LIN Protected-ID Parity Unit Test ==="; echo "Tool: Icarus Verilog 12.0 (stable)"
  echo "Run date: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"; echo
  ( cd sim/build && vvp tb_pid.vvp )
} > data/sim_logs/tb_pid.log 2>&1
mv sim/build/pid_parity_test_vectors.csv data/test_vectors/ 2>/dev/null || true

{
  echo "=== LIN System-Level Integration Test (master + 2 slave nodes) ==="
  echo "Tool: Icarus Verilog 12.0 (stable)"
  echo "Run date: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"; echo
  ( cd sim/build && vvp tb_lin_system.vvp )
} > data/sim_logs/tb_lin_system.log 2>&1
gzip -9 -f -k sim/build/tb_lin_system.vcd 2>/dev/null || true
mv -f sim/build/tb_lin_system.vcd.gz data/waveforms/ 2>/dev/null || true

grep -E "PASS|FAIL" data/sim_logs/tb_checksum.log data/sim_logs/tb_pid.log data/sim_logs/tb_lin_system.log | grep -i "ALL TESTS PASSED\|FAILURE" || true

echo
echo "=== 2. Independent lint (Verilator) ==="
{
  echo "--- verilator lint report ---"; echo "Tool: Verilator 5.020"; echo
  echo "[lin_master_node_top]"
  verilator --lint-only -Wall -Wno-DECLFILENAME rtl/*.v --top-module lin_master_node_top && echo "PASS: 0 warnings"
  echo "[lin_slave_node_top]"
  verilator --lint-only -Wall -Wno-DECLFILENAME rtl/*.v --top-module lin_slave_node_top && echo "PASS: 0 warnings"
} | tee data/sim_logs/verilator_lint.log

echo
echo "=== 3. Synthesis + place-and-route (Yosys / nextpnr-ice40) ==="
./synth/run_synth.sh

echo
echo "=== 4. Paper (pdflatex) ==="
mkdir -p deliverables
( cd docs/paper && pdflatex -interaction=nonstopmode paper.tex > /dev/null && \
  pdflatex -interaction=nonstopmode paper.tex > /dev/null && \
  cp paper.pdf P11_SoC_EL_Paper.pdf && \
  rm -f paper.aux paper.log paper.out )
cp docs/paper/P11_SoC_EL_Paper.pdf deliverables/

echo
echo "=== 5. Presentation (python-pptx) ==="
python3 docs/presentation/build_pptx.py

echo
echo "=== 6. Packaging code/data zips ==="
rm -f deliverables/P11_SoC_EL_Code.zip deliverables/P11_SoC_EL_Data.zip
zip -rq deliverables/P11_SoC_EL_Code.zip rtl/ tb/ synth/run_synth.sh scripts/run_all.sh README.md .gitignore
zip -rq deliverables/P11_SoC_EL_Data.zip data/

echo
echo "All done. Deliverables in ./deliverables/:"
ls -la deliverables/
