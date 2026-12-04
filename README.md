# rxpsm32: ChipFoundry OpenFrame submission

rxpsm32 is a dual-core RISC-V (Hazard3) microcontroller with programmable state-machine peripherals (PSM), on
SkyWater sky130A in the ChipFoundry OpenFrame (`openframe_project_wrapper`). The design itself is built in the
`rp2040-clone` project (hw-proj + librelane-job). This repo holds what ChipFoundry's tools take.

## Current contents: fanout, variant A, layout south-block (NOT signed off)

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

## Not done on this GDS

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

| Cell | Count in the chip | `gds/` (gzip) | `lef/` | `spi/lvs/` | `verilog/blackbox/` | Source / license |
|---|---|---|---|---|---|---|
| `sram22_2048x32m8w8` | 8 (64 KB) | md5 unpacked `aca22c04f8b9…` | ✅ | none yet | ✅ | [ucb-substrate/sram22_sky130_macros](https://github.com/ucb-substrate/sram22_sky130_macros); see upstream for the license |
| `sram22_1024x32m8w8` | 1 (XIP cache) | `808acc396ce4…` | ✅ | none yet | ✅ | same |
| `adc_top` | 1 | `308b6b1a1b91…`: the DRC-fixed copy (capm.SP.2) | ✅ | ✅ | ✅ | [iic-jku/SKY130_SAR-ADC1](https://github.com/iic-jku/SKY130_SAR-ADC1), Apache-2.0 (`licenses/`) |
| `sky130_ef_ip__rc_osc_16M` | 1 | `bffd2f0fd734…`: the DRC-fixed copy (nwell / urpm spacing) | ✅ | ✅ (schematic) | ✅ | R. T. Edwards' sky130_ef_ip__rc_osc_16M, Apache-2.0 (`licenses/`) |

ChipFoundry's KLayout FEOL, BEOL and off-grid decks on each macro alone (job macro-cf-drc-1, 2026-12-04):
- **adc_top and the RC oscillator:** 0 violations on all three.
- **sram22:** BEOL and off-grid 0; FEOL fails only `MR_licon.SP.8` / `SP.6` inside the bitcell arrays.

## History

- **v0.9** (rp2040-clone `650c740a`, south-block, old ADC and RC oscillator): commit `f65c89c` of this repo.
  - Routing: 0 detailed-routing violations.
  - cf-precheck 1.3.7: Top Cell PASS, XOR PASS, KLayout FEOL FAIL (sram22 bitcells 77,436; old ADC 397).

## Working in the container

`./podman-shell.sh` opens Ubuntu 22.04 with the `cf` CLI, the repo at `/work`. Pass `PDK_ROOT=/path ./podman-shell.sh` to
mount a PDK for `cf precheck`; `cf setup` fetches the tools into `caravel/`, `dependencies/` (ignored by git). The large
files use Git LFS: `git lfs` is in the container, and on the host use `nix-shell -p git-lfs`.
