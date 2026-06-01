@echo off
chcp 65001 >nul
python %~dp0check_app_clean.py APP
exit /b %ERRORLEVEL%
