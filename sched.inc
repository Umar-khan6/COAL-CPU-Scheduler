; ===========================================================================
; sched.inc - shared include file for the CPU Scheduling Simulator
; Authors : Muhammad Umar Khan (01-134222-170), Rao Mohtshim (01-135212-081)
; Holds: constants, the PCB structure, macros, shared data and all PROTOs.
; ===========================================================================
INCLUDE Irvine32.inc

; ---------------------------------------------------------------- constants
MAX_PROCS   = 8            ; maximum number of processes
MAX_TIME    = 255          ; timeline length (arrival <= 20, burst <= 20)
GANTT_COLS  = 74           ; max characters of Gantt chart per console row
MENU_COUNT  = 12           ; items in the main menu

; colour attributes: foreground + background*16
ATTR_HEAD   = white + (blue * 16)
ATTR_SUB    = lightCyan + (blue * 16)
ATTR_SEL    = black + (lightCyan * 16)
ATTR_STATUS = black + (lightGray * 16)
ATTR_BOX    = lightCyan
DEBUG       = 0            ; 1 = enable DbgMsg output (conditional assembly)

; ------------------------------------------------- process control block
PCB STRUCT
    pid     DWORD ?        ; offset  0
    arrival DWORD ?        ; offset  4
    burst   DWORD ?        ; offset  8
    prio    DWORD ?        ; offset 12  (lower number = higher priority)
    remain  DWORD ?        ; offset 16
    finish  DWORD ?        ; offset 20
    waitT   DWORD ?        ; offset 24
    turnT   DWORD ?        ; offset 28
PCB ENDS

PROC_SIZE   = SIZEOF PCB
PROC_SHIFT  = 5            ; 2^5 = 32 = PROC_SIZE
.ERRNZ PROC_SIZE - 32

; field offsets (used as "key" parameters: base + index addressing)
FLD_ARRIVAL = 4
FLD_BURST   = 8
FLD_PRIO    = 12
FLD_FINISH  = 20
FLD_WAIT    = 24
FLD_TURN    = 28

; ------------------------------------------------------------------ macros
PrintStr MACRO txt
    push edx
    mov  edx, OFFSET txt
    call WriteString
    pop  edx
ENDM

SetColor MACRO c
    push eax
    mov  eax, c
    call SetTextColor
    pop  eax
ENDM

MoveTo MACRO x, y                     ; move the cursor to column x, row y
    push edx
    mov  dl, x
    mov  dh, y
    call Gotoxy
    pop  edx
ENDM

DbgMsg MACRO txt
IF DEBUG
    PrintStr txt
ENDIF
ENDM

; ------------------------------------------------------------- shared data
; (defined in data.asm)
EXTERNDEF procs:BYTE          ; MAX_PROCS * PROC_SIZE bytes
EXTERNDEF procCount:DWORD
EXTERNDEF timeline:DWORD      ; pid running at each time unit (0 = idle)
EXTERNDEF totalTime:DWORD
EXTERNDEF quantum:DWORD
EXTERNDEF lcgSeed:DWORD
EXTERNDEF lastAlgo:DWORD
EXTERNDEF lastValid:DWORD
EXTERNDEF cmpTable:DWORD      ; 4 x 2 table: [algo][avgWait*100, avgTurn*100]
EXTERNDEF algoNames:BYTE      ; 4 rows x 16 bytes
EXTERNDEF pidColor:BYTE       ; console colour per pid (output.asm)

; --------------------------------------------------------------- prototypes
; input.asm
ReadRange       PROTO, prompt:PTR BYTE, lo:DWORD, hi:DWORD
LcgNext         PROTO, limit:DWORD
AddProcess      PROTO
GenerateRandom  PROTO
ClearProcesses  PROTO
; algos.asm
ResetSim        PROTO
ComputeStats    PROTO
RunNonPre       PROTO, keyOff:DWORD
EnqueueArrived  PROTO, now:DWORD
RunFCFS         PROTO
RunSJF          PROTO
RunPriority     PROTO
RunRR           PROTO, qtm:DWORD
SortProcs       PROTO, fieldOff:DWORD
; output.asm
ShowProcesses   PROTO
ShowResults     PROTO, algoIdx:DWORD
ShowGantt       PROTO
GanttPass       PROTO, mode:DWORD, startT:DWORD
DrawCell        PROTO, pid:DWORD, w:DWORD
PrintLeft       PROTO, n:DWORD, w:DWORD
PrintPad        PROTO
PrintAlgoName   PROTO
AverageX100     PROTO, fieldOff:DWORD
PrintX100       PROTO, value:DWORD
StoreCompare    PROTO, algoIdx:DWORD
UtilPercent     PROTO
CompareAll      PROTO
SaveReport      PROTO
BufStr          PROTO, src:PTR BYTE
BufNum          PROTO, n:DWORD
BufX100         PROTO, value:DWORD
; ui.asm
SetupConsole    PROTO
ReadKeyVK       PROTO
PressKey        PROTO
HideCursor      PROTO
ShowCursor      PROTO
DrawBox         PROTO, px:DWORD, py:DWORD, pw:DWORD, ph:DWORD
FillBar         PROTO, row:DWORD, attr:DWORD, txt:PTR BYTE
DrawHeader      PROTO
DrawInfo        PROTO
DrawMenuItems   PROTO
DrawMainScreen  PROTO
MenuSelect      PROTO
