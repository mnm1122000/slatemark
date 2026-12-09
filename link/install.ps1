# Installs Slatemark Link for this Windows user: one script in %LOCALAPPDATA%\SlatemarkLink and a Desktop shortcut.
# Run in PowerShell:  irm https://mnm1122000.github.io/slatemark/link/install.ps1 | iex
$d = Join-Path $env:LOCALAPPDATA 'SlatemarkLink'
New-Item -ItemType Directory -Force $d | Out-Null
$f = Join-Path $d 'SlatemarkLink.ps1'
Invoke-WebRequest 'https://mnm1122000.github.io/slatemark/link/SlatemarkLink.ps1' -OutFile $f -UseBasicParsing
Unblock-File $f
$lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Slatemark Link.lnk'
$s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$s.TargetPath = 'powershell.exe'
$s.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Minimized -File `"$f`""
$s.WorkingDirectory = $d
$s.Description = 'Lets Slatemark press play, pause and arrow keys in CapCut'
$s.Save()
Write-Host "Installed. Double-click 'Slatemark Link' on the Desktop before using Mirror CapCut live."
Write-Host "To remove: delete $d and the Desktop shortcut."
