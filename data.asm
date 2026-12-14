; ===========================================================================
; data.asm - global data shared by every module
; ===========================================================================
INCLUDE sched.inc

.data
procs       BYTE MAX_PROCS * PROC_SIZE DUP(0)   ; array of PCB structures
procCount   DWORD 0
timeline    DWORD MAX_TIME + 1 DUP(0)
totalTime   DWORD 0
quantum     DWORD 2
lcgSeed     DWORD 12345
lastAlgo    DWORD 0
lastValid   DWORD 0
cmpTable    DWORD 8 DUP(0)                      ; 4 algorithms x 2 values

; string table: a 2-D array of characters, 4 rows x 16 columns
algoNames   BYTE "FCFS",        12 DUP(0)
            BYTE "SJF",         13 DUP(0)
            BYTE "Priority",     8 DUP(0)
            BYTE "Round Robin",  5 DUP(0)

END
