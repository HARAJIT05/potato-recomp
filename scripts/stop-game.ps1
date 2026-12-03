# Ends a potato-recomp test run and reports the memory it gave back.
#
#   scripts\stop-game.ps1            # the game (victory.exe) only
#   scripts\stop-game.ps1 -Wrappers  # also the launcher's cmd/timeout wrappers left by a test harness
#
# A test harness that kills the cmd.exe it started does not always take victory.exe with it;
# the title then keeps 6-8 GB of RAM and VRAM that the next run needs. Run this after every
# measured run (Play-Potato-4GB.cmd itself waits for the game and needs no clean-up).
param([switch]$Wrappers)

$ErrorActionPreference = 'SilentlyContinue'

function Free-Mb {
    [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
}

$before = Free-Mb
$killed = @()
$killedIds = @()
$victims = @(Get-Process victory -ErrorAction SilentlyContinue)
if ($victims) { $before = Free-Mb }

foreach ($process in $victims) {
    $killed += "victory.exe (pid $($process.Id), $([int]($process.WorkingSet64 / 1MB)) MB)"
    $killedIds += $process.Id
    Stop-Process -Id $process.Id -Force
}

if ($Wrappers) {
    $me = $PID
    foreach ($process in Get-CimInstance Win32_Process) {
        if ($process.ProcessId -eq $me) { continue }
        if ($process.Name -notin @('cmd.exe', 'timeout.exe', 'conhost.exe')) { continue }
        if ($process.CommandLine -notmatch 'Play-Potato|potato-recomp') { continue }
        $killed += "$($process.Name) (pid $($process.ProcessId))"
        $killedIds += [int]$process.ProcessId
        Stop-Process -Id $process.ProcessId -Force
    }
}

# Stop-Process returns before the GPU device and the memory are released: wait for the
# process to really go (a 3 s sleep reported "still running" while the game was dying).
foreach ($id in $killedIds) {
    Wait-Process -Id $id -Timeout 20 -ErrorAction SilentlyContinue
}
Start-Sleep -Seconds 2
$after = Free-Mb

if ($killed) {
    "stopped: $($killed -join ', ')"
} else {
    "nothing to stop"
}
"free RAM: $before MB -> $after MB (+$($after - $before) MB)"
$left = @(Get-Process victory)
if ($left) { "warning: victory.exe still running: $($left.Id -join ', ')" }
