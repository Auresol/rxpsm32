# rxpsm32: ChipFoundry OpenFrame submission

rxpsm32 is a dual-core Hazard3 RISC-V microcontroller with programmable state machines, 64 KiB of SRAM,
and an execute-in-place interface for external SPI flash. It targets SkyWater sky130A in the ChipFoundry
OpenFrame harness (`openframe_project_wrapper`). This repository contains the shuttle layout, the powered
gate-level netlist, the hard macros and the LVS configuration.

This branch is **v1.2**, a replacement candidate for the chipIgnite window (2026-12-09). `main` and `v1.1` hold the
submitted design; branch `base-vara` holds Base VarA.

## Design

- Two Hazard3 RISC-V cores, 64 KiB of SRAM (eight SRAM22 2048x32 macros) and an SRAM22 1024x32 XIP cache for
  external SPI flash.
- Programmable state machines **PSM-L v2** (four 32-bit state machines with input capture: 32 capture lanes, each on any
  pad) and **PSM-E v2**, with the `psmx0` pad crossbar: any PSM output on any routable pad, any pad on any input lane.
- A field-oriented-control accelerator (`foc0`).
- Peripherals: one UART, one SPI controller (no I2C, no second UART/SPI: those are in `v1.1`), a 12-bit SAR ADC and a
  16 MHz RC oscillator.
- Flash image header: the RX32V1 format (`sysinfo.BOOT_FORMAT` = 1); images built for `v1.1` (legacy header) do not boot.
- Source: rp2040-clone chip version `v1-1` (branch `v1-1-tests`, commit 3f868c0b); `verilog/rtl` holds the 97
  synthesized sources of this layout, `signoff/constraints/asic.sdc` its constraints.

## Files

| Path | What | SHA-256 |
|---|---|---|
| `gds/openframe_project_wrapper.gds` | wrapper layout (raw GDS, Git LFS) | `e8ab9e1e616c36b06742bf3b9cdad2e54d9806f01602d0ab2ee3855341e4b63b` |
| `verilog/gl/openframe_project_wrapper.v` | powered gate-level netlist (Git LFS) | `b26d4b777ffb6a0278e337a7c773d4f8d39264530deda9d4368fcf9a32f46f77` |
| `lvs/openframe_project_wrapper/lvs_config.json` | LVS and OEB configuration | |
| `.cf/project.json` | ChipFoundry project file (type openframe) | |

**LVS configuration:** the ADC substrate is isolated (`EXTRACT_CREATE_SUBCUT adc_top`), so its ground extracts as its
own net (`vssd2`). The analog macros are compared against their netlists in `spi/lvs/`: the RC oscillator against its
upstream schematic netlist, the ADC against a netlist extracted from `gds/adc_top.gds` (the ADC has no upstream
schematic). The SRAM22 macros are compared as black boxes through port-only models
(`lvs/openframe_project_wrapper/sram/`); their full transistor netlists are in `spi/lvs/`.

## Clock and timing

The chip boots from the external clock pin (`clk_pin`, GPIO 38) at divide by 1 (`CLK_CLK_DIV` resets to 1 for the pin
and to 2 for the RC oscillator). Post-route STA on this layout at a 20 MHz internal clock (50 ns):

| Corner | Setup |
|---|---|
| slow (max_ss, 100 C, 1.6 V) | -11.3 ns; about 13-14 MHz is met (sweep: +4.0 ns at 12.5 MHz) |
| typical (max_tt) | about 0 to +1.8 ns: 20 MHz with little margin |
| fast (min_ff) | +11.7 ns |

Slow-corner limits, all from four sources: the PSM-L v2 bus refusal (`bus_refused`, a compare per program word), the
`rcc_ff2` power-up reset release (unbuffered, half cycle), the PSM-E fetch path (mostly its debug readback) and the XIP
cache lookup into the cores. At typical only the `rcc_ff2` release is within 5 ns. For a safe power-up on slow silicon,
start from the RC oscillator (strap) or a clock at or below 12.5 MHz, then switch to the 20 MHz pin. The reported hold
failures are the `gpio_in[38]` clock-pad synchroniser and the clock-out counter (SDC artefacts).

## Layout notes (v1.2)

- Router-clean (0 detailed-route markers). Antenna: the 37 `adc_top` inputs were checked with the ADC's gate and
  diffusion areas added (its LEF has none, rp2040-clone BUG-0362) and repaired with diodes; the 3 violations left after routing
  (`xbar.pc_sba0_mem_hwdata[26]` met3 1.25x, `net10382` met3 1.36x, `net338` into an SRAM `addr[4]` met1 2.4x) are fixed by
  GDS jumpers (rp2040-clone drc-workaround/patch_v12_sram6_addr4_jumper.py, patch_v12_met3_antenna_jumpers.py): each wire
  is cut near its gate and bridged one layer up (met2 / met4). Gate-side metal at the violating layer: net338 met1
  28.4 -> 5.3 um2, net10382 met3 50.6 -> 2.9 um2, hwdata[26] (_260640_.A2) met3 22.9 -> 7.7 um2. Clipped checks before vs
  after (FEOL, BEOL, offgrid, density, pin label, zero area, Magic DRC, extracted netlist) identical; no connection changes.
- Hand edits after routing (all CF BEOL-clean in a clipped window): scripted met1/met2/met3 jumpers on 4 antenna cuts; one
  local rip-up/reroute window (2478-2502, 1520-1543 um); after streamout: the ADC delay-cell `MR_licon.SP.6` contact
  fix, 25 power-pin labels removed from unconnected pad stubs, and the BUG-0361 met3 rectangle joining two SRAM22 `vss`
  landing pads (1449.140-1450.855, 2087.650-2088.285 um).
- LibreLane's Magic/KLayout XOR reports 18 differences, all at the `osc0` `vssd1` strap ends (3016, 2135) and
  (3101, 2135): the strap is 3 nm off grid in the routed DEF and the two streamers round it differently. The Magic GDS here
  is on grid there and CF BEOL-clean.
- After the ChipFoundry review (rp2040-clone BUG-0404): the `sky130_mm_sc_hd_dlyPoly5ns` nwell no longer overlaps a
  neighbour's hvtp (two corner strips cut off the cell definition, 158 nwell AND hvtp slivers removed).
- OEB (rp2040-clone BUG-0405): the pad crossbar read `gpio_in[23]` / `gpio_in[24]`, the ADC's analog pads with the input
  buffer disabled ("input connection to analog gpio - undriven"). The via1 into each input buffer (`input16`, `input17`)
  is removed and its A pin joined to the row's VGND rail with a met1 strip; the gate netlist has `.A(vssd1)` for both.
- Precheck (cf-precheck 1.4.0) on the BUG-0404 GDS: XOR, offgrid, density, pin label, zero area, spike, cellname, ROM
  pass; FEOL 2 = the SRAM22 markers below; OpenRAM = SRAM22 replica cells under the `AK_`/`L7_` prefixes; OEB = the
  BUG-0405 pads. The BUG-0405 edit was checked in clipped windows (FEOL, BEOL, offgrid, density, pin label, zero area,
  Magic DRC and an extracted netlist: only the two A pins change); full OEB and LVS on this hash are running.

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
