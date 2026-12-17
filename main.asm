; ===========================================================================
; CPU Scheduling Simulator - COAL Lab Semester Project, Fall 2026
; Course   : CEL324 Computer Organization and Assembly Language Lab
; University: Bahria University, Islamabad (BSCS)
; Authors  : Muhammad Umar Khan (01-134222-170), Rao Mohtshim (01-135212-081)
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
pQuantum    BYTE "  Time quantum (1-10): ",0
pSortBy     BYTE "  Sort by 1=Arrival 2=Burst 3=Priority: ",0

; jump table: one handler per menu choice, called with a scaled index
handlers    DWORD OFFSET DoAdd, OFFSET DoRandom, OFFSET DoShow, OFFSET DoSort
            DWORD OFFSET DoFCFS, OFFSET DoSJF, OFFSET DoPriority, OFFSET DoRR
            DWORD OFFSET DoCompare, OFFSET DoSave, OFFSET DoClear, OFFSET DoExit
choice      DWORD 0

.code
main PROC
    call SetupConsole
menuLoop:
    SetColor white
    call Clrscr
    call DrawHeader
    call DrawMainScreen
    call MenuSelect                     ; arrow-key menu, EAX = index 0..11
    mov  choice, eax
    SetColor white
    call Clrscr
    call DrawHeader
    MoveTo 0, 4                           ; output of the action starts here
    mov  eax, choice
    call DWORD PTR handlers[eax*4]      ; jump table with scaled index
    cmp  running, 0
    je   quit
    call PressKey
    jmp  menuLoop
quit:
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
    ret
DoFCFS ENDP

DoSJF PROC
    RequireProcs
    INVOKE RunSJF
    INVOKE ShowResults, 1
    INVOKE ShowGantt
    ret
DoSJF ENDP

DoPriority PROC
    RequireProcs
    INVOKE RunPriority
    INVOKE ShowResults, 2
    INVOKE ShowGantt
    ret
DoPriority ENDP

DoRR PROC
    RequireProcs
    INVOKE ReadRange, ADDR pQuantum, 1, 10
    mov  quantum, eax
    INVOKE RunRR, eax
    INVOKE ShowResults, 3
    INVOKE ShowGantt
    ret
DoRR ENDP

DoCompare PROC
    RequireProcs
    INVOKE CompareAll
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
