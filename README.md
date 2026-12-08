# rxpsm32: ChipFoundry OpenFrame submission

rxpsm32 is a dual-core Hazard3 RISC-V microcontroller with programmable state machines, 64 KiB of SRAM,
and an execute-in-place interface for external SPI flash. It targets SkyWater sky130A in the ChipFoundry
OpenFrame harness (`openframe_project_wrapper`). This repository contains the shuttle layout, the powered
gate-level netlist, the hard macros and the LVS configuration.

Branch `main` holds the Base VarA design. Branch `v1.1` holds the newer design intended for submission.

## Design (Base VarA)

- Two Hazard3 RISC-V cores, 64 KiB of SRAM (eight SRAM22 2048x32 macros) and an SRAM22 1024x32 XIP cache for
  external SPI flash.
- Programmable state machines (PSM-L and PSM-E).
- Peripherals including a 12-bit SAR ADC and a 16 MHz RC oscillator.

## Files

| Path | What | SHA-256 |
|---|---|---|
| `gds/openframe_project_wrapper.gds` | wrapper layout (raw GDS, Git LFS) | `893fa90e2aa9eb2f93dec665cdd32bddb82387616aba6b9ebefa45f6e83b6f6e` |
| `verilog/gl/openframe_project_wrapper.v` | powered gate-level netlist (Git LFS) | `994981aaef4c70c8e31ecf1627fb0038d3dbed7d7f96f4c032d30535be64bd32` |
| `lvs/openframe_project_wrapper/lvs_config.json` | LVS and OEB configuration | |
| `.cf/project.json` | ChipFoundry project file (type openframe) | |

**LVS configuration:** the ADC substrate is isolated (`EXTRACT_CREATE_SUBCUT adc_top`), so its ground extracts as its
own net (`vssd2`). The analog macros are compared against their netlists in `spi/lvs/`: the RC oscillator against its
upstream schematic netlist, the ADC against a netlist extracted from `gds/adc_top.gds` (the ADC has no upstream
schematic). The SRAM22 macros are compared as black boxes through port-only models
(`lvs/openframe_project_wrapper/sram/`); their full transistor netlists are in `spi/lvs/`.

## Board clock

Use a **20 MHz external clock** on GPIO 38 for bring-up and leave the clock-select strap on GPIO 43 open. The reset
divider is `/2`, so the CPU starts at 10 MHz. Build firmware for the actual board clock so clock-derived settings
match. Final timing qualification is pending.

## SRAM22 FEOL markers (ChipFoundry precheck 1.4.0)

KLayout FEOL reports two `lvtn.ENC.2` markers, both inside SRAM22: one in each of the two SRAM22 `tapped_dff` cells
(`tapped_dff` and `tapped_dff$1` in the wrapper GDS), at (-1.66, 5.2) / (-1.3, 5.22) um in cell coordinates. The same
deck reports the same single marker on each SRAM22 GDS in `gds/` on its own. There are no other FEOL markers.

## Hard macros

The wrapper GDS already contains every macro's layout. These are the macros on their own, for checking them separately
and for LVS:

| Cell | Count in the chip | `gds/` (raw, Git LFS), SHA-256 | `lef/` | `spi/lvs/` | `verilog/blackbox/` | Source / license |
|---|---|---|---|---|---|---|
| `sram22_2048x32m8w8` | 8 (64 KB) | `c877141c147c…` | ✅ | [full netlist](spi/lvs/sram22_2048x32m8w8.spice) | ✅ | [ucb-substrate/sram22_sky130_macros](https://github.com/ucb-substrate/sram22_sky130_macros); see upstream for the license |
| `sram22_1024x32m8w8` | 1 (XIP cache) | `9efbc6aff1d6…` | ✅ | [full netlist](spi/lvs/sram22_1024x32m8w8.spice) | ✅ | same |
| `adc_top` | 1 | `8cad2b0ce10e…` | ✅ | ✅ (extracted from the layout) | ✅ | [iic-jku/SKY130_SAR-ADC1](https://github.com/iic-jku/SKY130_SAR-ADC1) commit `3cec582`, Apache-2.0 (`licenses/`) |
| `sky130_ef_ip__rc_osc_16M` | 1 | `4e198f2f776b…` | ✅ | ✅ (upstream schematic) | ✅ | R. T. Edwards' sky130_ef_ip__rc_osc_16M, Apache-2.0 (`licenses/`) |

- **SRAM22:** the upstream GDS plus one PR boundary rectangle (layer 235/4) per macro. The netlists are the upstream
  ones with the leading whitespace of each line removed (netgen reads the first column).
- **adc_top:** the upstream layout with two DRC-driven changes: the MiM-capacitor met3 strap spacing and one poly
  contact in the delay cell `sky130_mm_sc_hd_dlyPoly5ns`.
- **sky130_ef_ip__rc_osc_16M:** the upstream layout with the N-well edges moved away from the high-resistance poly.
