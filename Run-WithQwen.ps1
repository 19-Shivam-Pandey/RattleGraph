# Start a Rattle consumer in this directory and service its MODEL requests.
[CmdletBinding()]
param([string]$Program = 'model_test.rt', [ValidateRange(1,128)] [int]$MaxRequests = 8)
. (Join-Path $PSScriptRoot 'Qwen.ps1')
if ($Program -cnotmatch '^[a-zA-Z_][a-zA-Z0-9_]*\.rt$' -or !(Test-Path -LiteralPath (Join-Path $PSScriptRoot $Program) -PathType Leaf)) {
    throw 'Provide the filename of a trusted Rattle client in the same directory, such as model_test.rt.'
}
$kit = '/opt/rattlegrapg-3237c1496'
$client = [Diagnostics.Process]::new()
$cfg = $client.StartInfo
$cfg.FileName = Join-Path $env:SystemRoot 'System32\wsl.exe'
$cfg.WorkingDirectory = $PSScriptRoot
$cfg.Arguments = "-d Ubuntu -u nobody --exec env HOME=$kit $kit/bin/rattle-run --proved --threads 3 $Program"
$cfg.UseShellExecute = $false
$cfg.CreateNoWindow = $true
$cfg.RedirectStandardInput = $true
$cfg.RedirectStandardOutput = $true
$cfg.StandardOutputEncoding = $utf8
$requests = 0
$started = $false
try {
    $started = $client.Start()
    $inputStream = [IO.StreamWriter]::new($client.StandardInput.BaseStream, $utf8)
    $inputStream.AutoFlush = $true
    while ($true) {
        $pending = $client.StandardOutput.ReadLineAsync()
        if (!$pending.Wait(120000)) { throw 'Timed out waiting for the Rattle client.' }
        $line = $pending.Result
        if ($null -eq $line) { break }
        if (!$line.StartsWith('MODEL ')) {
            Write-Output $line
            continue
        }
        $requests++
        if ($requests -gt $MaxRequests) { throw 'Exceeded the allowed number of model requests.' }
        $prompt = $line.Substring(6).Trim()
        if (!$prompt -or $utf8.GetByteCount($prompt) -gt 1500) { throw 'Invalid model request.' }
        $message = $prompt -replace '<\|','< |'
        $answer = Invoke-LocalQwen -Instruction 'Follow the request. Give a concise direct answer without commentary.' -Message $message
        $answer = ($answer -replace '[\p{Cc}]+',' ').Trim()
        if (!$answer) { throw 'The local model returned an empty answer.' }
        $inputStream.WriteLine($answer)
    }
    if (!$client.WaitForExit(5000) -or $client.ExitCode -ne 0) { throw 'The Rattle client failed.' }
    Write-Verbose "Local inference requests served: $requests"
} finally {
    if ($started -and !$client.HasExited) {
        $client.StandardInput.Close()
        if (!$client.WaitForExit(2000)) { $client.Kill() }
    }
    $client.Dispose()
}
