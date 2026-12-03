# Runs the title unattended through a variant matrix, repeats each variant, and ranks them by
# median world fps. Every run is killed and summarised; results survive a late failure in CSV.
#
#   PowerShell -NoProfile -ExecutionPolicy Bypass -File scripts\overnight-test.ps1
#   ... -Minutes 8 -Repeats 3 -Variants best,textures1536,textures512
#
# A run counts only if it reached the world (frames with draws>=1000); its figure is the median
# of the last 25 world frames, so the load spike and the first frames after entering do not win.
param(
    [int]$Minutes = 8,
    [int]$Repeats = 2,
    [string[]]$Variants = @('best', 'textures1536', 'textures512', 'no-dlss', 'card-steps1', 'thin-threads'),
    [string]$Out = 'D:\gtaaa\coolfox-data\overnight'
)

$ErrorActionPreference = 'Stop'
# From a native shell (`bash -c 'powershell ... -Variants a,b,c'`) the list arrives as one
# string; split it so both calling styles work.
$Variants = @($Variants | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$repo = Split-Path -Parent $PSScriptRoot
$launcher = Join-Path $repo 'Play-Potato-4GB.cmd'
$seed = @{ VICTORY_TEXTURE_BUDGET_MB = '1024'; VICTORY_CARD_BUFFERS_MB = '256' }

# Only the settings that differ from Play-Potato-4GB.cmd's own defaults.
$matrix = @{
    'best'          = @{}
    'textures512'   = @{ VICTORY_TEXTURE_BUDGET_MB = '512' }
    'textures1536'  = @{ VICTORY_TEXTURE_BUDGET_MB = '1536' }
    'textures2048'  = @{ VICTORY_TEXTURE_BUDGET_MB = '2048' }
    'no-dlss'       = @{ VICTORY_DLSS = '0'; VICTORY_UPSCALER = '6' }
    'card-steps1'   = @{ VICTORY_CARD_STEPS = '1' }
    'card-steps2'   = @{ VICTORY_CARD_STEPS = '2' }
    'thin-threads'  = @{ VICTORY_THIN_THREADS = '16' }
    'wait-100'      = @{ VICTORY_PIPELINE_WAIT_MS = '100' }
}

$csv = Join-Path $Out 'results.csv'
if (-not (Test-Path $csv)) {
    'time,variant,run,fps,ms,gpu_ms,cpu_ms,back_ms,own_mb,samples,free_ram_mb' | Set-Content $csv
}

function Free-Mb { [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024) }

function Median([double[]]$values) {
    if ($values.Count -eq 0) { return $null }
    $sorted = @($values | Sort-Object)
    $mid = [int][math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) { return $sorted[$mid] }
    return ($sorted[$mid - 1] + $sorted[$mid]) / 2
}

# Kill by name, not by the cmd PID: the launcher starts its own cmd, and taskkill on the
# wrapper PID alone left victory.exe holding 4-7 GB (and the next run starved).
function Stop-Game {
    & (Join-Path $PSScriptRoot 'stop-game.ps1') -Wrappers 2>&1 | Out-Null
    for ($i = 0; $i -lt 20 -and @(Get-Process victory -ErrorAction SilentlyContinue).Count; $i++) {
        Start-Sleep -Seconds 1
    }
}

function Run-Variant([string]$name, [int]$run) {
    $settings = $seed.Clone()
    foreach ($k in $matrix[$name].Keys) { $settings[$k] = $matrix[$name][$k] }

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $log = Join-Path $Out "run-$name-$run-$stamp.log"
    "=== $name run $run/$Repeats  ($Minutes min)  log: $log"

    foreach ($entry in @(Get-ChildItem Env:VICTORY_*)) {
        if ($entry.Name -notin @('VICTORY_GAME_DIR', 'VICTORY_CACHE_DIR', 'VICTORY_DATA_DIR')) {
            Remove-Item "Env:$($entry.Name)" -ErrorAction SilentlyContinue
        }
    }
    $env:NO_COLOR = '1'
    $env:VICTORY_LOG_FILE = $log
    foreach ($k in $settings.Keys) { Set-Item "Env:$k" $settings[$k] }

    Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', "`"$launcher`"" -WindowStyle Hidden | Out-Null
    Start-Sleep -Seconds ($Minutes * 60)
    Stop-Game

    $text = ''
    try { if (Test-Path $log) { $text = Get-Content $log -Raw -ErrorAction Stop } } catch { "    log read failed: $($_.Exception.Message)" }
    $frames = [regex]::Matches($text, 'fps=([\d.]+) ms=([\d.]+) draws=(\d+) cpu_ms=([\d.]+) gpu_ms=([\d.]+) copy_ms=([\d.]+) texture_ms=([\d.]+) back_ms=([\d.]+) own_mb=(\d+)')
    $world = @($frames | ForEach-Object {
        [pscustomobject]@{
            fps = [double]$_.Groups[1].Value; ms = [double]$_.Groups[2].Value; draws = [int]$_.Groups[3].Value
            cpu = [double]$_.Groups[4].Value; gpu = [double]$_.Groups[5].Value; back = [double]$_.Groups[8].Value
            own = [int]$_.Groups[9].Value
        }
    } | Where-Object { $_.draws -ge 1000 })

    if ($world.Count -ge 3) {
        $tail = @($world | Select-Object -Last 25)   # steady state, not the load spike
        $fps = [math]::Round((Median @($tail.fps)), 1)
        $ms = [math]::Round((Median @($tail.ms)), 0)
        $gpu = [math]::Round((Median @($tail.gpu)), 0)
        $cpu = [math]::Round((Median @($tail.cpu)), 0)
        $back = [math]::Round((Median @($tail.back)), 0)
        $own = [int](Median @([double[]]@($tail.own)))
        Add-Content $csv ('{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10}' -f (Get-Date -Format 's'), $name, $run, $fps, $ms, $gpu, $cpu, $back, $own, $world.Count, (Free-Mb))
        "    world frames=$($world.Count) median fps=$fps ms=$ms gpu=$gpu cpu=$cpu own=$own"
        return [pscustomobject]@{ variant = $name; run = $run; fps = $fps; ms = $ms; own = $own; reached = $true }
    }
    Add-Content $csv ('{0},{1},{2},did-not-reach-world,,,,,,,{3}' -f (Get-Date -Format 's'), $name, $run, (Free-Mb))
    "    no world frames ($($frames.Count) sampled)"
    return [pscustomobject]@{ variant = $name; run = $run; fps = 0; ms = 0; own = 0; reached = $false }
}

$results = @()
foreach ($name in $Variants) {
    if (-not $matrix.ContainsKey($name)) { "unknown variant '$name' (have: $($matrix.Keys -join ', '))"; continue }
    for ($run = 1; $run -le $Repeats; $run++) {
        $results += Run-Variant $name $run
    }
}

# Rank by median fps across the repeats that reached the world.
$ranking = @()
foreach ($group in ($results | Where-Object reached | Group-Object variant)) {
    $ranking += [pscustomobject]@{
        variant = $group.Name
        runs    = $group.Count
        fps     = [math]::Round((Median @([double[]]@($group.Group.fps))), 2)
        ms      = [math]::Round((Median @([double[]]@($group.Group.ms))), 0)
    }
}
$ranking = @($ranking | Sort-Object fps -Descending)

""
"=== ranking by median world fps"
foreach ($row in $ranking) { '  {0,-14} fps {1,6}  ms {2,6}  ({3} run(s))' -f $row.variant, $row.fps, $row.ms, $row.runs }
if ($ranking.Count) {
    $winner = $ranking[0]
    "winner: $($winner.variant) (median $($winner.fps) fps over $($winner.runs) run(s))"
    $winner | ConvertTo-Json | Set-Content (Join-Path $Out 'winner.json')
} else {
    "no variant reached the world"
}
"results: $csv"
