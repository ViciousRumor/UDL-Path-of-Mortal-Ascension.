$ErrorActionPreference = 'Stop'
$inbox = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Black Ledger Inbox'
$target = Join-Path $PSScriptRoot 'Inbox.lua'
$encoding = New-Object System.Text.UTF8Encoding -ArgumentList @($false, $true)
[void][IO.Directory]::CreateDirectory($inbox)
Write-Host "Save Path drafts, Mentor notes and revision or rejection JSON files in:"
Write-Host $inbox
Write-Host "Approvals and Favor authorizations since December 11, 2026 arrive in game with three Inner Council seals."
Write-Host "Leave this window open while saving files. Press Ctrl+C to stop."
Invoke-Item -LiteralPath $inbox

function Update-LedgerInbox {
    $files = @(Get-ChildItem -LiteralPath $inbox -Filter '*.json' -File |
        Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 64)
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add('local _, ns = ...')
    $lines.Add('ns.inbox = {')
    $count = 0
    $retry = $false
    foreach ($file in $files) {
        if ($file.Length -gt 262144) { continue }
        try {
            $json = [IO.File]::ReadAllText($file.FullName, $encoding)
            if ($encoding.GetByteCount($json) -gt 262144) { continue }
            $record = ConvertFrom-Json -InputObject $json
        } catch [IO.IOException] {
            Write-Warning "Waiting on busy file: $($file.Name)"
            $retry = $true
            continue
        } catch {
            Write-Warning "Skipped invalid JSON: $($file.Name)"
            continue
        }
        if ($record.schema -notin 'udl.ascension-council-review', 'udl.deed-review', 'udl.ascension-plan', 'udl.ascension-mentor-note') { continue }

        # Encode every input byte as a Lua decimal escape. JSON stays data.
        $literal = New-Object System.Text.StringBuilder
        foreach ($byte in $encoding.GetBytes($json)) {
            [void]$literal.Append('\').Append($byte.ToString('D3', [Globalization.CultureInfo]::InvariantCulture))
        }
        $lines.Add('    "' + $literal.ToString() + '",')
        $count++
    }
    $lines.Add('}')
    $data = [string]::Join("`n", $lines) + "`n"
    if ([IO.File]::Exists($target) -and [IO.File]::ReadAllText($target) -eq $data) { return $retry }
    $temp = $target + '.tmp'
    [IO.File]::WriteAllText($temp, $data, $encoding)
    if ([IO.File]::Exists($target)) {
        [IO.File]::Replace($temp, $target, [NullString]::Value)
    } else {
        [IO.File]::Move($temp, $target)
    }
    Write-Host "Ready. $count file(s) staged. Type /reload in Forever."
    return $retry
}

$previous = $null
while ($true) {
    try {
        $files = @(Get-ChildItem -LiteralPath $inbox -Filter '*.json' -File |
            Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 64)
        $signature = ($files | ForEach-Object { "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" }) -join "`n"
        if ($signature -cne $previous) {
            if (-not (Update-LedgerInbox)) { $previous = $signature }
        }
    } catch {
        $message = $_.Exception.Message
        if ($message -ne $lastError) { Write-Warning $message }
        $lastError = $message
    }
    Start-Sleep -Seconds 2
}
