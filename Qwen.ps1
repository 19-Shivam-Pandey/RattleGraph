$ModelDir = Join-Path $PSScriptRoot "local-llm"
$ErrorActionPreference = 'Stop'

$grammar = Join-Path $PSScriptRoot 'check.gbnf'
$runtime = Join-Path $ModelDir 'runtime\llama-completion.exe'
$model = Join-Path $ModelDir 'qwen.gguf'
$utf8 = [Text.UTF8Encoding]::new($false)

function Invoke-LocalQwen {
    param([string]$Instruction, [string]$Message, [string]$Start = '', [switch]$Classify)
    if (!(Test-Path -LiteralPath $runtime) -or !(Test-Path -LiteralPath $model)) {
        throw 'Local model files missing. See README.md.'
    }
    $inputFile = [IO.Path]::GetTempFileName()
    $p = [Diagnostics.Process]::new()
    try {
        $prompt = @"
<|im_start|>system
$Instruction<|im_end|>
<|im_start|>user
$Message<|im_end|>
<|im_start|>assistant
$Start
"@
        # llama-completion removes the last newline when reading a prompt file.
        if ($Classify) { $prompt += "`n" }
        [IO.File]::WriteAllText($inputFile, $prompt.Replace(("`r"), ''), $utf8)
        $cfg = $p.StartInfo
        $cfg.UseShellExecute = $false
        $cfg.CreateNoWindow = $true
        $cfg.FileName = $runtime
        $cfg.WorkingDirectory = $ModelDir
        $cfg.RedirectStandardOutput = $true
        $cfg.StandardOutputEncoding = $utf8
        $cfg.RedirectStandardError = $true
        $cfg.Arguments = '-m qwen.gguf --no-conversation --no-display-prompt --offline --log-verbosity 1 --no-warmup --simple-io --no-escape -t 4 -c 2048 --temp 0 -f "' + $inputFile + '"'
        if ($Classify) { $cfg.Arguments += ' -n 6 --grammar-file "' + $grammar + '"' }
        else { $cfg.Arguments += ' -n 48' }
        [void]$p.Start()
        $stdout = $p.StandardOutput.ReadToEndAsync()
        $stderr = $p.StandardError.ReadToEndAsync()
        if (!$p.WaitForExit(45000)) { $p.Kill(); $p.WaitForExit(); throw 'Local inference timed out.' }
        if ($p.ExitCode -ne 0) { throw 'Local inference failed. Check the model files.' }
        return ($stdout.Result -replace '\s*\[end of text\]\s*$','').Trim()
    } finally {
        $p.Dispose()
        Remove-Item -LiteralPath $inputFile -Force
    }
}

