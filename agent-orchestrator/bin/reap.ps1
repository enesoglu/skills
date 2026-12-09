# usage: powershell -File reap.ps1 [-Ports "8090-8099"]
# Windows half of reap.sh. Kills leftovers of agent runs and prints machine load:
#  - headless browser trees (msedge, chrome, chromium, headless_shell with --headless in the
#    command line) whose parent is gone or is not node/opencode; your own browser never runs headless
#  - Git `find.exe` scanning from the filesystem root
#  - listeners on the given ports whose parent chain has no opencode.exe
param([string]$Ports = "")
$procs = Get-CimInstance Win32_Process
$byId = @{}; foreach ($p in $procs) { $byId[[int]$p.ProcessId] = $p }
$killed = @()

$browsers = 'msedge.exe', 'chrome.exe', 'chromium.exe', 'headless_shell.exe', 'chrome-headless-shell.exe'
foreach ($b in ($procs | Where-Object { $browsers -contains $_.Name -and $_.CommandLine -match '--headless' -and $_.CommandLine -notmatch '--type=' })) {
  $parent = $byId[[int]$b.ParentProcessId]
  if (-not $parent -or ($parent.Name -notin 'node.exe', 'opencode.exe', 'bun.exe')) {
    taskkill /F /T /PID $b.ProcessId 2>$null | Out-Null; $killed += "browser $($b.ProcessId)"
  }
}

foreach ($f in ($procs | Where-Object { $_.Name -eq 'find.exe' -and $_.CommandLine -match 'find(\.exe)?"?\s+/\s' })) {
  Stop-Process -Id $f.ProcessId -Force -ErrorAction SilentlyContinue; $killed += "find $($f.ProcessId)"
}

if ($Ports -match '^(\d+)-(\d+)$') {
  $range = [int]$Matches[1]..[int]$Matches[2]
  foreach ($c in (Get-NetTCPConnection -State Listen -LocalPort $range -ErrorAction SilentlyContinue)) {
    $chain = @(); $q = $byId[[int]$c.OwningProcess]
    while ($q -and $chain.Count -lt 8) { $chain += $q.Name; $q = $byId[[int]$q.ParentProcessId] }
    if ($chain -notcontains 'opencode.exe') {
      taskkill /F /T /PID $c.OwningProcess 2>$null | Out-Null; $killed += "port $($c.LocalPort) pid $($c.OwningProcess)"
    }
  }
}

$os = Get-CimInstance Win32_OperatingSystem
$cpu = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
"reap: killed [{0}]; cpu {1}%; free RAM {2:N1} GB" -f ($killed -join ', '), $cpu, ($os.FreePhysicalMemory / 1MB)
