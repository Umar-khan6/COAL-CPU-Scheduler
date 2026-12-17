CPU Scheduling Simulator  (32-bit x86 MASM, Irvine32)
Group: Muhammad Umar Khan (01-134222-170) and Rao Mohtshim (01-135212-081) - CEL324 COAL Lab, Fall 2026

FILES
  main.asm    menu + jump-table dispatch
  input.asm   validated input, process creation, linear congruential RNG
  algos.asm   FCFS, SJF, Priority, Round Robin, bubble sort
  output.asm  tables, proportional Gantt chart, FPU averages, comparison, file report
  ui.asm      text-mode GUI: framed panels, arrow-key menu, live process panel
  data.asm    shared global data
  sched.inc   constants, PCB struct, macros, EXTERNDEFs, PROTOs

BUILD (Visual Studio 2019/2022 with the Irvine32 MASM project template)
  1. Create a new Irvine32 / MASM project (or copy a working one).
  2. Right-click project > Build Dependencies > Build Customizations > tick masm.
  3. Add all six .asm files to the project; keep sched.inc in the same folder.
  4. Make sure Project > Properties > Linker > System > SubSystem = Console.
  5. Set the Irvine32 include/lib paths exactly as in your lab template.
  6. Build > Run (Ctrl+F5).

If your template's Irvine32.inc does not contain ".model flat,stdcall", add
    .386
    .model flat,stdcall
    .stack 4096
above "INCLUDE Irvine32.inc" in sched.inc.

SUGGESTED TEST (textbook case)
  P1 arrival 0 burst 5 prio 2 | P2 arrival 1 burst 3 prio 1 | P3 arrival 2 burst 8 prio 4
  FCFS  avg wait = 3.33, avg turnaround = 8.67

WINDOWS GUI VERSION (native window with buttons)
  gui.asm  - Win32 window, controls and GDI drawing. Reuses algos.asm + data.asm.
  Build:   build_gui.bat   ->  sched_gui.exe   (double-click it to run)
  The console version is built with build.bat -> sched.exe.
