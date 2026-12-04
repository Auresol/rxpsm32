# rxpsm32: ChipFoundry OpenFrame submission

rxpsm32 is a dual-core RISC-V (Hazard3) microcontroller with programmable state-machine peripherals (PSM), on
SkyWater sky130A in the ChipFoundry OpenFrame (`openframe_project_wrapper`). The design itself is built in the
`rp2040-clone` project (hw-proj + librelane-job). This repo holds what ChipFoundry's tools take.

## Current contents: v0.9, layout south-block

| Path | What | Check |
|---|---|---|
| `gds/openframe_project_wrapper.gds.gz` | final GDS (Magic stream-out), gzip; Git LFS | md5 of the unpacked GDS `0c3c6703d6bac8a398a6cac0a0676229` (1,057,498,782 bytes) |
| `verilog/gl/openframe_project_wrapper.v` | powered gate-level netlist (fill insertion); Git LFS | 285,336,337 bytes |
| `verilog/rtl/` | the 94 flat sources the run synthesized (the librelane-job bundle's `src/`) | |
| `signoff/v0.9-south-block/` | that run's LibreLane `config.json`, `bundle.json` and `constraints/` (asic.sdc) | |
| `.cf/project.json` | ChipFoundry project file (type openframe) | |

**Where it comes from:**
- **Commit:** rp2040-clone `650c740a`, tag v0.9.
- **Run:** `v09-sweep-south-block-650c740a`, member `route.grt_adjustment-0.15`.
- **Floorplan:** south-block. 8 x sram22 2048x32 + 1 x 1024x32 for the XIP cache.
- **Settings:** density 30, max wire length 500, GRT adjustment 0.15.
- **Routing:** 0 detailed-routing violations.

## Known open items: this GDS does not pass the precheck yet

cf-precheck 1.3.7, run 2026-12-04:
- **Top Cell:** PASS.
- **XOR:** PASS.
- **KLayout FEOL:** FAIL, 77,833 violations:
  - `MR_licon.SP.8` / `SP.6`, 77,436: inside the sram22 SRAM bitcell arrays (SkyWater's own bitcell fails the deck
    alone). Asked to ChipFoundry; a version with the efabless SRAM (`ef-sram`) is being built.
  - `MR_capm.SP.2`, 397: the ADC macro. Fixed in the macro since, not yet in this GDS.
- **The RC oscillator macro in this GDS** is the old one (DRC fix since).
- **Gate-level simulation** of this netlist has not been run.

## Working in the container

`./podman-shell.sh` opens Ubuntu 22.04 with the `cf` CLI, the repo at `/work`. Pass `PDK_ROOT=/path ./podman-shell.sh` to
mount a PDK for `cf precheck`; `cf setup` fetches the tools into `caravel/`, `dependencies/` (ignored by git). The large
files use Git LFS: `git lfs` is in the container, and on the host use `nix-shell -p git-lfs`.
