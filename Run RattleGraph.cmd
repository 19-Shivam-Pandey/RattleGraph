@echo off
setlocal EnableExtensions
cd /d "%~dp0"
set "runner=/opt/rattlegrapg-3237c1496/rattlegrapg-llm"
if /i "%~1"=="--demo" goto demo
if /i "%~1"=="--llm-demo" goto aiDemo
:menu
set "useAI="
echo.
echo   RattleGraph  /  Lead assistant
echo   Local AI with Qwen  /  No messages are sent.
echo.
echo   1   AI demo - interested buyer
echo   2   AI demo - request for human help
echo   3   AI - enter a custom lead and note
echo   4   Rules only - custom lead
echo   5   Rules only - sample lead
echo   6   Exit
choice /c 123456 /n /m "  Choose 1-6: "
if errorlevel 6 exit /b 0
if errorlevel 5 goto demo
if errorlevel 4 goto custom
if errorlevel 3 goto aiCustom
if errorlevel 2 goto aiReview
:aiDemo
powershell.exe -NoProfile -File "%~dp0LocalAgent.ps1" -Case demo
if /i "%~1"=="--llm-demo" exit /b %errorlevel%
goto result
:aiReview
powershell.exe -NoProfile -File "%~dp0LocalAgent.ps1" -Case review
goto result
:aiCustom
set "useAI=1"
goto custom
:demo
set "facts=email phone company interest budget hot"
goto run
:custom
set "facts="
choice /m "Has an email address"
if errorlevel 2 goto phone
set "facts=email"
:phone
choice /m "Has a phone number"
if errorlevel 2 goto company
set "facts=%facts% phone"
:company
choice /m "Company known"
if errorlevel 2 goto interest
set "facts=%facts% company"
:interest
choice /m "Interest recorded"
if errorlevel 2 goto budget
set "facts=%facts% interest"
:budget
choice /m "Budget known"
if errorlevel 2 goto hot
set "facts=%facts% budget"
:hot
choice /m "High-intent keyword such as demo, urgent or buy"
if errorlevel 2 goto run
set "facts=%facts% hot"
:run
echo.
if not defined useAI goto rules
powershell.exe -NoProfile -File "%~dp0LocalAgent.ps1" -Case custom -Facts " %facts%"
goto result
:rules
wsl.exe -d Ubuntu -u nobody --exec %runner% %facts%
:result
set "status=%errorlevel%"
if /i "%~1"=="--demo" exit /b %status%
if not "%status%"=="0" echo Check Ubuntu WSL and the build instructions in README.md.
echo.
pause
goto menu
