@echo off
setlocal EnableExtensions DisableDelayedExpansion
title potato-recomp - 4 GB VRAM Launcher

REM potato-recomp: 4 GB VRAM + No-RT performance launcher (Series S profile)
REM Configure victory.toml or set VICTORY_GAME_DIR (external console build folder) and optionally VICTORY_GAME_EXE.

set "_PASS_ARGS="
if /i "%~1"=="8gb" (
  echo [potato-recomp] 8 GB RAM ultra-low memory profile active.
  if not defined VICTORY_DYNAMIC_SLOTS set "VICTORY_DYNAMIC_SLOTS=262144"
  if not defined VICTORY_TEXTURE_STAGE_MB set "VICTORY_TEXTURE_STAGE_MB=32"
  if not defined VICTORY_CARD_BUFFERS_MB set "VICTORY_CARD_BUFFERS_MB=128"
  if not defined VICTORY_WINDOW_IDLE_MS set "VICTORY_WINDOW_IDLE_MS=1500"
  if not defined VICTORY_SEND_SPARE_MB set "VICTORY_SEND_SPARE_MB=16"
  shift
  goto :collect_args
)
set "_PASS_ARGS=%*"
goto :after_args

:collect_args
if "%~1"=="" goto :after_args
set "_PASS_ARGS=%_PASS_ARGS% %1"
shift
goto :collect_args

:after_args
if not defined VICTORY_LOG_FILE set "VICTORY_LOG_FILE=%LOCALAPPDATA%\VIctory\potato_series_s.log"
if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=error"

if not exist "%~dp0victory.toml" (
  if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-pareto"
  if not defined VICTORY_DATA_DIR set "VICTORY_DATA_DIR=%LOCALAPPDATA%\VIctory\data"
)
if defined VICTORY_CACHE_DIR if not exist "%VICTORY_CACHE_DIR%" mkdir "%VICTORY_CACHE_DIR%" >nul 2>&1
if defined VICTORY_DATA_DIR if not exist "%VICTORY_DATA_DIR%" mkdir "%VICTORY_DATA_DIR%" >nul 2>&1
for %%L in ("%VICTORY_LOG_FILE%") do if not exist "%%~dpL" mkdir "%%~dpL" >nul 2>&1

if not defined VICTORY_GAME_DIR if exist "%~dp0victory.toml" (
  for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%~dp0victory.toml") do (
    for /f "tokens=1" %%K in ("%%A") do if /i "%%K"=="game_dir" (
      for /f "tokens=*" %%W in ("%%~B") do (
        setlocal EnableDelayedExpansion
        set "_V=%%~W"
        set "_V=!_V:'=!"
        for /f "delims=" %%X in ("!_V!") do (
          endlocal
          set "VICTORY_GAME_DIR=%%X"
        )
      )
    )
  )
)

set "saved_cfg=%~dp0.victory-game-dir.txt"
if not defined VICTORY_GAME_DIR if exist "%saved_cfg%" (
  set /p "VICTORY_GAME_DIR="<"%saved_cfg%"
)
if defined VICTORY_GAME_DIR call :clean_game_dir
if not defined VICTORY_GAME_DIR call :autodetect_game_dir

:ask_game_dir
if defined VICTORY_GAME_DIR if exist "%VICTORY_GAME_DIR%\*.exe" goto :have_game_dir
echo.
echo [potato-recomp] No game folder configured yet (or VICTORY_GAME_DIR is missing).
echo Paste your external console game folder path ^(contains game_scarlett_master.exe^) and press Enter.
echo Example: D:\Games\GTA6
echo.
set "user_dir="
set /p "user_dir=Game folder path: "
if not defined user_dir (
  echo Cancelled.
  exit /b 1
)
set "VICTORY_GAME_DIR=%user_dir%"
call :clean_game_dir
if not exist "%VICTORY_GAME_DIR%\*.exe" (
  echo.
  echo [ERROR] Could not find an executable inside:
  echo   "%VICTORY_GAME_DIR%"
  echo Please check the folder path and try again.
  set "VICTORY_GAME_DIR="
  goto :ask_game_dir
)
>"%saved_cfg%" echo %VICTORY_GAME_DIR%

:have_game_dir
if not defined VICTORY_GAME_EXE (
  if exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
    set "VICTORY_GAME_EXE=game_scarlett_master.exe"
  ) else (
    for %%F in ("%VICTORY_GAME_DIR%\*.exe") do if not defined VICTORY_GAME_EXE set "VICTORY_GAME_EXE=%%~nxF"
  )
)
if not defined VICTORY_GAME_EXE (
  echo [ERROR] No .exe found in "%VICTORY_GAME_DIR%". Set VICTORY_GAME_EXE explicitly. 1>&2
  exit /b 1
)
if not exist "%VICTORY_GAME_DIR%\%VICTORY_GAME_EXE%" (
  echo [ERROR] Executable not found: "%VICTORY_GAME_DIR%\%VICTORY_GAME_EXE%" 1>&2
  exit /b 1
)

if not defined VICTORY_RUNNER (
  if exist "%~dp0target\release\victory.exe" (
    set "VICTORY_RUNNER=%~dp0target\release\victory.exe"
  ) else if exist "%~dp0victory.exe" (
    set "VICTORY_RUNNER=%~dp0victory.exe"
  ) else if defined CARGO_TARGET_DIR (
    if exist "%CARGO_TARGET_DIR%\release\victory.exe" set "VICTORY_RUNNER=%CARGO_TARGET_DIR%\release\victory.exe"
  )
)

if not defined VICTORY_RUNNER goto :missing_runner
if not exist "%VICTORY_RUNNER%" goto :missing_runner
goto :have_runner

:missing_runner
echo.
echo [potato-recomp] Built binary not found at "%~dp0target\release\victory.exe".
where cargo >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Rust cargo was not found in PATH. 1>&2
  echo Install Rust + MSVC C++ Build Tools, then run: cargo build --locked --release -p victory 1>&2
  exit /b 2
)
echo [potato-recomp] Building victory.exe automatically with: cargo build --locked --release -p victory
pushd "%~dp0"
cargo build --locked --release -p victory
set "build_rc=%errorlevel%"
popd
if not "%build_rc%"=="0" (
  echo [ERROR] Build failed with exit code %build_rc%. 1>&2
  exit /b %build_rc%
)
set "VICTORY_RUNNER=%~dp0target\release\victory.exe"
if not exist "%VICTORY_RUNNER%" (
  echo [ERROR] Build finished but victory.exe was not found at "%VICTORY_RUNNER%". 1>&2
  exit /b 2
)

:have_runner
echo [potato-recomp] Game: "%VICTORY_GAME_DIR%\%VICTORY_GAME_EXE%"
if defined VICTORY_CACHE_DIR (
  echo [potato-recomp] Shader cache: "%VICTORY_CACHE_DIR%"
) else (
  echo [potato-recomp] Shader cache: ^(from victory.toml^)
)

rem --- Display, DLSS Upscaling & FSR 3 Frame Generation ---
rem 1920x1080 display with DLSS Performance (960x540 -> 1080p) + FSR 3 FrameGen (verified crisp face, phone & world inside ~3.2 GiB VRAM).
if not defined VICTORY_DISPLAY_MODE set "VICTORY_DISPLAY_MODE=1920x1080"
if not defined VICTORY_STREAMLINE_DIR if exist "%~dp0nvidia-sdk\Streamline\bin\x64\sl.interposer.dll" set "VICTORY_STREAMLINE_DIR=%~dp0nvidia-sdk\Streamline\bin\x64"
if not defined VICTORY_FIDELITYFX_DIR if exist "%~dp0fidelityfx\amd_fidelityfx_loader_dx12.dll" set "VICTORY_FIDELITYFX_DIR=%~dp0fidelityfx"
if not defined VICTORY_DLSS set "VICTORY_DLSS=1"
if not defined VICTORY_DLSS_MODE set "VICTORY_DLSS_MODE=performance"
if not defined VICTORY_DLSS_PRESET set "VICTORY_DLSS_PRESET=default"
if not defined VICTORY_DLSS_REACTIVE set "VICTORY_DLSS_REACTIVE=0"
if not defined VICTORY_STREAMLINE_PRESENT set "VICTORY_STREAMLINE_PRESENT=1"
if not defined VICTORY_FSR_FRAMEGEN set "VICTORY_FSR_FRAMEGEN=1"
if "%VICTORY_DLSS%"=="1" (
  set "VICTORY_OWN_UPSCALER=0"
) else (
  if not defined VICTORY_RENDER_SCALE set "VICTORY_RENDER_SCALE=0.5"
  if not defined VICTORY_OWN_UPSCALER set "VICTORY_OWN_UPSCALER=1"
)

rem --- 4 GB VRAM & 16 GB RAM Budget / Fragmentation Control ---
if not defined VICTORY_TEXTURE_MAX_DIM set "VICTORY_TEXTURE_MAX_DIM=512"
if not defined VICTORY_TEXTURE_MAX_DIM_AUX set "VICTORY_TEXTURE_MAX_DIM_AUX=256"
if not defined VICTORY_TEXTURE_DROP_MIPS set "VICTORY_TEXTURE_DROP_MIPS=2"
if not defined VICTORY_TEXTURE_PRESSURE_CAP set "VICTORY_TEXTURE_PRESSURE_CAP=1"
if not defined VICTORY_TEXTURE_ROOM_PERCENT set "VICTORY_TEXTURE_ROOM_PERCENT=88"
if not defined VICTORY_TEXTURE_KEEP_FREE_MB set "VICTORY_TEXTURE_KEEP_FREE_MB=320"
if not defined VICTORY_CARD_ROOM_FOR_TARGETS_MB set "VICTORY_CARD_ROOM_FOR_TARGETS_MB=900"
rem Fit 448 MB card buffers + 256 KB pool max + render targets + DLSS/FSR3 cleanly inside ~3.3 GiB DXGI budget (leaving room for sharp textures & faces)
if not defined VICTORY_CARD_BUFFERS_MB set "VICTORY_CARD_BUFFERS_MB=448"
if not defined VICTORY_CARD_BUFFERS_MIN_KB set "VICTORY_CARD_BUFFERS_MIN_KB=0"
if not defined VICTORY_CARD_BUFFERS_MIN_MB set "VICTORY_CARD_BUFFERS_MIN_MB=1"
if not defined VICTORY_CARD_WINDOWS_MB set "VICTORY_CARD_WINDOWS_MB=0"
if not defined VICTORY_MEMORY_CARD_MB set "VICTORY_MEMORY_CARD_MB=0"
if not defined VICTORY_WINDOW_KB set "VICTORY_WINDOW_KB=512"
if not defined VICTORY_WINDOW_TAILS set "VICTORY_WINDOW_TAILS=1"
if not defined VICTORY_WINDOW_IDLE_MS set "VICTORY_WINDOW_IDLE_MS=2000"
if not defined VICTORY_SEND_SPARE_MB set "VICTORY_SEND_SPARE_MB=32"
if not defined VICTORY_POOL_BLOCK_MB set "VICTORY_POOL_BLOCK_MB=4"
if not defined VICTORY_POOL_MAX_KB set "VICTORY_POOL_MAX_KB=256"
if not defined VICTORY_POOL_PACK set "VICTORY_POOL_PACK=1"
if not defined VICTORY_TARGET_SWEEP set "VICTORY_TARGET_SWEEP=1"
if not defined VICTORY_LIBRARY_IDLE_MS set "VICTORY_LIBRARY_IDLE_MS=120000"
if not defined VICTORY_SNAPSHOT_POOL_MB set "VICTORY_SNAPSHOT_POOL_MB=128"
if not defined VICTORY_EXACT_TRIM set "VICTORY_EXACT_TRIM=1"
if not defined VICTORY_DSTORAGE_RAM_ACCOUNTING set "VICTORY_DSTORAGE_RAM_ACCOUNTING=1"
if not defined VICTORY_SCRATCH_SPARE_MB set "VICTORY_SCRATCH_SPARE_MB=16"
if not defined VICTORY_POOL_IDLE_BLOCKS set "VICTORY_POOL_IDLE_BLOCKS=1"
if not defined VICTORY_STAGING_SPARES set "VICTORY_STAGING_SPARES=1"
if not defined VICTORY_STAGING_PACK set "VICTORY_STAGING_PACK=1"
if not defined VICTORY_TILE_IDLE_RELEASE set "VICTORY_TILE_IDLE_RELEASE=1"
if not defined VICTORY_KEEP_FREED set "VICTORY_KEEP_FREED=0"
if not defined VICTORY_BURY_LAG set "VICTORY_BURY_LAG=2"
if not defined VICTORY_RIPE_BLOCKS set "VICTORY_RIPE_BLOCKS=0"

rem --- Fast Scene & Texture Streaming ---
if not defined VICTORY_TEXTURE_STAGE_MB set "VICTORY_TEXTURE_STAGE_MB=64"
if not defined VICTORY_TEXTURE_STAGE_MS set "VICTORY_TEXTURE_STAGE_MS=450"
if not defined VICTORY_EARLY_TEXTURES_MS set "VICTORY_EARLY_TEXTURES_MS=100"
if not defined VICTORY_MAP_THREADS set "VICTORY_MAP_THREADS=auto"
if not defined VICTORY_UPLOAD_AHEAD set "VICTORY_UPLOAD_AHEAD=1"
if not defined VICTORY_SHOW_AFTER set "VICTORY_SHOW_AFTER=1"
if not defined VICTORY_SHOW_NEW_LATER set "VICTORY_SHOW_NEW_LATER=0"
if not defined VICTORY_LEVELS_ON_DEMAND set "VICTORY_LEVELS_ON_DEMAND=0"
if not defined VICTORY_TEXTURE_NO_WAIT set "VICTORY_TEXTURE_NO_WAIT=1"
if not defined VICTORY_TEXTURE_BACK set "VICTORY_TEXTURE_BACK=1"
if not defined VICTORY_ZERO_RELOOK_FRAMES set "VICTORY_ZERO_RELOOK_FRAMES=2"

rem --- Pipeline, Submission & Non-RT GPU Stability ---
if not defined VICTORY_FRAME_INTERVAL_MS set "VICTORY_FRAME_INTERVAL_MS=0"
if not defined VICTORY_NO_WATCHDOG set "VICTORY_NO_WATCHDOG=1"
if not defined VICTORY_BVH_MISS set "VICTORY_BVH_MISS=1"
if not defined VICTORY_PIPELINE_WAIT_MS set "VICTORY_PIPELINE_WAIT_MS=100"
if not defined VICTORY_SCREEN_WAIT_MS set "VICTORY_SCREEN_WAIT_MS=250"
if not defined VICTORY_PIPELINE_WORKERS set "VICTORY_PIPELINE_WORKERS=4"
if not defined VICTORY_PIPELINE_LOWEST set "VICTORY_PIPELINE_LOWEST=0"
if not defined VICTORY_DYNAMIC_SLOTS set "VICTORY_DYNAMIC_SLOTS=524288"
if not defined VICTORY_RELAY set "VICTORY_RELAY=2"
if not defined VICTORY_CARD_STEPS set "VICTORY_CARD_STEPS=2"
if not defined VICTORY_WIDE_BACK set "VICTORY_WIDE_BACK=1"
if not defined VICTORY_CARD_REHASH_RUNS set "VICTORY_CARD_REHASH_RUNS=1"
if not defined VICTORY_JOIN_COPIES set "VICTORY_JOIN_COPIES=1"
if not defined VICTORY_JOIN_BARRIERS set "VICTORY_JOIN_BARRIERS=1"
if not defined VICTORY_INDIRECT_WINDOW set "VICTORY_INDIRECT_WINDOW=1"
if not defined VICTORY_RELAY_COPY set "VICTORY_RELAY_COPY=1"
if not defined VICTORY_INDIRECT_BATCH set "VICTORY_INDIRECT_BATCH=2"
if not defined VICTORY_CARD_AWAKE set "VICTORY_CARD_AWAKE=1"
if not defined VICTORY_MAX_ANISO set "VICTORY_MAX_ANISO=4"
if not defined VICTORY_WC_NO_BACK set "VICTORY_WC_NO_BACK=1"
if not defined VICTORY_WC_NO_BACK_MIN_KB set "VICTORY_WC_NO_BACK_MIN_KB=1024"
if not defined VICTORY_THIN set "VICTORY_THIN=1"
if not defined VICTORY_THIN_THREADS set "VICTORY_THIN_THREADS=6"
if not defined VICTORY_WIDE_THREADS set "VICTORY_WIDE_THREADS=4"
if not defined VICTORY_VIEW_THREADS set "VICTORY_VIEW_THREADS=6"
if not defined VICTORY_JOIN_PARTS set "VICTORY_JOIN_PARTS=1"
if not defined VICTORY_PAINTED_EVERY set "VICTORY_PAINTED_EVERY=0"
if not defined VICTORY_MAP_ONCE set "VICTORY_MAP_ONCE=1"
if not defined VICTORY_WIDE_MERGE set "VICTORY_WIDE_MERGE=1"
if not defined VICTORY_INPLACE_CONSTANTS set "VICTORY_INPLACE_CONSTANTS=0"
if not defined VICTORY_DESC_CROSS_DRAW_BATCH set "VICTORY_DESC_CROSS_DRAW_BATCH=0"
if not defined VICTORY_EXEC_COALESCE set "VICTORY_EXEC_COALESCE=0"
if not defined VICTORY_SHAPE_CACHE set "VICTORY_SHAPE_CACHE=1"
if not defined VICTORY_SAMPLER_ORDER set "VICTORY_SAMPLER_ORDER=0"
if not defined VICTORY_PORT_CONSTANTS set "VICTORY_PORT_CONSTANTS=1"
if not defined VICTORY_PORT_CONSTANTS_ORDER_ALONE set "VICTORY_PORT_CONSTANTS_ORDER_ALONE=0"
if not defined VICTORY_KBM_GTA set "VICTORY_KBM_GTA=1"
if not defined VICTORY_HELPER_PRIORITY set "VICTORY_HELPER_PRIORITY=1"
if not defined VICTORY_RAW_VIEW_CLAMP set "VICTORY_RAW_VIEW_CLAMP=1"
if not defined VICTORY_PANEL set "VICTORY_PANEL=1"
if not defined VICTORY_VRAM_STATS set "VICTORY_VRAM_STATS=0"
rem Phone-safe + face-safe RT-off compute skips (47 hashes: GatherRaymarchedLocalLights, TraceShadowRays, RaytraceShadows, GenerateShadowMasks_Raytraced, DefragHeap, HeatHaze, CSTz; preserves Skinning, Hair, Denoise, ScreenProbes, IrradianceCache)
if not defined VICTORY_SKIP_PIPELINES set "VICTORY_SKIP_PIPELINES=002e93a6cc2aa355,02384a60fda6f2d0,06796b9a23b4a7b1,07c93bfb77fecebb,0873f80dd84a3c5c,0d6e8ac93ccea91b,0e64f14fae060d04,12b0005a30bc18a9,13f18b271bfdaca6,1ac5f63486c4698b,20ab5ea44cad8dca,2d1a812e23c2b70f,2dc1a06791036e46,4a88a9732b2f30c4,4c97c2ac777ebc3c,4c9cd93d98b9347f,4e816e1ef600ddcf,4fed4bf6248dbea2,51ada146938b49a2,542917a7b1af4dcd,559d9f0184e15fe3,5b919f378a79b1a1,5e197ce95da2d6ad,6697dff15287e544,731a39171b568298,7398df71d31fc190,782e8e19cfa21ce1,7a071f906f98311b,8d0899ce5fcf72a7,95233550c259a69e,962a7cfc5520cf4f,96ccb14ef981fd85,9c15f00bc28065f6,a9983f75e1e974a1,ab8bd5a9904baf76,b461734931c923ed,b53dd5baea7ac7da,b90ad53ea8b086b0,c5c4a7e31b5aa399,d1934235b4c1a802,dafaedf3b3cf3c09,dbdbf36298727135,e510f34f4e2abadb,e6ac855a4cddb16d,e71c92f2a86c8760,eb9a057a81d18c42,fb251bdc3c450bd3"

rem --- Non-RT Lighting / Fast Performance Defaults ---
if not defined VICTORY_AMBIENT set "VICTORY_AMBIENT=1.15"
if not defined VICTORY_AMBIENT_FLOOR set "VICTORY_AMBIENT_FLOOR=0.14"
if not defined VICTORY_AMBIENT_ONCE set "VICTORY_AMBIENT_ONCE=1"
if not defined VICTORY_AMBIENT_SHADE set "VICTORY_AMBIENT_SHADE=0.65,0.55"
if not defined VICTORY_AMBIENT_AIR set "VICTORY_AMBIENT_AIR=0"
if not defined VICTORY_AMBIENT_MOST set "VICTORY_AMBIENT_MOST=3"
if not defined VICTORY_AMBIENT_SPECULAR set "VICTORY_AMBIENT_SPECULAR=0"
if not defined VICTORY_SHADOW_LIFT set "VICTORY_SHADOW_LIFT=0"
if not defined VICTORY_SHARPEN set "VICTORY_SHARPEN=0"

if "%VICTORY_UNATTENDED%"=="1" if not defined VICTORY_KEYS set "VICTORY_KEYS=18:Enter,25:Enter,32:Enter,45:Enter"

echo [potato-recomp] Launching "%VICTORY_RUNNER%" ...
"%VICTORY_RUNNER%" run "%VICTORY_GAME_DIR%\%VICTORY_GAME_EXE%" --console series-s --execute %_PASS_ARGS%
set "run_rc=%errorlevel%"
if not "%run_rc%"=="0" (
  echo.
  echo [potato-recomp] Exited with code %run_rc%.
)
exit /b %run_rc%

:clean_game_dir
set "VICTORY_GAME_DIR=%VICTORY_GAME_DIR:"=%"
:trim_loop
if not defined VICTORY_GAME_DIR goto :eof
if "%VICTORY_GAME_DIR:~-1%"==" " (
  set "VICTORY_GAME_DIR=%VICTORY_GAME_DIR:~0,-1%"
  goto :trim_loop
)
if "%VICTORY_GAME_DIR:~-1%"=="\" (
  set "VICTORY_GAME_DIR=%VICTORY_GAME_DIR:~0,-1%"
  goto :trim_loop
)
goto :eof

:autodetect_game_dir
for %%D in (
  "%~dp0..\*"
  "%~dp0..\GTA6*"
  "%~dp0..\GTA6-Game\GTA6*"
) do (
  if exist "%%~fD\game_scarlett_master.exe" (
    set "VICTORY_GAME_DIR=%%~fD"
    goto :eof
  )
)
goto :eof
