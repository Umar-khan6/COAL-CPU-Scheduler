; ===========================================================================
; CPU Scheduling Simulator - COAL Lab Semester Project, Fall 2026
; Course   : CEL324 Computer Organization and Assembly Language Lab
; University: Bahria University, Islamabad (BSCS)
; Author   : Muhammad Umar Khan   Enrollment: 01-134222-170
; GitHub   : https://github.com/Umar-khan6/COAL-CPU-Scheduler
;
; Simulates FCFS, SJF, Priority and Round Robin scheduling, draws a coloured
; Gantt chart, computes waiting/turnaround averages with the FPU, compares
; all algorithms and saves a report file.
; Build: Visual Studio + MASM32 + Irvine32 (see README.txt)
; ===========================================================================
INCLUDE sched.inc

RequireProcs MACRO
    cmp  procCount, 0
    jne  @F
    PrintStr msgNone
    ret
@@:
ENDM

.data
running     DWORD 1
msgNone     BYTE "  Add or generate some processes first.",0Dh,0Ah,0
pChoice     BYTE 0Dh,0Ah,"Enter your choice: ",0
pQuantum    BYTE "  Time quantum (1-10): ",0
pSortBy     BYTE "  Sort by 1=Arrival 2=Burst 3=Priority: ",0

menuText    BYTE 0Dh,0Ah
            BYTE "=========== CPU SCHEDULING SIMULATOR ===========",0Dh,0Ah
            BYTE "  1. Add a process",0Dh,0Ah
            BYTE "  2. Generate random processes (LCG)",0Dh,0Ah
            BYTE "  3. Show process table",0Dh,0Ah
            BYTE "  4. Sort process table",0Dh,0Ah
            BYTE "  5. Run FCFS",0Dh,0Ah
            BYTE "  6. Run SJF (non-preemptive)",0Dh,0Ah
            BYTE "  7. Run Priority (non-preemptive)",0Dh,0Ah
            BYTE "  8. Run Round Robin",0Dh,0Ah
            BYTE "  9. Compare all algorithms",0Dh,0Ah
            BYTE " 10. Save last result to file",0Dh,0Ah
            BYTE " 11. Clear all processes",0Dh,0Ah
            BYTE "  0. Exit",0Dh,0Ah
            BYTE "================================================",0

; jump table: one handler per menu choice, called with a scaled index
handlers    DWORD OFFSET DoExit, OFFSET DoAdd, OFFSET DoRandom, OFFSET DoShow
            DWORD OFFSET DoSort, OFFSET DoFCFS, OFFSET DoSJF, OFFSET DoPriority
            DWORD OFFSET DoRR, OFFSET DoCompare, OFFSET DoSave, OFFSET DoClear

.code
main PROC
    call Clrscr
menuLoop:
    PrintStr menuText
    INVOKE ReadRange, ADDR pChoice, 0, 11
    call DWORD PTR handlers[eax*4]
    cmp  running, 0
    jne  menuLoop
    exit
main ENDP

DoExit PROC
    mov  running, 0
    ret
DoExit ENDP

DoAdd PROC
    INVOKE AddProcess
    ret
DoAdd ENDP

DoRandom PROC
    INVOKE GenerateRandom
    INVOKE ShowProcesses
    ret
DoRandom ENDP

DoShow PROC
    INVOKE ShowProcesses
    ret
DoShow ENDP

DoSort PROC
    RequireProcs
    INVOKE ReadRange, ADDR pSortBy, 1, 3
    shl  eax, 2                         ; 1,2,3 -> offsets 4 (arrival), 8, 12
    INVOKE SortProcs, eax
    INVOKE ShowProcesses
    ret
DoSort ENDP

DoFCFS PROC
    RequireProcs
    INVOKE RunFCFS
    INVOKE ShowResults, 0
    INVOKE ShowGantt
    call WaitMsg
    ret
DoFCFS ENDP

DoSJF PROC
    RequireProcs
    INVOKE RunSJF
    INVOKE ShowResults, 1
    INVOKE ShowGantt
    call WaitMsg
    ret
DoSJF ENDP

DoPriority PROC
    RequireProcs
    INVOKE RunPriority
    INVOKE ShowResults, 2
    INVOKE ShowGantt
    call WaitMsg
    ret
DoPriority ENDP

DoRR PROC
    RequireProcs
    INVOKE ReadRange, ADDR pQuantum, 1, 10
    mov  quantum, eax
    INVOKE RunRR, eax
    INVOKE ShowResults, 3
    INVOKE ShowGantt
    call WaitMsg
    ret
DoRR ENDP

DoCompare PROC
    RequireProcs
    INVOKE CompareAll
    call WaitMsg
    ret
DoCompare ENDP

DoSave PROC
    INVOKE SaveReport
    ret
DoSave ENDP

DoClear PROC
    INVOKE ClearProcesses
    ret
DoClear ENDP

END main
