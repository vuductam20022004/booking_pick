@echo off
setlocal
set "DATSAN_PYTHON=%~dp0..\ai-service\.venv\Scripts\python.exe"
if not exist "%DATSAN_PYTHON%" set "DATSAN_PYTHON=python"
"%DATSAN_PYTHON%" -B -X utf8 "%~dp0..\harness\verify.py" %*
exit /b %errorlevel%
