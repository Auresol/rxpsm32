# rxpsm32: ChipFoundry OpenFrame submission

rxpsm32 is a dual-core Hazard3 RISC-V microcontroller with programmable state machines, 64 KiB of SRAM,
and an execute-in-place interface for external SPI flash. It targets SkyWater sky130A in the ChipFoundry
OpenFrame harness (`openframe_project_wrapper`). This repository contains the shuttle layout, powered
netlist, and precheck configuration. The source design is maintained in `rp2040-clone`.

## Branch v1.1: everything-clock-fix + net7480 jumper (candidate)

This branch replaces the wrapper GDS and powered netlist with the `everything-clock-fix` layout. Everything
below this section describes Base VarA on `main`; the LVS configuration (ADC substrate subcut) is inherited.

- **Design:** `rp2040-clone` commit `df9639f8`, chip version `everything-clock-fix`: Base plus PSM-E v2, the
  `psmx0` pad crossbar, periph-plus (i2c0, spi1, uart1), the I2C START/timeout fixes, the mlacc fixes (BUG-0286,
  address alignment) and the registered DMA refusal. It boots from `clk_pin` at divide by 1 (`CLK_CLK_DIV` resets to 1
  for the pin and to 2 for the RC).
- **Layout:** route `evcf-antenna-m0` (0 detailed-route markers) plus one hand met2 jumper on `net7480` (190 um met1
  into `_380195_/RESET_B`, cut at x 2654.43-2656.27 um, y 3072.75 um), finished by LibreLane job `evcf-jumper-finish`:
  0 antenna nets (the ADC pins carried no antenna data then; see the ADC jumpers below), Magic/KLayout XOR 0, 0 critical disconnected pins. CF BEOL on a window around the jumper: 0 markers.
- **GDS edits after streamout** (raw Magic GDS sha256 `fef8654b2bf7ecdf7b1266a6456adc77087e3da06659577335433bb6d033dfb4`):
  - the 10 duplicate power-rail pin labels removed, the same set as on `main` (OEB net naming);
  - the ADC delay-cell `MR_licon.SP.6` contact and NPC edit (the same two polygons as on `main`). In this layout the
    cell is named `HY_sky130_mm_sc_hd_dlyPoly5ns` (158 instances); the standalone `gds/adc_top.gds` keeps the plain names;
  - the rc_osc `avss` via move of `main` is not needed: this route has no via there, and CF BEOL on that corner is clean.
  - one met3 rectangle (x 1449.140-1450.855, y 2087.650-2088.285 um) joining two `vss` via-stack landing pads of the
    sram22_1024 macro grid that were 0.255 um apart (CF BEOL `m3.2`, the only BEOL marker of the full v1.1 run;
    rp2040-clone BUG-0361, replay script `drc-workaround/patch_v11_sram_vss_met3.py`). Same net; targeted CF BEOL on a
    60 um window: 1 interior marker before, 0 after.
  - 15 power-pin labels removed from unconnected pad stubs (met3 label 70/5), the source of ChipFoundry's LVS `_uq`
    nodes: each unused supply (`vccd`, `vdda`, `vdda2`, `vddio`, `vssa`, `vssa2`, `vssd`, `vssio`) keeps one label, and
    `vccd2` / `vssd2` keep only their connected labels, so the ADC ground pad extracts as plain `vssd2`. Labels only:
    every other shape count is unchanged. Replay script `drc-workaround/patch_v11_power_labels.py`.
  - met4 antenna jumpers on the 4 nets into `adc_top` `config_1_in[4]`, `[8]`, `[9]`, `[10]` (rp2040-clone BUG-0362: the
    ADC LEF has no antenna gate data, so the flow never checked these nets; with the areas from the ADC netlist,
    OpenROAD found 1.1-1.3 mm met3 runs at PAR 9,522-10,801 against limits of 2,774-3,843). Each met3 wire is cut at
    x 534.19-537.81 um and bridged on met4 with two via3, leaving about 16 um of met3 on the ADC pin (PAR about 150).
    Same connectivity (window net count unchanged), CF BEOL window clean. Replay script
    `drc-workaround/patch_v11_adc_antenna_jumpers.py`.
- **Files:** `gds/openframe_project_wrapper.gds` sha256 `82e34f523980cffa9f139685d4320fe5eb965eabc6eb35774b1b979bfc565fb3`
  (before the ADC antenna jumpers: `d32aad68fa682e39cd7e43cb06a3c66a73a64037ab27852eb33185eff3a2d65d`; after the met3 pad merge only: `6211ec9df6cd141047b4b6e2444bcf42f4a7b72bead54d503809eb9e930de3dc`; before both:
  `df26952addba3cceb1a6716f65bb8a26891e61be311cb81d26eea724c52e239b`);
  `verilog/gl/openframe_project_wrapper.v` (final powered netlist of `evcf-jumper-finish`) sha256
  `3efab992f953d6d035240cfd36b5cf627c8160061b72d442c84cec2dc1b2e5f0`.
- **Timing** (post-route STA on the routed layout, setup): with a 10 MHz `clk_pin` (divide by 1) every corner meets
  (slow corner +12.5 ns). At 20 MHz only typical and fast silicon meet: slow corner -13.9 ns on the PSM-E fetch path
  and the `rcc_ff2` power-up release, typical +0.22 ns on that release. Hold failures are the `gpio_in[38]` clock-pad
  synchroniser and the clock-out counter (SDC artefacts).
- **LVS configuration:** `LVS_SPICE_FILES` now also lists the analog macros, so LVS compares their insides instead of
  black-boxing them: `spi/lvs/sky130_ef_ip__rc_osc_16M.spice` (upstream schematic netlist) and `spi/lvs/adc_top.spice`,
  re-extracted from `gds/adc_top.gds` with cf-precheck's Magic (8.3.471) and extract settings (the previous file came
  from an older tool and named 408 flip-flop transistors `nfet_01v8` instead of `special_nfet_01v8`). Standalone netgen:
  rc_osc matches its schematic (standalone and in the wrapper); the ADC in the wrapper matches this reference.
  The sram22 macros stay black-boxed with port-only stubs (`lvs/openframe_project_wrapper/sram/`); the full upstream
  netlists are in `spi/lvs/`.
- **Prechecks:** the full v1.1 run (jarn-yam-machine, GDS `df26952a…`) failed BEOL with the one `m3.2` fixed above and
  LVS on the `_uq` labels and black boxes; XOR, OEB and the pin-label check passed. On the label-patched GDS
  (`d32aad68`): FEOL only the 2 SRAM22 `lvtn.ENC.2` markers (the jumpers change no FEOL layer). On this GDS
  (`82e34f52`): the light checks pass except `openram_sram_check` (SRAM22 replica cells); LVS, OEB, XOR and BEOL
  are running.
  The RTL-to-netlist equivalence check is not recorded here.

## Current baseline: Base VarA, south-block

The wrapper GDS and matching powered netlist come from `rp2040-clone` commit
`10adb45ea17b31d7615cabd050d8dcc736285f6a`. This baseline includes the GPIO 23/24
digital-input tie-off, the met3 ground-landing spacing repair, and the met1 antenna
jumper. The embedded ADC includes the delay-cell contact ECO below. The watchdog reset deadlock fix landed
after this RTL revision.

- GDS: `gds/openframe_project_wrapper.gds` (raw GDS stored in Git LFS). SHA-256:
  `65d5dc7cf0553050f8b40a7dcc0009daf8a5a44513b31d8536cb55e7fa43541c`.
- Powered netlist: `verilog/gl/openframe_project_wrapper.v`. SHA-256:
  `994981aaef4c70c8e31ecf1627fb0038d3dbed7d7f96f4c032d30535be64bd32`.
- LVS and OEB config: `lvs/openframe_project_wrapper/lvs_config.json`. It uses
  SRAM22 pin-only models to check top-level connections. Upstream SRAM22 transistor
  netlists are in `spi/lvs/`.
- The GDS includes the ADC and oscillator power-landing repairs. The oscillator
  ground strap and five vias were aligned to the 5 nm manufacturing grid.
  ChipFoundry targeted BEOL returned zero markers across six windows. The oscillator
  window also returned zero off-grid and FEOL markers, and the local ground-path
  connectivity audit passed.

### Board clock and firmware

Use a **20 MHz external clock** on GPIO 38 for bring-up and leave the clock-select strap on GPIO 43 open.
The reset divider is `/2`, so the CPU starts at 10 MHz. Build firmware for the actual board clock
(`BOARD_CLK_PIN_HZ=20000000` in the Base firmware profile) so clock-derived settings match and the BSP
programs the RCC microsecond tick correctly. Final timing qualification is pending.

### ADC delay-cell FEOL repair

CF Precheck 1.4.0 job `base-varA-feol-cf-latest` found three markers on the
pre-repair wrapper GDS (SHA-256 `4c4a378ce30b505f1192230cd53830775ee8edb2b2d053297eeeaf622afa90c5`).
Two `lvtn.ENC.2` markers are internal to SRAM22 (`tapped_dff` and `tapped_dff$1`).
The third, `MR_licon.SP.6`, was inside the ADC clock generator delay cell
`sky130_mm_sc_hd_dlyPoly5ns`. The 1.4.0 deck detects the contact-to-implant
overlap that 1.3.9 missed.

The repair moves the poly contact 130 nm and extends its NPC enclosure.
Only those two polygons changed in the wrapper and the standalone ADC GDS.
The repaired `gds/adc_top.gds` has SHA-256
`8cad2b0ce10e326fc290f474ccbe9da4ebb2f1c8d220c1b15ca5d77e2c059b03` and returns zero FEOL markers with the 1.4.0 deck.
Before-and-after Magic extraction matched the delay cell's 11 devices,
connectivity, and 34 capacitance entries. Full-chip FEOL on the repaired wrapper (CF 1.4.0) reports only the two
SRAM22 `lvtn.ENC.2` markers. The ADC LVS reference `spi/lvs/adc_top.spice` was later re-extracted from this
repaired `gds/adc_top.gds` (see the LVS and OEB config above).

### ChipFoundry precheck before the ADC delay-cell repair

CF Precheck v1.3.9 job `base-varA-all-surface-cf-signoff-r2` used the pre-repair
GDS identified above and the same powered netlist.

| Check | Result |
|---|---|
| Top Cell, XOR, Spike Check | Pass |
| KLayout Offgrid, Zero Area, Illegal Cell Name | Pass |
| KLayout Metal Density, Pin Label Overlap | Pass |
| OEB | Precheck pass. The backend returned status 4 and the report lists 81 GPIO warnings. |
| LVS | Fail. Top-level pin matching failed. The report places `adc_top/VSS` on `vssd1` in layout and `vssd2` in the source. |
| KLayout FEOL | Fail. All 77,436 markers are in internal SRAM22 cells. |
| OpenRAM SRAM | Fail. The deck flagged the SRAM22 macros. |
| KLayout BEOL | Full-chip run in progress at the time of this record. The six targeted windows returned zero markers. |
| Magic DRC | Optional check skipped. |

**Items for ChipFoundry review**

- **LVS:** Confirm the intended ADC ground connection and treatment of the remaining wrapper pin
  discrepancies. The run reports `adc_top/VSS` on `vssd1` in the extracted layout and `vssd2` in the
  source. The unused `mask_rev[31:0]` inputs matched by name.
- **SRAM22:** With CF 1.4.0 the only FEOL markers are two `lvtn.ENC.2` inside SRAM22's `tapped_dff` (1.3.9 reported
  77,436 internal licon markers). The OpenRAM check separately flags SRAM22's replica cells (their names carry a
  `$1` or `GF_`/`UN_` prefix in our GDS, so its SRAM22 exemption does not match them). We are requesting review of the internal
  findings and macro acceptance. The chip-to-SRAM connections remain in scope for review.

The [OEB report for the pre-repair GDS](signoff/base-varA-all-surface-cf-signoff-r2/cvc.oeb.report)
covers this baseline. The [earlier OEB report](signoff/base-varA-adc-oeb-local-eco/cvc.oeb.report)
covers the ADC GPIO tie-off ECO on GDS SHA-256
`9e0afa24b99e7fcb314931580b06bd55f1d2a5c58a4a702dd252e28e33cf1a48`.

## Previous baseline: fanout VarA, south-block

The archived fanout inputs below describe the previous GDS and powered netlist. The
`verilog/rtl/` and archived `signoff/` source snapshots remain from that run.

| Path | What | Check |
|---|---|---|
| `gds/openframe_project_wrapper.gds.gz` | GDS (Magic stream-out), gzip; Git LFS | md5 of the unpacked GDS `3a7be9964f079d8fbd2afe7989fc75e9` (1,119,480,112 bytes) |
| `verilog/gl/openframe_project_wrapper.v` | powered gate-level netlist (fill insertion); Git LFS | 284,468,571 bytes, md5 `1254a4d78b34…` |
| `verilog/rtl/` | the 95 flat sources the run synthesized (the librelane-job bundle's `src/`) | |
| `signoff/fanout-varA-south-block/` | that run's LibreLane `config.json`, `bundle.json` and `constraints/` (asic.sdc) | |
| `.cf/project.json` | ChipFoundry project file (type openframe) | |

**Where it comes from:**
- **Commit and version:** rp2040-clone `10adb45e`, version `fanout`: the one-block PSM-L (4 SMs, 24 channels), PSM-E,
  and the pad crossbar psmx0 (any PSM pin on any routable pad).
- **Macros:** the DRC-fixed ADC and RC oscillator; sram22 for the SRAM.
- **Run:** `fanout-varA-south-block-10adb45e-3` (cherry). It continues the synthesis of
  `fanout-grt-south-block-sprint-10adb45e`, with the asic.sdc flat-path fix (`u_chip/` -> `u_chip.`) hand-patched in the
  constraints.
- **Settings:** recipe v09-submit (density 30, max wire length 500, GRT adjustment 0.15, hold margin 0.25), floorplan
  south-block.
- **Routing:** global routing 0 overflow (met2 60.9 %); detailed routing ended with **1 violation**.

### Checks pending on the previous fanout GDS

- **No signoff.** The run stopped right after stream-out, at `Odb.CheckDesignAntennaProperties`: the recipe turns
  Magic.WriteLEF off, and that check needs its LEF. Not run: XOR, Magic / KLayout DRC, LVS, final multi-corner timing, the
  antenna check.
- **1 detailed-routing violation** left.
- **rcc0's hand clock / reset cells weren't held by the resizer.** The don't-touch pattern of this run still had the old
  path form, so it matched nothing.
- **sram22's bitcells fail ChipFoundry's KLayout FEOL deck** (`MR_licon.SP.8` / `SP.6`): a waiver or another SRAM is
  needed (see Hard macros).
- **Gate-level simulation** of this netlist has not been run.

## Hard macros (for macro checks and LVS)

The wrapper GDS already contains every macro's layout. These are the macros on their own, for checking them separately
and for LVS:

| Cell | Count in the chip | `gds/` (raw, Git LFS) | `lef/` | `spi/lvs/` | `verilog/blackbox/` | Source / license |
|---|---|---|---|---|---|---|
| `sram22_2048x32m8w8` | 8 (64 KB) | md5 `aca22c04f8b9…` | ✅ | [SPICE](spi/lvs/sram22_2048x32m8w8.spice) | ✅ | [ucb-substrate/sram22_sky130_macros](https://github.com/ucb-substrate/sram22_sky130_macros); see upstream for the license |
| `sram22_1024x32m8w8` | 1 (XIP cache) | `808acc396ce4…` | ✅ | [SPICE](spi/lvs/sram22_1024x32m8w8.spice) | ✅ | same |
| `adc_top` | 1 | sha256 `8cad2b0ce10e…`: the DRC-fixed copy (capm.SP.2, licon.SP.6) | ✅ (no antenna data, see below) | ✅ (extracted: no upstream schematic) | ✅ | [iic-jku/SKY130_SAR-ADC1](https://github.com/iic-jku/SKY130_SAR-ADC1), Apache-2.0 (`licenses/`) |
| `sky130_ef_ip__rc_osc_16M` | 1 | `bffd2f0fd734…`: the DRC-fixed copy (nwell / urpm spacing) | ✅ | ✅ (schematic) | ✅ | R. T. Edwards' sky130_ef_ip__rc_osc_16M, Apache-2.0 (`licenses/`) |

ChipFoundry's KLayout FEOL, BEOL and off-grid decks on each macro alone (job macro-cf-drc-1, 2026-12-04):
- **adc_top and the RC oscillator:** 0 violations on all three.
- **adc_top antenna:** `lef/adc_top.lef` has no `ANTENNAGATEAREA`/`ANTENNADIFFAREA`, so the flow cannot
  antenna-check nets into the ADC (rp2040-clone BUG-0362). With the per-pin areas from `spi/lvs/adc_top.spice`, OpenROAD
  finds no ADC-input violation on main's route; branch `v1.1` needed four met4 jumpers there.
- **sram22:** BEOL and off-grid 0; FEOL fails only `MR_licon.SP.8` / `SP.6` inside the bitcell arrays.

## History

- **v0.9** (rp2040-clone `650c740a`, south-block, old ADC and RC oscillator): commit `f65c89c` of this repo.
  - Routing: 0 detailed-routing violations.
  - cf-precheck 1.3.7: Top Cell PASS, XOR PASS, KLayout FEOL FAIL (sram22 bitcells 77,436; old ADC 397).

## Working in the container

`./podman-shell.sh` opens Ubuntu 22.04 with the `cf` CLI, the repo at `/work`. Pass `PDK_ROOT=/path ./podman-shell.sh` to
mount a PDK for `cf precheck`; `cf setup` fetches the tools into `caravel/`, `dependencies/` (ignored by git). The large
files use Git LFS: `git lfs` is in the container, and on the host use `nix-shell -p git-lfs`.
