# G06 -- T06 Register file
Members: Sameer Singh (250102087), Nishant Jha (250102066), Mridul Pandey (250102060), Shivansh Anu (250102089), Navneet Naman (250102063)
Module owner for integration questions: Sameer Singh

## 1. Files
- `include/rv16_defs.vh` - shared header
- `rtl/regfile.v` - 16x16 register file (`IMPL="FF"` and `IMPL="LUTRAM"`)
- `tb/tb_regfile.v` - self-checking testbench (T06-1 to T06-7)
- `Makefile` - runs `make test`
- `doc/G06_README.md` - this file
- `doc/G06_wave.png` - Vivado 50 MHz Behavioral simulation waveform
- `doc/G06_wave_postsynth_func.png` - Vivado 50 MHz Post-Synthesis Functional simulation waveform
- `doc/G06_wave_postsynth_timing.png` - Vivado 50 MHz Post-Synthesis Timing simulation waveform
- `doc/regfile_gds.png` - SKY130 GDS layout render
- `synth/` - Vivado out-of-context utilization and timing reports (FF and LUTRAM)
- `layout/` - OpenLane 2 SKY130 ASIC config, SDC, and sign-off results (`layout/results/`)

## 2. Ports
| Port | Dir | Width | Description |
|---|---|---|---|
| clk, rst | in | 1 | clock, active-high synchronous reset |
| ra1 | in | 4 | read address 1 (id_rs1) |
| rd1 | out | 16 | read data 1 (combinational) |
| ra2 | in | 4 | read address 2 (id_rs2) |
| rd2 | out | 16 | read data 2 (combinational) |
| we | in | 1 | write enable (wb_rf_wen) |
| wa | in | 4 | write address (wb_rd) |
| wd | in | 16 | write data (wb_wdata) |
| dbg_addr | in | 4 | debug read address |
| dbg_data | out | 16 | debug read data (no bypass) |

## 3. Design
```mermaid
flowchart LR
    WR(["we, wa, wd, clk, rst"]) -->|"posedge clk: rst / we=1, wa != 0"| REG["16x16 Storage (FF or 3x LUTRAM)"]
    RA1(["ra1"]) --> REG
    RA2(["ra2"]) --> REG
    DBGA(["dbg_addr"]) --> REG

    REG -->|"r1_raw"| MUX1["x0=0 / Bypass Mux (Port 1)"]
    WR -.->|"wd (we=1, wa == ra1, ra1 != 0)"| MUX1
    MUX1 --> RD1(["rd1"])

    REG -->|"r2_raw"| MUX2["x0=0 / Bypass Mux (Port 2)"]
    WR -.->|"wd (we=1, wa == ra2, ra2 != 0)"| MUX2
    MUX2 --> RD2(["rd2"])

    REG -->|"dbg_raw"| MUXD["x0=0 Mux (Debug, no bypass)"]
    MUXD --> DBGD(["dbg_data"])
```

Writes happen on posedge `clk` when `we=1` and `wa != 0`. Reads on `rd1` and `rd2` are combinational: `x0` always returns 0, and if `we=1` with `wa == ra` (for non-zero `ra`), `wd` is bypassed directly to the output to avoid the WB-to-ID hazard. `dbg_data` reads the stored register value with no bypass.

A `generate` block selects between `IMPL="FF"` (16x16 register array with synchronous reset, where Vivado optimizes away `r[0]` to 240 FFs) and `IMPL="LUTRAM"` (three 16x16 distributed RAM copies written together so all three read ports can read independently, no reset).

## 4. Verification
make test -> PASS

| Test ID | What it checks | Result |
|---|---|---|
| TD | Timing diagram (cycle 1 bypass on x5, cycle 3 write to x0 ignored) | PASS |
| T06-1 | Reset clears all 16 registers on all three ports | PASS |
| T06-2 | Walking-1, walking-0, 0xAAAA, 0x5555 on every register | PASS |
| T06-3 | Writes to x0 ignored, no bypass for x0 | PASS |
| T06-4 | Bypass on port 1, port 2, both; no bypass when we=0 | PASS |
| T06-5 | Both read ports read same register; debug port reads all registers | PASS |
| T06-6 | 10,000 random cycles against reference array | PASS |
| T06-7 | IMPL="LUTRAM" passes T06-2 to T06-6 | PASS |

`tb/tb_regfile.v` (`make test`) runs a 50 MHz (20 ns period) dual-DUT (`FF` + `LUTRAM`) behavioral unit testbench covering `TD` and `T06-1` through `T06-7` (`PASS`, 0 errors).

Separately, Vivado 2026.2 3-mode verification at 50 MHz (20 ns period, single-DUT `IMPL="FF"` harness with a 140 ns reset window clearing Xilinx's 100 ns GSR) confirms cycle-for-cycle equivalence across Behavioral, Post-Synthesis Functional, and Post-Synthesis Timing simulations (`PASS`, 0 errors):

- Behavioral: `doc/G06_wave.png`
- Post-Synthesis Functional: `doc/G06_wave_postsynth_func.png`
- Post-Synthesis Timing: `doc/G06_wave_postsynth_timing.png`

![Behavioral 50 MHz Waveform](doc/G06_wave.png)

![Post-Synthesis Functional 50 MHz Waveform](doc/G06_wave_postsynth_func.png)

![Post-Synthesis Timing 50 MHz Waveform](doc/G06_wave_postsynth_timing.png)

## 5. Synthesis (out of context, ZCU104, 50 MHz)
| LUT | FF | LUTRAM | BRAM | DSP | worst path (ns) | path description |
|---|---|---|---|---|---|---|
| 236 | 240 | 0 | 0 | 0 | 1.164 | FF -> rd (read path ra -> rd is 0.857 ns, 0 latches, WNS +18.771 ns) |

## 6. Task-specific items
FF vs LUTRAM synthesis study (Vivado 2026.2, ZCU104 `xczu7ev-ffvc1156-2-e`, out of context, 50 MHz):

| Implementation | LUTs (total) | LUT-RAM | FFs | Read-path delay (ns) |
|---|---|---|---|---|
| IMPL="FF" | 236 | 0 | 240 | 0.857 |
| IMPL="LUTRAM" | 83 | 30 | 0 | 0.616 |

We recommend keeping `IMPL="FF"` for the core. `IMPL="LUTRAM"` uses fewer LUTs, zero FFs, and has a slightly shorter read path, but `IMPL="FF"` meets 50 MHz with +18.771 ns of slack and supports synchronous reset, which is needed to match the ISS trace from reset.

## 7. Known issues
- None functional.
- `IMPL="LUTRAM"` has no reset, so unread registers show X in simulation until written.
- `rtl/regfile.v` uses `/* verilator lint_off WIDTH */` around `IMPL == "LUTRAM"` to suppress Verilator's width-mismatch warning on the string parameter comparison (e.g., `"FF"` vs `"LUTRAM"`).

## 8. ASIC Layout Sign-Off (SKY130 / OpenLane 2)
RTL-to-GDS layout completed via OpenLane v2.3.10 (`sky130A` / `sky130_fd_sc_hd`, `IMPL="FF"`, `50 MHz` / `20.0 ns` clock period, `4.0 ns` input/output delay, `FP_CORE_UTIL=40`, `PL_TARGET_DENSITY_PCT=45`).

| Metric | Value | Status |
|---|---|---|
| Magic DRC | 0 violations (KLayout DRC = 0, XOR = 0) | PASS |
| Netgen LVS | 0 errors (Circuits match uniquely) | PASS |
| Typical Setup (`nom_tt_025C_1v80`) | Worst slack +9.698 ns (WNS 0.000 ns, TNS 0.000 ns, 0 vio) | PASS |
| Typical Hold (`nom_tt_025C_1v80`) | Worst slack +0.475 ns (WNS 0.000 ns, TNS 0.000 ns, 0 vio) | PASS |
| Antenna Violations | 0 (0 nets/pins, 3 antenna diodes inserted) | PASS |
| Die Area | 43,291.4 µm² (`202.775 µm x 213.495 µm`) | - |
| Core Area | 36,434.9 µm² (`191.36 µm x 190.40 µm`) | - |
| Final Core Utilization | 47.82% (`0.478159`) | - |
| Standard Cell Count | 1,671 (`17,421.7 µm²` stdcell area; +504 tap, 2,443 fill/decap) | - |

GDS Layout: doc/regfile_gds.png

![regfile SKY130 GDS](doc/regfile_gds.png)

