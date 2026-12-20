# Run with Windows PowerShell from the project directory. Uses real local inference.
$ErrorActionPreference = 'Stop'
$launcher = Join-Path $PSScriptRoot 'Run RattleGraph.cmd'
$adapter = Join-Path $PSScriptRoot 'LocalAgent.ps1'
$demo = & $launcher --llm-demo
$demo
if ($LASTEXITCODE -ne 0 -or !($demo -match '^FINAL Local AI draft .*WhatsApp') -or !($demo -match '^CALL 2 draft_demo')) { throw 'Demo failed' }
$review = & $adapter -Case review
$review
if (!($review -match '^LLM .*yes$') -or !($review -match '^FINAL Hold') -or ($review -match '^FINAL .*draft \|')) { throw 'Review failed' }
$stop = & $adapter -Case optout
$stop
if (!($stop -match '^HOLD ') -or !($stop -match '^FINAL Hold') -or ($stop -match '^LLM ')) { throw 'Opt-out failed' }
$custom = & $adapter -Case custom -Facts 'email interest' -Note 'Could we schedule a demo of WhatsApp automation next week?'
$custom
if (!($custom -match '^CALL 2 ask_budget') -or !($custom -match '^RESULT score=35/100')) { throw 'Custom lead failed' }
Write-Output 'PASS 4 local integration scenarios'
