# potato-recomp

`potato-recomp` is a low-VRAM, No-Ray-Tracing compatibility and performance fork of [`Marvisak/VIctory`](https://github.com/Marvisak/VIctory), merging the `VIctory-LITE` 4 GB / 16 GB RAM stability stack with NVIDIA Streamline DLSS Super Resolution, AMD FSR 3 Frame Generation, and tested RTX 3050 4 GB face/phone/texture fixes under `--console series-s`.

> **Legal / Repository Policy Notice**
>
> This repository contains **only** clean-room compatibility runtime source code, build configuration, documentation, and the existing shader helper table (`crates/victory-formats/src/bcpack-tables.bin`). No copyrighted AAA game binaries, dumps, keys, shaders, or assets are included or accepted. All paths and scripts expect you to supply your own legally obtained console build externally (`VICTORY_GAME_DIR`).
> Run `cargo run --locked -p xtask -- policy` before committing to verify repository hygiene.

---

## Key Improvements Merged into `potato-recomp`

1. **DLSS Super Resolution + AMD FSR 3 Frame Generation (`streamline/`, `fidelityfx.rs`, `native_1440p.rs`)**
   - Integrates NVIDIA Streamline (`VICTORY_DLSS=1`, `VICTORY_DLSS_MODE=performance`, `VICTORY_STREAMLINE_PRESENT=1`) alongside AMD FidelityFX FSR 3 Frame Generation (`VICTORY_FSR_FRAMEGEN=1`) for GPUs without DLSS-G hardware (such as RTX 20xx/30xx Laptops and GTX 16xx/RDNA cards).
   - Supports external SDK auto-detection (`VICTORY_STREAMLINE_DIR` in `nvidia-sdk\Streamline\bin\x64` via [`Get-NVIDIA-DLSS.cmd`](Get-NVIDIA-DLSS.cmd) and `VICTORY_FIDELITYFX_DIR` in `fidelityfx`) as well as non-DLSS fallback scaling (`VICTORY_RENDER_SCALE=0.5`, `VICTORY_OWN_UPSCALER=1`).
2. **4 GB VRAM Face, Phone UI & Crisp Texture Residency (`texture.rs`, `resource.rs`, `host.rs`, `pool.rs`)**
   - **Phone & Skin-Relook Fix (`VICTORY_ZERO_RELOOK_FRAMES=2`):** Retries partially mapped zero-read textures within 2 frames so the smartphone display and character skin/faces do not get stuck corrupted or missing.
   - **Tuned 4 GB VRAM Headroom (`Play-Potato-4GB.cmd`):** Keeps `VICTORY_CARD_BUFFERS_MB=448`, `VICTORY_POOL_MAX_KB=256`, `VICTORY_POOL_BLOCK_MB=4`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB=900`, `VICTORY_TEXTURE_ROOM_PERCENT=88`, `VICTORY_TEXTURE_KEEP_FREE_MB=320`, `VICTORY_TEXTURE_MAX_DIM=512`, `VICTORY_TEXTURE_MAX_DIM_AUX=256`, `VICTORY_TEXTURE_DROP_MIPS=2`, and `VICTORY_SHOW_NEW_LATER=0` inside `~3.19–3.22 / 3.37 GiB` DXGI local budget so world, clothing, phone, and character head textures remain crisp without triggering VRAM eviction.
   - Prevents blocky/missing head & NaN corruption by disabling unsafe cross-draw batching/coalescing overrides (`VICTORY_DESC_CROSS_DRAW_BATCH=0`, `VICTORY_EXEC_COALESCE=0`, `VICTORY_SAMPLER_ORDER=0`, `VICTORY_DLSS_REACTIVE=0`).
3. **16 GB RAM / WDDM `SHARED` OOM Protection & Long-Session Stability (`residency.rs`, `descriptor.rs`, `shadow.rs`)**
   - Tracks WDDM `SHARED` GPU memory pressure alongside OS commit (`VICTORY_SEND_SPARE_MB=32`, `VICTORY_WINDOW_KB=512`, `VICTORY_WINDOW_TAILS=1`, `VICTORY_WINDOW_IDLE_MS=2000`, `VICTORY_SNAPSHOT_POOL_MB=128`, `VICTORY_EXACT_TRIM=1`, `VICTORY_DSTORAGE_RAM_ACCOUNTING=1`) and retries `E_OUTOFMEMORY` (`0x8007000E`) allocations after trimming pools.
   - **Placed Descriptor Normalization (`VICTORY_PLACED_NORMAL`, `descriptor.rs`):** Zeroes ABI padding before view-shape deduplication to prevent multi-million-shape RAM leaks on 16 GB systems.
   - **8 GB RAM Emergency Profile:** Run `Play-Potato-4GB.cmd 8gb` (with a 32–40 GB SSD pagefile) for `VICTORY_DYNAMIC_SLOTS=262144` and tightened staging/buffer caps (`VICTORY_CARD_BUFFERS_MB=128`).
4. **CPU Submission, Shader Lowering & Phone-Safe / Face-Safe RT-Off Skips (`list/thin.rs`, `host/rec.rs`, `pipeline.rs`, `opt.rs`, `ambient.rs`)**
   - Parallel command-list translation (`VICTORY_THIN=1`, `VICTORY_THIN_THREADS=6`, `VICTORY_WIDE_THREADS=4`, `VICTORY_VIEW_THREADS=6`, `VICTORY_JOIN_PARTS=1`), D3D12 barrier batching (`VICTORY_JOIN_BARRIERS=1`), Renderer Port 1 (`VICTORY_PORT_CONSTANTS=1`), and runtime F2/F3 telemetry panel (`VICTORY_PANEL=1`).
   - Safe 47-hash `VICTORY_SKIP_PIPELINES` list (decal defrag, heat haze, 41 `bvh_skinning` hashes, and 4 RT probe passes — preserving `Skinning`, `Hair`, `Denoise`, `ScreenProbes`, `IrradianceCache`, `Cloud`, `Volum`, `Fog`, and `UI`). Also supports `@<filepath>` lists inside `VICTORY_SKIP_PIPELINES` in Release builds.
   - Balanced No-RT ambient (`VICTORY_AMBIENT=1.15`, `VICTORY_AMBIENT_FLOOR=0.14`, `VICTORY_AMBIENT_ONCE=1`, `VICTORY_AMBIENT_SHADE=0.65,0.55`, `VICTORY_SHADOW_LIFT=0`) so shadowed decks/interiors stay readable without washing out skies or breaking phone exposure.

---

## Requirements

- **OS:** Windows 10 (2004+) or Windows 11 x64 (`D3D12Core.dll` Agility SDK 1.614+ beside `victory.exe` recommended on Win10 22H2 to avoid root signature flag `c00` errors)
- **CPU:** x86-64 with AVX2 support
- **GPU:** Direct3D 12 GPU with **hardware Mesh Shaders (`ms_6_6`)**:
  - **Supported:** NVIDIA GTX 16xx / RTX 20xx / 30xx / 40xx / 50xx, AMD RX 6000 / 7000 / 9000, Intel Arc
  - **Not supported:** GTX 10xx or older, RX 400/500, RX 5000, Vega / legacy integrated GPUs
- **Memory:** 16 GB RAM + SSD pagefile recommended (`8gb` launcher mode available for 8 GB RAM + 32–40 GB SSD pagefile)
- **Toolchain:** Pinned Rust toolchain ([`rust-toolchain.toml`](rust-toolchain.toml)) + MSVC C++ Build Tools & Windows SDK

---

## Quick Start

### 1. Build

```powershell
cargo build --locked --release -p victory
```

Optional diagnostics binary (adds frame capture/replay at runtime CPU overhead; use `--release` for normal play):

```powershell
cargo build --locked --profile diag -p victory --features diagnostics
```

### 2. Optional DLSS / FSR 3 SDKs

Run [`Get-NVIDIA-DLSS.cmd`](Get-NVIDIA-DLSS.cmd) (and keep `fidelityfx\` populated with AMD FidelityFX DLLs if desired). [`Play-Potato-4GB.cmd`](Play-Potato-4GB.cmd) auto-detects `nvidia-sdk\Streamline\bin\x64` and `fidelityfx\` when present, and falls back to `VICTORY_RENDER_SCALE=0.5` (`VICTORY_OWN_UPSCALER=1`) if absent.

### 3. Configure & Launch (`4 GB` VRAM / Series S Profile)

Copy [`victory.example.toml`](victory.example.toml) to git-ignored `victory.toml` with your external `game_dir`, or set `VICTORY_GAME_DIR`, then launch [`Play-Potato-4GB.cmd`](Play-Potato-4GB.cmd) (or [`Play-4GB-VRAM.cmd`](Play-4GB-VRAM.cmd)):

```powershell
$env:VICTORY_GAME_DIR = 'D:\Games\MyDump'
.\Play-Potato-4GB.cmd
# Or for 8 GB RAM + 32-40 GB SSD pagefile:
.\Play-Potato-4GB.cmd 8gb
```

First launch translates shaders into `%LOCALAPPDATA%\VIctory\cache-pareto` (or precompile ahead of time):

```powershell
.\target\release\victory.exe shaders "$env:VICTORY_GAME_DIR"
```

Useful CLI subcommands (`target\release\victory.exe --help`):

- `victory config` — show and validate resolved `victory.toml` paths
- `victory upscaler-check --device --present --output 1920x1080` — test Streamline DLSS / FSR 3 FrameGen standalone
- `victory shaders <game-dir>` — pre-translate shaders
- `victory warm` — pre-compile D3D12 PSOs recorded via `VICTORY_PIPELINE_BOOK=1`
- `victory run <exe> --console series-s --execute` — run the title directly

---

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| **Missing head/face (only eyes, teeth & cap) or corrupted/evicted textures** | VRAM exceeded local DXGI budget (`>= 3.3 GiB`) or aggressive mip drops / batch flags evicted skin & streamed textures. | Use the [`Play-Potato-4GB.cmd`](Play-Potato-4GB.cmd) defaults (`VICTORY_CARD_BUFFERS_MB=448`, `VICTORY_POOL_MAX_KB=256`, `VICTORY_TEXTURE_MAX_DIM=512`, `VICTORY_TEXTURE_DROP_MIPS=2`, `VICTORY_ZERO_RELOOK_FRAMES=2`, `VICTORY_DESC_CROSS_DRAW_BATCH=0`). |
| **Only eyes & mouth render for everyone** | GPU lacks Mesh Shaders (`ms_6_6`), laptop picked iGPU, outdated drivers, or cold shader cache still compiling. | Confirm Mesh Shader GPU, set High Performance GPU in Windows Graphics Settings, update drivers, and wait/precompile shaders. |
| **White/black blocks or washed-out sky** | Skipping `CS_Bloom`, `Water`, `ScreenProbes`, `Cloud`, or `Volum`/`Fog` passes leaves uninitialized HDR buffers. | Keep the safe 47-hash `VICTORY_SKIP_PIPELINES` list in [`Play-Potato-4GB.cmd`](Play-Potato-4GB.cmd). |
| **Crash with `0x8007000E` (`E_OUTOFMEMORY`)** | Insufficient RAM + pagefile commit during scene loads. | Enable a 32–40 GB SSD pagefile, close background apps, or run `Play-Potato-4GB.cmd 8gb`. |
| **Startup crash on Windows 10 22H2 (`0x80070057`)** | System32 `D3D12Core.dll` too old for SM 6.6 directly-indexed heaps. | Place x64 `D3D12Core.dll` from [`Microsoft.Direct3D.D3D12` 1.620.2](https://www.nuget.org/packages/Microsoft.Direct3D.D3D12/1.620.2) (or 1.614+) in `target\release\D3D12\D3D12Core.dll`. |

---

## Verified Local Benchmarks & Checks

**Test Hardware:** `AMD Ryzen 7 5800H`, `NVIDIA GeForce RTX 3050 Laptop GPU` (`4,096 MiB` physical VRAM, `3,370 MB` DXGI local budget, `7,212 MB` shared memory), `16 GB` RAM, Windows 11, `--console series-s`.

- **Clean Release Run (`Play-4GB-VRAM.cmd` parity preset, `1920x1080` DLSS Performance + FSR 3 FrameGen, `180s`):**
  - `0` crashes, steady VRAM at **`3,187–3,214 / 3,370 MB`**, `40,304` textures (`1,347 MB`) uploaded cleanly.
  - Visually verified (`diag_tex_fix5`): crisp sky, foliage, tiki bar, barrels, clothing, phone UI, and full Jason head/face/beard.
  - **`7` base FPS (`13–15` FSR 3 FrameGen FPS, `136.7–149.2 ms/frame`)** in dense outdoor areas (`33` base / `65` FrameGen in transitions).
  - *(Note: An extreme visual-sacrifice test at `720p` DLSS Ultra Performance + `5,413` skipped hashes reached `10–11` base / `19–22` FrameGen FPS outdoors due to the `~80 ms` RTX 3050 GPU floor, but caused severe block/haze visual corruption and was excluded from default presets.)*

---

## Credits & Upstream Acknowledgments

`potato-recomp` builds on upstream and community work across the VIctory ecosystem (GPL-3.0-or-later; [`LICENSE`](LICENSE)):

- [`Marvisak/VIctory`](https://github.com/Marvisak/VIctory) — core loader, PE/format decoders, HLE runtime, D3D12 backend, and shader recompiler
- [`vix0e0e/VIctory-LITE`](https://github.com/vix0e0e/VIctory-LITE) — 4 GB VRAM / 16 GB RAM residency stack, WDDM `SHARED` guard, placed descriptor normalization, barrier batching, F2/F3 panel, and safe RT-off presets
- [`codec-d/cool_fox`](https://github.com/codec-d/cool_fox), [`avatarmanz/VIctory-7900XTX`](https://github.com/avatarmanz/VIctory-7900XTX), [`Belobug/VIctory-Belobug-AMD`](https://github.com/Belobug/VIctory-Belobug-AMD), [`fxceless/victory-fork`](https://github.com/fxceless/victory-fork), [`crossducking/RAZDA4A-XEN`](https://github.com/crossducking/RAZDA4A-XEN), [`trustno1-coder/VIctory-NVIDIA`](https://github.com/trustno1-coder/VIctory-NVIDIA), [`Dathinel/victory-4gb`](https://github.com/Dathinel/victory-4gb), and [`DexNom/VIctory`](https://github.com/DexNom/VIctory) — upstream ports, DLSS/Streamline & FSR 3 FrameGen integration, descriptor copy hooks, Wave32/DXIL compiler fixes, and 4 GB compute skip hashes.
