# Local CPU inference adapter. Rattle owns the score and the permitted actions.
[CmdletBinding()]
param(
    [ValidateSet("demo","review","custom","optout")] [string]$Case = "demo",
    [string]$Note,
    [string]$Facts = ""
)
. (Join-Path $PSScriptRoot 'Qwen.ps1')
$kit = '/opt/rattlegrapg-3237c1496/rattlegrapg-llm'

if ($Case -ne 'custom') {
    $Facts = 'email phone company interest budget hot'
    if (!$Note) {
        $Note = switch ($Case) {
            'demo' { 'Could we schedule a demo of WhatsApp automation next week?' }
            'review' { 'I need a human to resolve a billing dispute. No demo please.' }
            'optout' { 'Do not contact me again.' }
        }
    }
} elseif (!$Note) {
    $Note = Read-Host 'Enter a short customer note (omit names or private details)'
}
$flags = @($Facts.Trim() -split '\s+' | Where-Object { $_ })
foreach ($flag in $flags) {
    if ($flag -cnotmatch '^(email|phone|company|interest|budget|hot)$') { throw 'Invalid lead flag.' }
}
if ([string]::IsNullOrWhiteSpace($Note) -or $Note.Length -gt 500) { throw 'Use a note of 1 to 500 characters.' }
$Note = ($Note -replace '[<>\p{Cc}]',' ').Trim()
$hold = $Note -match "(?i)\b(unsubscribe|opt[ -]?out|remove me|leave me alone|no (more )?(calls|emails|messages)|not interested|stop|do not (contact|message|call|email|text|send)|don['\u2019]?t (contact|message|call|email|text|send))\b"
$agent = [Diagnostics.Process]::new()
$agent.StartInfo.FileName = Join-Path $env:SystemRoot 'System32\wsl.exe'
$agent.StartInfo.Arguments = '-d Ubuntu -u nobody --exec ' + $kit + ' --llm ' + ($flags -join ' ')
$agent.StartInfo.UseShellExecute = $false
$agent.StartInfo.RedirectStandardOutput = $true
$agent.StartInfo.RedirectStandardInput = $true
$agent.StartInfo.StandardOutputEncoding = $utf8
$agent.StartInfo.CreateNoWindow = $true
$action = ''
$final = ''
$decision = 'yes'
$asked = $false
try {
    Write-Output 'RattleGraph | Qwen2.5 0.5B | Local CPU | Drafts only'
    if ($Case -ne 'custom') { Write-Output ('Sample note: ' + $Note) }
    [void]$agent.Start()
    while ($true) {
        $lineTask = $agent.StandardOutput.ReadLineAsync()
        if (!$lineTask.Wait(25000)) { throw 'Rattle response timed out.' }
        $line = $lineTask.Result
        if ($null -eq $line) { break }
        if ($line.StartsWith('MODEL ')) {
            if ($asked) { throw 'Unexpected second model request.' }
            $asked = $true
            if ($hold) {
                Write-Output 'HOLD Explicit refusal or opt-out detected. Skipping inference.'
            } else {
                $decision = Invoke-LocalQwen -Instruction $line.Substring(6) -Message $Note -Classify
                if ($decision -cnotin @('yes','no')) { throw 'Invalid model output. No action taken.' }
                Write-Output ('LLM Human review needed? ' + $decision)
            }
            $agent.StandardInput.WriteLine($decision)
            $agent.StandardInput.Close()
        } elseif ($line.StartsWith('FINAL ')) {
            $final = $line
        } else {
            if ($line -match '^CALL 2 ([a-z_]+)$') { $action = $Matches[1] }
            Write-Output $line
        }
    }
    if (!$agent.WaitForExit(5000) -or $agent.ExitCode -ne 0 -or !$asked -or !$final) {
        throw 'Rattle did not complete a decision. No message was sent.'
    }
} finally {
    if ($agent.Id) {
        if (!$agent.HasExited) { $agent.StandardInput.Close(); if (!$agent.WaitForExit(2000)) { $agent.Kill() } }
    }
    $agent.Dispose()
}

if ($decision -eq 'no' -and $action -in @('draft_demo','draft_followup')) {
    $prefix = 'What time would work for a demo of'
    $instruction = 'You are a vendor. Ask the buyer to pick a convenient time for a demo of their requested solution. Keep it to one question. Do not invent facts.'
    if ($action -eq 'draft_followup') {
        $prefix = 'Which feature matters most to you for'
        $instruction = 'You are a vendor. Ask the buyer which feature matters most for their use case. Keep it to one question. Do not invent facts.'
    }
    try {
        $suffix = Invoke-LocalQwen -Instruction $instruction -Message $Note -Start $prefix
        if ($suffix -match '^[^?!<>\p{Cc}]{2,150}\?$' -and $suffix -notmatch 'https?://|www\.|@') {
            $final = 'FINAL Local AI draft | ' + $prefix + ' ' + $suffix
        } else { Write-Output 'Draft format check failed. Using the Rattle template.' }
    } catch { Write-Output 'Draft generation unavailable. Using the Rattle template.' }
}
Write-Output $final
