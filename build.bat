@echo off
REM Command-line build (no Visual Studio project needed).
REM Requires Visual Studio 2022 with "Desktop development with C++" and Irvine32 in C:\Irvine.
call "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvarsall.bat" x86 >nul
cd /d "%~dp0"
for %%f in (main input algos output ui data) do (
    ml /nologo /c /coff /Zi /I C:\Irvine /I . /Fo%%f.obj %%f.asm || goto :fail
)
link /nologo /subsystem:console /entry:main /safeseh:no /debug /libpath:C:\Irvine ^
     main.obj input.obj algos.obj output.obj ui.obj data.obj Irvine32.lib kernel32.lib user32.lib ^
     /out:sched.exe || goto :fail
echo.
echo Build OK - run sched.exe from a console window.
exit /b 0
:fail
echo BUILD FAILED
exit /b 1
