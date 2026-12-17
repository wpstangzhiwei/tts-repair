@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Win7 TTS Repair - Diagnostic Collector
rem Keep system default code page to avoid "Invalid code page" on non-CJK Win7.

rem ====== 路径设置 ======
set "BASE_DIR=%~dp0"
for %%I in ("%BASE_DIR%..\") do set "WIN7_DIR=%%~fI"
set "LOG_SRC=%WIN7_DIR%logs"
set "OUT_ROOT=%WIN7_DIR%diag"
set "TS=%date:~0,4%%date:~5,2%%date:~8,2%_%time:~0,2%%time:~3,2%%time:~6,2%"
set "TS=%TS: =0%"
set "OUT_DIR=%OUT_ROOT%\diag_%TS%"
set "OUT_TXT=%OUT_DIR%\collect.txt"
set "OUT_CMD=%OUT_DIR%\cmd-output.txt"
set "SPEECH_BASE=%CommonProgramFiles%\Microsoft Shared\Speech"
if exist "%CommonProgramFiles(x86)%\Microsoft Shared\Speech\" set "SPEECH_BASE=%CommonProgramFiles(x86)%\Microsoft Shared\Speech"
set "TOKEN_DIR=%SPEECH_BASE%\Tokens\TTS_MS_zh-CN_HuiHui_11.0"

if not exist "%OUT_ROOT%" mkdir "%OUT_ROOT%" >nul 2>&1
mkdir "%OUT_DIR%" >nul 2>&1

echo ============================================== > "%OUT_TXT%"
echo Win7 TTS Repair Diagnostic Report >> "%OUT_TXT%"
echo Time: %date% %time% >> "%OUT_TXT%"
echo ScriptDir: %WIN7_DIR% >> "%OUT_TXT%"
echo ============================================== >> "%OUT_TXT%"
echo. >> "%OUT_TXT%"

echo [INFO] Collecting diagnostics to: "%OUT_DIR%"
echo [INFO] Please wait...

rem ====== 基础环境 ======
(
  echo ===== BASIC ENV =====
  echo [ver]
  ver
  echo.
  echo [chcp]
  chcp
  echo.
  echo [wmic os]
  wmic os get Caption^,Version^,OSArchitecture /value
  echo.
  echo [whoami]
  whoami
  echo.
  echo [is admin: net session]
  net session >nul 2>&1 && (echo ADMIN=YES) || (echo ADMIN=NO)
  echo.
) > "%OUT_CMD%" 2>&1

type "%OUT_CMD%" >> "%OUT_TXT%"

rem ====== .NET ======
(
  echo.
  echo ===== DOTNET =====
  echo [HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full]
  reg query "HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" /v Release
  echo.
  echo [HKLM\SOFTWARE\Wow6432Node\Microsoft\NET Framework Setup\NDP\v4\Full]
  reg query "HKLM\SOFTWARE\Wow6432Node\Microsoft\NET Framework Setup\NDP\v4\Full" /v Release
  echo.
  echo [HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Client]
  reg query "HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Client" /v Version
  echo.
  echo [HKLM\SOFTWARE\Wow6432Node\Microsoft\NET Framework Setup\NDP\v4\Client]
  reg query "HKLM\SOFTWARE\Wow6432Node\Microsoft\NET Framework Setup\NDP\v4\Client" /v Version
  echo.
) >> "%OUT_TXT%" 2>&1

rem ====== 关键注册表（Runtime + TTS + SAPI mapping） ======
(
  echo ===== REGISTRY CHECK =====
  echo [Speech Server 64]
  reg query "HKLM\SOFTWARE\Microsoft\Speech Server\v11.0\Voices\Tokens\TTS_MS_zh-CN_HuiHui_11.0"
  echo.
  echo [Speech Server 32]
  reg query "HKLM\SOFTWARE\Wow6432Node\Microsoft\Speech Server\v11.0\Voices\Tokens\TTS_MS_zh-CN_HuiHui_11.0"
  echo.
  echo [SAPI 64]
  reg query "HKLM\SOFTWARE\Microsoft\Speech\Voices\Tokens\TTS_MS_zh-CN_HuiHui_11.0"
  echo.
  echo [SAPI 32]
  reg query "HKLM\SOFTWARE\Wow6432Node\Microsoft\Speech\Voices\Tokens\TTS_MS_zh-CN_HuiHui_11.0"
  echo.
  echo [Runtime Uninstall Key]
  reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{22CB8ED7-DF57-4864-BD04-F63B9CE4B494}"
  echo.
  reg query "HKLM\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\{22CB8ED7-DF57-4864-BD04-F63B9CE4B494}"
  echo.
) >> "%OUT_TXT%" 2>&1

rem ====== 文件存在性 ======
(
  echo ===== FILE CHECK =====
  echo [Speech Base]
  echo %SPEECH_BASE%
  echo.
  if exist "%SPEECH_BASE%\Microsoft.Speech.dll" (
    echo FOUND: Microsoft.Speech.dll
  ) else (
    echo MISSING: Microsoft.Speech.dll
  )
  if exist "%TOKEN_DIR%\" (
    echo FOUND: TTS token folder
  ) else (
    echo MISSING: TTS token folder
  )
  echo.
) >> "%OUT_TXT%" 2>&1

rem ====== 尝试复现（可选） ======
echo.
set /p RUN_REPRO=Run tts-repair.bat zh-CN HuiHui now? (Y/N): 
if /I "%RUN_REPRO%"=="Y" (
  echo ===== REPRO START ===== >> "%OUT_TXT%"
  echo CMD: tts-repair.bat zh-CN HuiHui >> "%OUT_TXT%"
  echo. >> "%OUT_TXT%"
  call "%WIN7_DIR%tts-repair.bat" zh-CN HuiHui >> "%OUT_TXT%" 2>&1
  echo. >> "%OUT_TXT%"
  echo ===== REPRO END ===== >> "%OUT_TXT%"
)

rem ====== 复制日志目录 ======
if exist "%LOG_SRC%" (
  mkdir "%OUT_DIR%\logs" >nul 2>&1
  xcopy "%LOG_SRC%\*" "%OUT_DIR%\logs\" /E /I /Y >nul 2>&1
)

rem ====== 打包 ======
set "ZIP_PATH=%OUT_ROOT%\diag_%TS%.zip"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "Try { Compress-Archive -Path '%OUT_DIR%\*' -DestinationPath '%ZIP_PATH%' -Force; exit 0 } Catch { exit 1 }"

if "%ERRORLEVEL%"=="0" (
  echo [OK] 采集完成: "%ZIP_PATH%"
  echo [OK] Please send this zip file for analysis.
) else (
  echo [WARN] Auto zip failed. Please zip this folder manually: "%OUT_DIR%"
)

echo.
pause
exit /b 0
