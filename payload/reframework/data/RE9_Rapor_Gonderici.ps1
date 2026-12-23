param([string]$GameDirectory, [switch]$ExitAfterGameClose)
$ErrorActionPreference = 'Stop'
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'Global\RE9CoopAutoReporter', [ref]$createdNew)
if (!$createdNew) { exit 0 }
function Find-RE9Directory {
    $gf = 'RESIDENT EVIL requiem BIOHAZARD requiem'
    $c = New-Object 'System.Collections.Generic.List[string]'
    try {
        $sp = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -Name 'SteamPath' -ErrorAction SilentlyContinue).SteamPath
        if ($sp) {
            $c.Add((Join-Path $sp ('steamapps\common\' + $gf)))
            $vdf = Join-Path $sp 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf) {
                foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) {
                    $c.Add((Join-Path ($m.Groups[1].Value -replace '\\\\', '\') ('steamapps\common\' + $gf)))
                }
            }
        }
    } catch {}
    foreach ($d in @('C','D','E','F','G','H')) {
        $c.Add(($d + ':\SteamLibrary\steamapps\common\' + $gf))
        $c.Add(($d + ':\Program Files (x86)\Steam\steamapps\common\' + $gf))
    }
    foreach ($p in $c) { if ($p -and (Test-Path -LiteralPath (Join-Path $p 're9.exe') -PathType Leaf)) { return $p } }
    return $null
}
function Redact-IPs([string]$Text) {
    return [regex]::Replace([string]$Text, '\b(\d+)\.(\d+)\.(\d+)\.(\d+)\b', {
        param($m)
        $a = [int]$m.Groups[1].Value; $b = [int]$m.Groups[2].Value
        if ($a -eq 10 -or $a -eq 127 -or ($a -eq 192 -and $b -eq 168) -or ($a -eq 172 -and $b -ge 16 -and $b -le 31) -or ($a -eq 100 -and $b -ge 64 -and $b -le 127)) { return $m.Value }
        return '<public-ip>'
    })
}
function Send-GitHubIssue([string]$Repo, [string]$Token, [string]$Title, [string]$Body) {
    $uri = "https://api.github.com/repos/$Repo/issues"
    $headers = @{ 'User-Agent' = 'RE9-Coop-Reporter'; 'Authorization' = "Bearer $Token"; 'Accept' = 'application/vnd.github+json' }
    $payload = @{ title = $Title; body = $Body } | ConvertTo-Json -Depth 4
    $bytes = [Text.Encoding]::UTF8.GetBytes($payload)
    [void](Invoke-RestMethod -Uri $uri -Method Post -Headers $headers -Body $bytes -ContentType 'application/json; charset=utf-8' -TimeoutSec 20)
}
if (!$GameDirectory) { $GameDirectory = Find-RE9Directory }
if (!$GameDirectory -or !(Test-Path -LiteralPath (Join-Path $GameDirectory 're9.exe'))) { throw 're9.exe oyun klasoru bulunamadi.' }
$ghPath = Join-Path $GameDirectory 'reframework\data\re9coop_github.json'
if (!(Test-Path -LiteralPath $ghPath)) { throw "GitHub ayari yok: $ghPath (repo ve token ekleyin)" }
$gh = Get-Content -LiteralPath $ghPath -Raw | ConvertFrom-Json
if (!$gh.repo -or !$gh.token) { throw 're9coop_github.json icinde repo veya token eksik.' }

$f5Path = Join-Path $GameDirectory 'reframework\data\re9coop_f5_report.json'
$stabPath = Join-Path $GameDirectory 'reframework\data\re9coop_stability_report.json'
$logPath = Join-Path $GameDirectory 're2_framework_log.txt'
$lastF5 = if (Test-Path -LiteralPath $f5Path) { (Get-Item -LiteralPath $f5Path).LastWriteTimeUtc } else { [datetime]::MinValue }
$wasRunning = [bool](Get-Process re9 -ErrorAction SilentlyContinue)
Write-Host "RE9 Otomatik GitHub Raporlayici aktif -> $($gh.repo)" -ForegroundColor Cyan

while ($true) {
    if (Test-Path -LiteralPath $f5Path) {
        $wt = (Get-Item -LiteralPath $f5Path).LastWriteTimeUtc
        if ($wt -gt $lastF5) {
            $lastF5 = $wt
            try {
                $rawText = Get-Content -LiteralPath $f5Path -Raw
                $hdr = "### F5 Anlik Hata Raporu"
                try {
                    $parsed = $rawText | ConvertFrom-Json
                    if ($parsed.format -eq 're9coop_f5_history' -and $parsed.entries -and $parsed.entries.Count -gt 0) {
                        $hdr = "### F5 Anlik Hata Raporu (Kayit #$($parsed.entries.Count))"
                        $rawText = ($parsed.entries[-1] | ConvertTo-Json -Depth 12 -Compress)
                    }
                } catch {}
                $raw = Redact-IPs $rawText
                $logTail = if (Test-Path -LiteralPath $logPath) { Redact-IPs ((Get-Content -LiteralPath $logPath -Tail 60) -join "`n") } else { '' }
                $body = "$hdr`n``````json`n$($raw.Substring(0, [Math]::Min(12000, $raw.Length)))`n```````n### Son Loglar`n```````n$logTail`n``````"
                Send-GitHubIssue $gh.repo $gh.token ("[F5 Rapor] " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) $body
                Write-Host "F5 raporu GitHub'a gonderildi." -ForegroundColor Green
            } catch { Write-Host ("F5 gonderim hatasi: " + $_.Exception.Message) -ForegroundColor Red }
        }
    }
    $running = [bool](Get-Process re9 -ErrorAction SilentlyContinue)
    if ($wasRunning -and !$running) {
        Start-Sleep -Seconds 2
        try {
            $raw = if (Test-Path -LiteralPath $stabPath) { Redact-IPs (Get-Content -LiteralPath $stabPath -Raw) } else { '{}' }
            $logTail = if (Test-Path -LiteralPath $logPath) { Redact-IPs ((Get-Content -LiteralPath $logPath -Tail 80) -join "`n") } else { '' }
            $body = "### Oyun Cikisi Kararlilik Raporu`n``````json`n$($raw.Substring(0, [Math]::Min(12000, $raw.Length)))`n```````n### Son Loglar`n```````n$logTail`n``````"
            Send-GitHubIssue $gh.repo $gh.token ("[Oyun Cikisi] " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) $body
            Write-Host "Cikis kararlilik raporu GitHub'a gonderildi." -ForegroundColor Green
        } catch { Write-Host ("Cikis raporu hatasi: " + $_.Exception.Message) -ForegroundColor Red }
        if ($ExitAfterGameClose) { break }
    }
    $wasRunning = $running
    Start-Sleep -Seconds 2
}
