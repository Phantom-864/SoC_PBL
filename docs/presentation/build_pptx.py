#!/usr/bin/env python3
"""Builds P11_SoC_EL_Presentation.pptx summarizing the LIN bus controller
EL project. Run: python3 docs/presentation/build_pptx.py
"""
import os
import datetime
from pptx import Presentation
from pptx.util import Inches, Pt, Emu
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE

NAVY = RGBColor(0x0B, 0x25, 0x45)
ACCENT = RGBColor(0x13, 0x6F, 0x63)
LIGHT = RGBColor(0xF4, 0xF7, 0xF8)
DARK_TEXT = RGBColor(0x1A, 0x1A, 0x1A)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)

prs = Presentation()
prs.slide_width = Inches(13.333)
prs.slide_height = Inches(7.5)
BLANK = prs.slide_layouts[6]


def add_slide():
    return prs.slides.add_slide(BLANK)


def bg(slide, color=WHITE):
    bg_shape = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, 0, 0, prs.slide_width, prs.slide_height)
    bg_shape.fill.solid()
    bg_shape.fill.fore_color.rgb = color
    bg_shape.line.fill.background()
    bg_shape.shadow.inherit = False
    slide.shapes._spTree.remove(bg_shape._element)
    slide.shapes._spTree.insert(2, bg_shape._element)
    return bg_shape


def add_bar(slide, color=NAVY, height=Inches(1.15)):
    bar = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, 0, 0, prs.slide_width, height)
    bar.fill.solid()
    bar.fill.fore_color.rgb = color
    bar.line.fill.background()
    bar.shadow.inherit = False
    return bar


def add_title(slide, text, size=32, color=WHITE, top=Inches(0.18), left=Inches(0.5), width=None, height=Inches(0.8)):
    width = width or (prs.slide_width - Inches(1.0))
    tb = slide.shapes.add_textbox(left, top, width, height)
    tf = tb.text_frame
    tf.word_wrap = True
    p = tf.paragraphs[0]
    p.text = text
    p.font.size = Pt(size)
    p.font.bold = True
    p.font.color.rgb = color
    p.font.name = "Calibri"
    return tb


def add_subtitle(slide, text, top, size=16, color=DARK_TEXT, left=Inches(0.5), width=None):
    width = width or (prs.slide_width - Inches(1.0))
    tb = slide.shapes.add_textbox(left, top, width, Inches(0.5))
    tf = tb.text_frame
    tf.word_wrap = True
    p = tf.paragraphs[0]
    p.text = text
    p.font.size = Pt(size)
    p.font.italic = True
    p.font.color.rgb = ACCENT
    return tb


def add_bullets(slide, items, left=Inches(0.6), top=Inches(1.5), width=None, height=None,
                 size=18, color=DARK_TEXT, bold_first=False, line_spacing=1.15):
    width = width or (prs.slide_width - Inches(1.2))
    height = height or (prs.slide_height - top - Inches(0.4))
    tb = slide.shapes.add_textbox(left, top, width, height)
    tf = tb.text_frame
    tf.word_wrap = True
    for i, item in enumerate(items):
        if isinstance(item, tuple):
            text, lvl = item
        else:
            text, lvl = item, 0
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.text = ("•  " if lvl == 0 else "–  ") + text
        p.level = lvl
        p.font.size = Pt(size - lvl * 2)
        p.font.color.rgb = color
        p.space_after = Pt(8)
        p.line_spacing = line_spacing
    return tb


def add_table(slide, rows, col_widths, top, left=Inches(0.6), row_height=Inches(0.45), font_size=14):
    n_rows = len(rows)
    n_cols = len(rows[0])
    total_w = sum(col_widths)
    gtable = slide.shapes.add_table(n_rows, n_cols, left, top, total_w, row_height * n_rows).table
    for c, w in enumerate(col_widths):
        gtable.columns[c].width = w
    for r, row in enumerate(rows):
        for c, val in enumerate(row):
            cell = gtable.cell(r, c)
            cell.text = str(val)
            p = cell.text_frame.paragraphs[0]
            p.font.size = Pt(font_size)
            if r == 0:
                p.font.bold = True
                p.font.color.rgb = WHITE
                cell.fill.solid()
                cell.fill.fore_color.rgb = NAVY
            else:
                cell.fill.solid()
                cell.fill.fore_color.rgb = LIGHT if r % 2 == 0 else WHITE
    return gtable


def footer(slide, text):
    tb = slide.shapes.add_textbox(Inches(0.5), prs.slide_height - Inches(0.45), Inches(10), Inches(0.35))
    p = tb.text_frame.paragraphs[0]
    p.text = text
    p.font.size = Pt(11)
    p.font.color.rgb = RGBColor(0x80, 0x80, 0x80)


# ---------------------------------------------------------------- Slide 1
s = add_slide()
bg(s, NAVY)
tb = s.shapes.add_textbox(Inches(0.8), Inches(1.9), Inches(11.7), Inches(2.0))
tf = tb.text_frame
tf.word_wrap = True
p = tf.paragraphs[0]
p.text = "RTL Design and Verification of a LIN Bus Controller\nfor Electric-Vehicle Applications"
p.font.size = Pt(40)
p.font.bold = True
p.font.color.rgb = WHITE
p.alignment = PP_ALIGN.CENTER

tb2 = s.shapes.add_textbox(Inches(0.8), Inches(4.2), Inches(11.7), Inches(1.6))
tf2 = tb2.text_frame
tf2.word_wrap = True
for i, line in enumerate([
    "Heeral Khare  (1RV23EC055)",
    "Hemanth M.R  (1RV23EC056)",
    "Pranav B Hegde  (1RV23EC099)",
]):
    p = tf2.paragraphs[0] if i == 0 else tf2.add_paragraph()
    p.text = line
    p.font.size = Pt(20)
    p.font.color.rgb = RGBColor(0xDD, 0xE6, 0xE8)
    p.alignment = PP_ALIGN.CENTER

tb3 = s.shapes.add_textbox(Inches(0.8), Inches(6.2), Inches(11.7), Inches(0.6))
p = tb3.text_frame.paragraphs[0]
p.text = "Dept. of Electronics and Communication Engineering, RV College of Engineering"
p.font.size = Pt(16)
p.font.color.rgb = RGBColor(0xAA, 0xBB, 0xC0)
p.alignment = PP_ALIGN.CENTER

# ---------------------------------------------------------------- Slide 2: Motivation
s = add_slide()
bg(s)
add_bar(s)
add_title(s, "Motivation: Why LIN in an EV?")
add_bullets(s, [
    "Electric vehicles distribute many low-bandwidth sensing/actuation tasks across the body-control domain:",
    ("seat/window/mirror control, HVAC actuators, battery-pack sensor taps", 1),
    "Running all of this on CAN is unnecessarily expensive in silicon, wiring and power",
    "LIN (Local Interconnect Network): single master, multiple slaves, single wire, 1–20 kbps",
    "A real EV body-LIN segment typically carries two traffic shapes:",
    ("periodic sensor publishes (e.g. battery-pack temperature)", 1),
    ("occasional actuator commands (e.g. window-lift, central locking)", 1),
    "Goal: a synthesizable, verified LIN 2.1 master + slave controller for exactly this role",
], top=Inches(1.5), size=20)
footer(s, "P11 — LIN Bus Controller for EV Applications")

# ---------------------------------------------------------------- Slide 3: LIN protocol
s = add_slide()
bg(s)
add_bar(s)
add_title(s, "LIN Frame Structure")
add_bullets(s, [
    "Break field: ≥13 dominant bit times + 1 recessive delimiter — wakes/re-syncs every node",
    "Sync field: fixed byte 0x55 — known bit pattern for bit-rate alignment",
    "Protected Identifier (PID): 6-bit ID + 2 parity bits",
    ("P0 = ID0 ⊕ ID1 ⊕ ID2 ⊕ ID4     P1 = NOT(ID1 ⊕ ID3 ⊕ ID4 ⊕ ID5)", 1),
    ("Provable property: detects every single-bit error across the full 8-bit PID", 1),
    "Data field: 1–8 bytes, standard UART framing (1 start + 8 data + 1 stop), LSB first",
    "Checksum: one's-complement sum with end-around carry",
    ("Classic (LIN 1.x): data bytes only  |  Enhanced (LIN 2.x): PID + data bytes", 1),
], top=Inches(1.5), size=19)
footer(s, "P11 — LIN Bus Controller for EV Applications")

# ---------------------------------------------------------------- Slide 4: Architecture
s = add_slide()
bg(s)
add_bar(s)
add_title(s, "RTL Architecture")
add_bullets(s, [
    "Bit/byte-level primitives:",
    ("baud_gen — bit-period tick generator (625 clk/bit @ 12 MHz / 19.2 kbps)", 1),
    ("lin_uart_tx — break + standard byte transmit engine", 1),
    ("lin_uart_rx — edge-synchronized byte receiver with a restart re-arm input", 1),
    ("lin_break_detect, lin_checksum, lin_pid / lin_pid_check", 1),
    "Frame-level FSMs:",
    ("lin_master — break→sync→PID→ TX data/checksum OR RX wait + timeout", 1),
    ("lin_slave — break monitor → PID match → publish (TX) or subscribe (RX)", 1),
    "Synthesizable top-levels: lin_master_node_top / lin_slave_node_top",
    ("single open-drain lin_io pin, exactly like a real LIN bus + external pull-up", 1),
], top=Inches(1.5), size=18)
footer(s, "P11 — LIN Bus Controller for EV Applications")

# ---------------------------------------------------------------- Slide 5: EV use case
s = add_slide()
bg(s)
add_bar(s)
add_title(s, "EV Application Mapping (Testbench Topology)")
add_bullets(s, [
    "One LIN master node — stand-in for a Body Control Module (BCM)",
    "Slave 0: Battery-Temperature Sensor",
    ("ID 0x10, publish frame, 2 data bytes — master polls sensor reading", 1),
    "Slave 1: Door / Window Actuator",
    ("ID 0x11, subscribe frame, 1 data byte — master sends actuator command", 1),
    "All three nodes share one open-drain bus with a weak pull-up",
    ("exactly mirrors a real LIN bus with an external pull-up / transceiver", 1),
], top=Inches(1.5), size=20)
footer(s, "P11 — LIN Bus Controller for EV Applications")

# ---------------------------------------------------------------- Slide 6: Verification
s = add_slide()
bg(s)
add_bar(s)
add_title(s, "Functional Verification")
add_bullets(s, [
    "Three self-checking testbenches, Icarus Verilog 12.0 — ALL PASS",
    "tb_checksum.v: 4 directed + 200 random vectors vs. independent reference — 204/204 pass",
    "tb_pid.v: exhaustive 64-ID round-trip + 512 single-bit-error injections — 512/512 detected",
    "tb_lin_system.v: 5-scenario system-level integration test",
], top=Inches(1.45), size=19)
rows = [
    ["ID", "Scenario", "Result"],
    ["T1", "Master reads battery-temp sensor (publish)", "PASS"],
    ["T2", "Master sends actuator command (subscribe)", "PASS"],
    ["T3", "Request to an ID with no responder", "PASS — timeout flagged"],
    ["T4", "BFM: corrupted PID parity", "PASS — parity_err, frame dropped"],
    ["T5", "BFM: corrupted checksum", "PASS — checksum_err, data rejected"],
]
add_table(s, rows, [Inches(0.9), Inches(6.3), Inches(4.4)], top=Inches(3.9), row_height=Inches(0.42), font_size=14)
footer(s, "P11 — LIN Bus Controller for EV Applications")

# ---------------------------------------------------------------- Slide 7: Bug caught
s = add_slide()
bg(s)
add_bar(s, color=ACCENT)
add_title(s, "A Verification-Caught Design Bug")
add_bullets(s, [
    "Symptom: slave's response data came back corrupted in system-level simulation,",
    ("even though the master's own transmission was correct", 1),
    "Root cause (found via waveform inspection of tb_lin_system.vcd):",
    ("the break field's long dominant run was itself mis-framed by the free-running", 1),
    ("UART receiver as a spurious start bit + 8 data bits, desynchronizing byte", 1),
    ("framing before the sync field even began", 1),
    "Fix: added a restart input that re-arms the receiver to IDLE exactly on the",
    ("break-detect pulse (slave) / on entry to response-wait (master)", 1),
    "Lesson: a bug pure code review is unlikely to catch — only surfaces once real",
    ("frame-level stimulus is simulated end-to-end", 1),
], top=Inches(1.5), size=18)
footer(s, "P11 — LIN Bus Controller for EV Applications")

# ---------------------------------------------------------------- Slide 8: Synthesis
s = add_slide()
bg(s)
add_bar(s)
add_title(s, "Synthesis Results (Open-Source Flow)")
add_subtitle(s, "Yosys 0.33 + nextpnr-ice40 0.6, target: Lattice iCE40HX8K (CT256), 12 MHz clock", top=Inches(1.3))
rows2 = [
    ["Node", "LCs (util.)", "SB_IO", "Post-route Fmax"],
    ["Master node", "822/7680 (10%)", "158/256", "22.89 MHz"],
    ["Slave node", "511/7680 (6%)", "134/256", "91.63 MHz"],
]
add_table(s, rows2, [Inches(2.6), Inches(2.6), Inches(2.3), Inches(3.0)], top=Inches(2.05), row_height=Inches(0.55), font_size=16)
add_bullets(s, [
    "Both nodes meet timing at the 12.00 MHz target (1.9x / 7.6x margin)",
    "Generic (device-independent) synthesis: 2234 cells / 260 FFs (master), 2831 cells / 244 FFs (slave)",
    "No Vivado/Vitis, no Cadence license, no physical FPGA board were available —",
    ("all numbers above are real, reproducible open-source-flow results", 1),
], top=Inches(3.7), size=18)
footer(s, "P11 — LIN Bus Controller for EV Applications")

# ---------------------------------------------------------------- Slide 9: Tools used
s = add_slide()
bg(s)
add_bar(s)
add_title(s, "Tools Used")
rows3 = [
    ["Tool", "Version", "Purpose"],
    ["Icarus Verilog", "12.0 (stable)", "RTL simulation"],
    ["Verilator", "5.020", "Independent lint / static check"],
    ["Yosys", "0.33", "Generic + iCE40 logic synthesis"],
    ["nextpnr-ice40", "0.6", "Place-and-route, Fmax"],
    ["IceStorm", "2023-02-18", "iCE40 bitstream back-end"],
    ["GTKWave", "3.3.116", "Waveform viewing"],
    ["Python", "3.13.18", "Test-vector scripting, python-pptx"],
]
add_table(s, rows3, [Inches(3.4), Inches(2.6), Inches(5.6)], top=Inches(1.4), row_height=Inches(0.48), font_size=15)
add_bullets(s, [
    "Hardware: none physically available — no PYNQ-Z2/Zynq-7000 board, LIN transceiver IC, or bench instrument",
    "Synthesis target: Lattice iCE40HX8K (CT256) device model, as simulated by the open-source flow",
], top=Inches(5.6), size=16)
footer(s, "P11 — LIN Bus Controller for EV Applications")

# ---------------------------------------------------------------- Slide 10: Conclusion
s = add_slide()
bg(s, NAVY)
add_title(s, "Conclusion & Future Work", color=WHITE, top=Inches(0.6), size=32)
tb = s.shapes.add_textbox(Inches(0.8), Inches(1.6), Inches(11.7), Inches(5.0))
tf = tb.text_frame
tf.word_wrap = True
items = [
    "Synthesizable LIN 2.1 master/slave controller for an EV body/sensor-network application",
    "Verified exhaustively (parity, checksum) + 5-scenario system test incl. 2 fault-injection cases — all pass",
    "Clean independent Verilator lint; meets timing on an open-source iCE40 FPGA flow",
    "Future work:",
    "    – Port to Vivado / Zynq-7000 (PYNQ-Z2) once license/board access is available",
    "    – Validate against a real LIN transceiver IC on a physical bus",
    "    – Slave-side auto-baud-rate detection for independently clocked nodes",
]
for i, line in enumerate(items):
    p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
    p.text = ("•  " + line) if not line.startswith(" ") else line
    p.font.size = Pt(20) if not line.startswith(" ") else Pt(17)
    p.font.color.rgb = WHITE if not line.startswith(" ") else RGBColor(0xC8, 0xD8, 0xDC)
    p.space_after = Pt(12)

tb4 = s.shapes.add_textbox(Inches(0.8), Inches(6.7), Inches(11.7), Inches(0.6))
p = tb4.text_frame.paragraphs[0]
p.text = "Thank you"
p.font.size = Pt(22)
p.font.bold = True
p.font.color.rgb = RGBColor(0xAA, 0xBB, 0xC0)
p.alignment = PP_ALIGN.CENTER

core_props = prs.core_properties
core_props.title = "RTL Design and Verification of a LIN Bus Controller for Electric-Vehicle Applications"
core_props.author = "Heeral Khare, Hemanth M.R, Pranav B Hegde"
core_props.last_modified_by = "Pranav B Hegde"
core_props.subject = "LIN Bus Controller RTL Design and Verification"
core_props.comments = ""
_now = datetime.datetime.now(datetime.timezone.utc)
core_props.created = _now
core_props.modified = _now

repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
out_dir = os.path.join(repo_root, "deliverables")
os.makedirs(out_dir, exist_ok=True)
out_path = os.path.join(out_dir, "P11_SoC_EL_Presentation.pptx")
prs.save(out_path)
print("Saved:", out_path)
