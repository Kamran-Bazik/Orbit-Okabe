# Starts the built Orbit on the runner. Checks: portable, no autostart entry, no connection of its own, and that a chat
# message goes out only after Yes. The AI server is upstream's local mock. Ends only the processes it started.
param([string]$Exe, [string]$Mock, [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path; $dir = Split-Path $Exe; $data = Join-Path $dir 'data'
New-Item -ItemType Directory -Force $Shots | Out-Null; $Shots = (Resolve-Path $Shots).Path
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace W -Name U -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
[DllImport("user32.dll")] public static extern IntPtr PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
'@
function Shot($n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  [System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $bmp.Save((Join-Path $Shots "$n.png"))
}
function RunKeys { ((Get-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue).Property | Sort-Object) -join '|' }
function Outside { $env:APPDATA, $env:LOCALAPPDATA | ForEach-Object { Get-ChildItem $_ -Directory -Force } | Where-Object Name -match 'orbit' | ForEach-Object FullName }
$script:own = @(); $script:web = @()
function Tcp([int]$seconds, $p) {
  foreach ($i in 1..$seconds) {
    Start-Sleep 1
    $kids = @(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | Where-Object { $_.CommandLine -like "*$dir*" } | ForEach-Object ProcessId)
    foreach ($c in Get-NetTCPConnection -ErrorAction SilentlyContinue | Where-Object RemoteAddress -notin '0.0.0.0', '::') {
      $a = "$($c.RemoteAddress):$($c.RemotePort)"
      if ($c.OwningProcess -eq $p.Id) { $script:own += $a } elseif ($c.OwningProcess -in $kids) { $script:web += $a }
    }
  }
}
function Posts { @(Get-Content "$Shots/mock.txt" -ErrorAction SilentlyContinue | Where-Object { $_ -like 'POST*' }).Count }

$run = RunKeys
Write-Host '== 1. first start, nothing prepared'
$p = Start-Process $Exe -WorkingDirectory $dir -PassThru
Tcp 15 $p; Shot 'first-start'
if ($p.HasExited) { throw "ended early with code $($p.ExitCode)" }
$p.Kill($true); $p.WaitForExit(); Start-Sleep 3
Remove-Item $data -Recurse -Force

Write-Host '== 2. settings page and a chat with the local mock'
$m = Start-Process python -ArgumentList '-I', '-u', "`"$((Resolve-Path $Mock).Path)`"", '18080' -RedirectStandardOutput "$Shots/mock.txt" -PassThru
New-Item -ItemType Directory $data | Out-Null
'{"provider":"custom","customUrl":"http://127.0.0.1:18080/v1","model":"mock/fast-model","checkUpdates":true,"popupAutoCloseSeconds":0}' | Set-Content "$data/settings.json"
'first-run-ack', 'tutorial-done' | ForEach-Object { 'seen' | Set-Content "$data/$_" -NoNewline }
$p = Start-Process $Exe -ArgumentList '--settings' -WorkingDirectory $dir -PassThru
Tcp 25 $p; Shot 'settings'
if ($p.HasExited) { throw "ended early with code $($p.ExitCode)" }
if ([W.U]::FindWindow([NullString]::Value, 'Orbit settings') -eq 0) { throw 'no settings window' }
$quiet = @($script:own | Sort-Object -Unique)
if ($quiet) { throw "connections of the program with checkUpdates on: $($quiet -join ', ')" }

[W.U]::keybd_event(0x12, 0, 0, 0); [W.U]::keybd_event(0x51, 0, 0, 0); [W.U]::keybd_event(0x51, 0, 2, 0); [W.U]::keybd_event(0x12, 0, 2, 0)
Start-Sleep 6
[System.Windows.Forms.SendKeys]::SendWait('hello from the test'); Start-Sleep 1
[System.Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep 5
Shot 'chat-question'
if (Posts) { throw 'the message was sent before the question was answered' }
$q = [W.U]::FindWindow('#32770', 'Orbit')
if ($q -eq 0) { throw 'no question before the first message' }
$null = [W.U]::PostMessage($q, 0x111, 6, 0) # Yes
Start-Sleep 5; Shot 'chat-answer'
if ((Posts) -ne 1) { throw "expected one request after Yes, got $(Posts)" }
Get-Content "$Shots/mock.txt"
$p.Kill($true); $p.WaitForExit(); $m.Kill()
Start-Sleep 3

Write-Host "webview connections seen: $(($script:web | Sort-Object -Unique) -join ', ')"
Write-Host "program connections seen: $(($script:own | Sort-Object -Unique) -join ', ')"
if ($script:own | Where-Object { $_ -notlike '127.0.0.1:*' }) { throw 'the program connected to an outside address' }
if ((RunKeys) -ne $run) { throw 'an autostart entry was changed' }
$o = @(Outside); if ($o) { throw "wrote outside its folder: $($o -join ', ')" }
Get-ChildItem $data | ForEach-Object { Write-Host "  data\$($_.Name)" }
Remove-Item $data -Recurse -Force
Write-Host 'OK: starts, portable, no autostart entry, no connection before Yes'
