# rxpsm32: ChipFoundry OpenFrame submission (branch v1.1)

rxpsm32 is a dual-core Hazard3 RISC-V microcontroller with programmable state machines, 64 KiB of SRAM,
and an execute-in-place interface for external SPI flash. It targets SkyWater sky130A in the ChipFoundry
OpenFrame harness (`openframe_project_wrapper`). This repository contains the shuttle layout, the powered
gate-level netlist, the hard macros and the LVS configuration.

Branch `v1.1` holds the design intended for submission. Branch `main` holds the previous design (Base VarA).

## Design

- Two Hazard3 RISC-V cores, 64 KiB of SRAM (eight SRAM22 2048x32 macros) and an SRAM22 1024x32 XIP cache for
  external SPI flash.
- Programmable state machines (PSM-L and PSM-E v2) with the `psmx0` pad crossbar: any PSM pin on any routable pad.
- Peripherals including two UARTs, two SPI controllers and an I2C controller, a 12-bit SAR ADC and a 16 MHz RC
  oscillator.

## Files

| Path | What | SHA-256 |
|---|---|---|
| `gds/openframe_project_wrapper.gds` | wrapper layout (raw GDS, Git LFS) | `82e34f523980cffa9f139685d4320fe5eb965eabc6eb35774b1b979bfc565fb3` |
| `verilog/gl/openframe_project_wrapper.v` | powered gate-level netlist (Git LFS) | `3efab992f953d6d035240cfd36b5cf627c8160061b72d442c84cec2dc1b2e5f0` |
| `lvs/openframe_project_wrapper/lvs_config.json` | LVS and OEB configuration | |
| `.cf/project.json` | ChipFoundry project file (type openframe) | |

**LVS configuration:** the ADC substrate is isolated (`EXTRACT_CREATE_SUBCUT adc_top`), so its ground extracts as its
own net (`vssd2`). The analog macros are compared against their netlists in `spi/lvs/`: the RC oscillator against its
upstream schematic netlist, the ADC against a netlist extracted from `gds/adc_top.gds` (the ADC has no upstream
schematic). The SRAM22 macros are compared as black boxes through port-only models
(`lvs/openframe_project_wrapper/sram/`); their full transistor netlists are in `spi/lvs/`.

## Clock and timing

The chip boots from the external clock pin (`clk_pin`, GPIO 38) at divide by 1 (`CLK_CLK_DIV` resets to 1 for the pin
and to 2 for the RC oscillator).

- **10 MHz `clk_pin`:** setup timing is met at every corner (slow corner +12.5 ns).
- **20 MHz `clk_pin`:** only typical and fast silicon meet setup (slow corner -13.9 ns on the PSM-E fetch path and the
  `rcc_ff2` power-up release; typical +0.22 ns on that release).
- The reported hold failures are the `gpio_in[38]` clock-pad synchroniser and the clock-out counter, both SDC
  artefacts.

## SRAM22 FEOL markers (ChipFoundry precheck 1.4.0)

KLayout FEOL reports two `lvtn.ENC.2` markers, both inside SRAM22: one in the `tapped_dff` cell of
`sram22_2048x32m8w8` and one in that of `sram22_1024x32m8w8` (named `GF_tapped_dff` and `UN_tapped_dff` in the
wrapper GDS), at (-1.66, 5.2) / (-1.3, 5.22) um in cell coordinates. The same deck reports the same single marker on
each SRAM22 GDS in `gds/` on its own. There are no other FEOL markers.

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
