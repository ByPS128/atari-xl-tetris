@echo off
setlocal
call "%~dp0make.bat"
if errorlevel 1 exit /b %errorlevel%
if not defined ATARI_EMULATOR set "ATARI_EMULATOR=Altirra64.exe"
"%ATARI_EMULATOR%" "%~dp0tetris.xex"
exit /b %errorlevel%
