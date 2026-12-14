@echo off
REM Builds the native Windows GUI version -> sched_gui.exe
REM Needs Visual Studio 2022 (C++ workload) and Irvine32's include folder in C:\Irvine
REM (only algos.asm / data.asm include it; the GUI itself uses plain Win32).
call "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvarsall.bat" x86 >nul
cd /d "%~dp0"
ml /nologo /c /coff /Zi /Fogui.obj gui.asm || goto :fail
ml /nologo /c /coff /Zi /I C:\Irvine /I . /Fogalgos.obj algos.asm || goto :fail
ml /nologo /c /coff /Zi /I C:\Irvine /I . /Fogdata.obj data.asm || goto :fail
link /nologo /subsystem:windows /safeseh:no /debug gui.obj galgos.obj gdata.obj kernel32.lib user32.lib gdi32.lib /out:sched_gui.exe || goto :fail
echo.
echo Build OK - run sched_gui.exe
exit /b 0
:fail
echo BUILD FAILED
exit /b 1
