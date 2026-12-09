# Slatemark Link - lets the Slatemark page press CapCut's play/pause and arrow keys.
# Listens only on this PC (http://localhost:4799) and only answers the Slatemark site.
# It can press Space, Left, Right, Home and End in the CapCut window, nothing else.
# Close this window to stop it.
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'Slatemark Link - close this window to stop' } catch {}
$allowed = @('https://mnm1122000.github.io', 'http://localhost:4810')

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Threading;
public static class SmKeys {
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  [DllImport("user32.dll")] static extern uint MapVirtualKey(uint code, uint type);
  static void Tap(byte vk, bool ext) {
    byte sc = (byte)MapVirtualKey(vk, 0); uint f = ext ? 1u : 0u;
    keybd_event(vk, sc, f, UIntPtr.Zero); keybd_event(vk, sc, f | 2u, UIntPtr.Zero);
  }
  // F24 is an unused key; tapping it lets this process move the foreground window.
  static void Unlock() { keybd_event(0x87, 0, 0, UIntPtr.Zero); keybd_event(0x87, 0, 2u, UIntPtr.Zero); }
  public static string Send(IntPtr target, byte vk, bool ext, int n, int gapMs) {
    IntPtr prev = GetForegroundWindow();
    if (IsIconic(target)) ShowWindow(target, 9);
    if (prev != target) { Unlock(); SetForegroundWindow(target); Thread.Sleep(70); }
    if (GetForegroundWindow() != target) return "focus";
    for (int i = 0; i < n; i++) { Tap(vk, ext); if (gapMs > 0) Thread.Sleep(gapMs); }
    Thread.Sleep(40);
    if (prev != IntPtr.Zero && prev != target) { Unlock(); SetForegroundWindow(prev); }
    return "ok";
  }
}
'@

$keys = @{ space = @(0x20, $false); left = @(0x25, $true); right = @(0x27, $true); home = @(0x24, $true); end = @(0x23, $true) }
function Find-CapCut { Get-Process -Name CapCut -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add('http://localhost:4799/')
try { $listener.Start() } catch { Write-Host 'Slatemark Link is already running (or port 4799 is busy).'; Start-Sleep 4; exit }
Write-Host 'Slatemark Link is on. Keep this window open; you can minimise it.'
Write-Host 'In Slatemark press "Mirror CapCut live" - play, pause and the timeline now drive CapCut.'

while ($listener.IsListening) {
  $ctx = $listener.GetContext(); $req = $ctx.Request; $res = $ctx.Response; $body = ''
  try {
    $origin = $req.Headers['Origin']
    $ok = (-not $origin) -or ($allowed -contains $origin)
    if ($origin -and $ok) {
      $res.AddHeader('Access-Control-Allow-Origin', $origin)
      $res.AddHeader('Access-Control-Allow-Private-Network', 'true')
      $res.AddHeader('Access-Control-Allow-Methods', 'GET, OPTIONS')
      $res.AddHeader('Vary', 'Origin')
    }
    if ($req.HttpMethod -eq 'OPTIONS') { $res.StatusCode = 204 }
    elseif (-not $ok) { $res.StatusCode = 403; $body = '{"ok":false}' }
    else {
      $path = $req.Url.AbsolutePath; $q = $req.QueryString; $cc = Find-CapCut
      if ($path -eq '/ping') { $body = '{"ok":true,"v":1,"capcut":' + ([string][bool]$cc).ToLower() + '}' }
      elseif ($path -eq '/key') {
        $k = $keys[[string]$q['k']]; $n = 1; [int]::TryParse([string]$q['n'], [ref]$n) | Out-Null; $n = [Math]::Max(1, [Math]::Min(600, $n))
        if (-not $cc) { $body = '{"ok":false,"err":"capcut"}' }
        elseif (-not $k) { $body = '{"ok":false,"err":"key"}' }
        else {
          $gap = 0; if ($n -gt 1) { $gap = 3 }
          $r = [SmKeys]::Send($cc.MainWindowHandle, [byte]$k[0], [bool]$k[1], $n, $gap)
          $body = '{"ok":' + ([string]($r -eq 'ok')).ToLower() + ',"r":"' + $r + '"}'
        }
      }
      else { $res.StatusCode = 404; $body = '{"ok":false}' }
    }
  } catch { $res.StatusCode = 500; $body = '{"ok":false}' }
  $bytes = [Text.Encoding]::UTF8.GetBytes($body)
  $res.ContentType = 'application/json'
  try { $res.OutputStream.Write($bytes, 0, $bytes.Length) } catch {}
  $res.Close()
}
