; ===========================================================================
; gui.asm - native Windows GUI front end for the CPU Scheduling Simulator
; Course   : CEL324 COAL Lab, Bahria University Islamabad - Fall 2026
; Author   : Muhammad Umar Khan   Enrollment: 01-134222-170
; GitHub   : https://github.com/Umar-khan6/COAL-CPU-Scheduler
;
; A real window (RegisterClassEx / CreateWindowEx / message loop / WndProc)
; with buttons, edit boxes and GDI drawing for the process table, a coloured
; Gantt chart and a bar chart comparing the algorithms. It reuses the same
; scheduling engine (algos.asm + data.asm) as the console version.
; Build with build_gui.bat  ->  sched_gui.exe
; ===========================================================================
.386
.model flat, stdcall

; ------------------------------------------------------------ engine (algos.asm / data.asm)
RunFCFS     PROTO
RunSJF      PROTO
RunPriority PROTO
RunRR       PROTO, qtm:DWORD
EXTERNDEF procs:BYTE
EXTERNDEF procCount:DWORD
EXTERNDEF timeline:DWORD
EXTERNDEF totalTime:DWORD
EXTERNDEF quantum:DWORD
EXTERNDEF algoNames:BYTE

; ------------------------------------------------------------ Win32 prototypes
GetModuleHandleA PROTO :DWORD
ExitProcess      PROTO :DWORD
GetTickCount     PROTO
lstrlenA         PROTO :DWORD
lstrcatA         PROTO :DWORD, :DWORD
CreateFileA      PROTO :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD
WriteFile        PROTO :DWORD, :DWORD, :DWORD, :DWORD, :DWORD
CloseHandle      PROTO :DWORD
RegisterClassExA PROTO :DWORD
CreateWindowExA  PROTO :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD
ShowWindow       PROTO :DWORD, :DWORD
UpdateWindow     PROTO :DWORD
GetMessageA      PROTO :DWORD, :DWORD, :DWORD, :DWORD
TranslateMessage PROTO :DWORD
DispatchMessageA PROTO :DWORD
PostQuitMessage  PROTO :DWORD
DefWindowProcA   PROTO :DWORD, :DWORD, :DWORD, :DWORD
LoadCursorA      PROTO :DWORD, :DWORD
BeginPaint       PROTO :DWORD, :DWORD
EndPaint         PROTO :DWORD, :DWORD
GetDlgItemInt    PROTO :DWORD, :DWORD, :DWORD, :DWORD
InvalidateRect   PROTO :DWORD, :DWORD, :DWORD
MessageBoxA      PROTO :DWORD, :DWORD, :DWORD, :DWORD
FillRect         PROTO :DWORD, :DWORD, :DWORD
FrameRect        PROTO :DWORD, :DWORD, :DWORD
SendMessageA     PROTO :DWORD, :DWORD, :DWORD, :DWORD
PostMessageA     PROTO :DWORD, :DWORD, :DWORD, :DWORD
SetDlgItemTextA  PROTO :DWORD, :DWORD, :DWORD
wsprintfA        PROTO C :DWORD, :VARARG
CreateSolidBrush PROTO :DWORD
DeleteObject     PROTO :DWORD
SelectObject     PROTO :DWORD, :DWORD
SetTextColor     PROTO :DWORD, :DWORD
SetBkMode        PROTO :DWORD, :DWORD
TextOutA         PROTO :DWORD, :DWORD, :DWORD, :DWORD, :DWORD
CreateFontA      PROTO :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD
GetStockObject   PROTO :DWORD

; ------------------------------------------------------------ constants
WS_CHILD        = 40000000h
WS_VISIBLE      = 10000000h
WS_TABSTOP      = 00010000h
WS_BORDER       = 00800000h
WS_MAINWND      = 00CA0000h             ; caption + sysmenu + minimize box
ES_NUMBER       = 2000h
WS_EX_CLIENTEDGE = 200h
WM_CREATE       = 01h
WM_DESTROY      = 02h
WM_PAINT        = 0Fh
WM_SETFONT      = 30h
WM_COMMAND      = 111h
WM_CTLCOLORSTATIC = 138h

OFF_PID  = 0
OFF_ARR  = 4
OFF_BST  = 8
OFF_PRI  = 12
OFF_REM  = 16
OFF_FIN  = 20
OFF_WAIT = 24
OFF_TURN = 28
PROC_SIZE = 32

IDC_ARR = 101
IDC_BST = 102
IDC_PRI = 103
IDC_CNT = 104
IDC_QTM = 105
IDB_ADD = 201
IDB_RND = 202
IDB_CLR = 203
IDB_FCFS = 211
IDB_SJF  = 212
IDB_PRIO = 213
IDB_RR   = 214
IDB_CMP  = 215
IDB_SAVE = 216

PANEL_X = 250                           ; left edge of the drawing area

; colours (COLORREF = R + G*256 + B*65536)
CLR_P1   = 0   or (120 shl 8) or (215 shl 16)
CLR_P2   = 16  or (124 shl 8) or (16  shl 16)
CLR_P3   = 216 or (59  shl 8) or (1   shl 16)
CLR_P4   = 136 or (23  shl 8) or (152 shl 16)
CLR_P5   = 0   or (153 shl 8) or (188 shl 16)
CLR_P6   = 196 or (43  shl 8) or (28  shl 16)
CLR_P7   = 140 or (110 shl 8) or (0   shl 16)
CLR_P8   = 90  or (90  shl 8) or (110 shl 16)
CLR_IDLE = 200 or (200 shl 8) or (205 shl 16)
CLR_TEXT = 32  or (32  shl 8) or (40  shl 16)
CLR_GRAY = 110 or (110 shl 8) or (120 shl 16)
CLR_WHITE = 0FFFFFFh
CLR_BG   = 245 or (247 shl 8) or (250 shl 16)
CLR_BAR1 = 0   or (120 shl 8) or (215 shl 16)
CLR_BAR2 = 255 or (140 shl 8) or (0   shl 16)
CLR_TITLE = 31 or (56  shl 8) or (100 shl 16)
CLR_SEP  = 215 or (218 shl 8) or (226 shl 16)

; ------------------------------------------------------------ structures
WNDCLASSEXX STRUCT
    cbSize        DWORD ?
    style         DWORD ?
    lpfnWndProc   DWORD ?
    cbClsExtra    DWORD ?
    cbWndExtra    DWORD ?
    hInstance     DWORD ?
    hIcon         DWORD ?
    hCursor       DWORD ?
    hbrBackground DWORD ?
    lpszMenuName  DWORD ?
    lpszClassName DWORD ?
    hIconSm       DWORD ?
WNDCLASSEXX ENDS

MSGX STRUCT
    hwnd    DWORD ?
    message DWORD ?
    wParam  DWORD ?
    lParam  DWORD ?
    time    DWORD ?
    ptx     DWORD ?
    pty     DWORD ?
MSGX ENDS

RECTX STRUCT
    left    DWORD ?
    top     DWORD ?
    right   DWORD ?
    bottom  DWORD ?
RECTX ENDS

PAINTSTRUCTX STRUCT
    hdc      DWORD ?
    fErase   DWORD ?
    rcPaint  RECTX <>
    fRestore DWORD ?
    fIncUpd  DWORD ?
    rgbRes   BYTE 32 DUP(?)
PAINTSTRUCTX ENDS

; ------------------------------------------------------------ data
.data
szClass     BYTE "CoalSchedWindow",0
szTitle     BYTE "CPU Scheduling Simulator - COAL Project",0
szButton    BYTE "BUTTON",0
szEdit      BYTE "EDIT",0
szStatic    BYTE "STATIC",0
szUiFont    BYTE "Segoe UI",0
szMonoFont  BYTE "Consolas",0
szReportFile BYTE "schedule_report_gui.txt",0

tAppName    BYTE "CPU SCHEDULING SIMULATOR",0
tAuthor     BYTE "M. Umar Khan | 01-134222-170",0
tAddSec     BYTE "Add a process",0
tArr        BYTE "Arrival (0-20)",0
tBst        BYTE "Burst (1-20)",0
tPri        BYTE "Priority (1-9)",0
tAdd        BYTE "Add process",0
tRndSec     BYTE "Random processes (LCG)",0
tCount      BYTE "Count (1-8)",0
tRnd        BYTE "Generate random",0
tClr        BYTE "Clear all",0
tRunSec     BYTE "Run algorithm",0
tFcfs       BYTE "FCFS",0
tSjf        BYTE "SJF",0
tPrio       BYTE "Priority",0
tRr         BYTE "Round Robin",0
tQuant      BYTE "Quantum (1-10)",0
tCmp        BYTE "Compare all",0
tSave       BYTE "Save full report",0
tDef0       BYTE "0",0
tDef5       BYTE "5",0
tDef1       BYTE "1",0
tDef2       BYTE "2",0

szBad       BYTE "Please enter a whole number inside the range shown in the label.",0
szFull      BYTE "The process table is full (maximum 8 processes).",0
szNone      BYTE "Add or generate some processes first.",0
szFirst     BYTE "Run one algorithm first, then save its report.",0
szSaved     BYTE "Full report (all 4 algorithms + comparison) saved to schedule_report_gui.txt in the program folder.",0
szSaveFail  BYTE "Could not create the report file.",0

tProcTitle  BYTE "Processes",0
tHdrBasic   BYTE "PID   Arr   Bst   Pri",0
tHdrFull    BYTE "PID   Arr   Bst   Pri    Fin   Wait   Turn",0
tEmpty      BYTE "No processes yet - add one on the left.",0
tGantt      BYTE "Gantt chart",0
tCompTitle  BYTE "Algorithm comparison",0
tLegend     BYTE "Blue = average waiting time      Orange = average turnaround time",0

fmtBasic    BYTE "P%d   %4d  %4d  %4d",0
fmtFull     BYTE "P%d   %4d  %4d  %4d   %4d  %5d  %5d",0
fmtStats    BYTE "%s   |   avg waiting %d.%02d   |   avg turnaround %d.%02d   |   CPU utilisation %d%%",0
fmtP        BYTE "P%d",0
fmtNum      BYTE "%d",0
fmtVal      BYTE "%d.%02d",0
fmtBest     BYTE "Best algorithm (lowest average waiting time): %s",0
fmtRepHead  BYTE "CPU Scheduling Simulator - full report",0Dh,0Ah,"Round Robin quantum: %d",0Dh,0Ah,0Dh,0Ah,0
fmtRepAlgo  BYTE "=== %s ===",0Dh,0Ah,0
fmtRepCmpH  BYTE 0Dh,0Ah,"=== Comparison ===",0Dh,0Ah,"Algorithm        Avg waiting   Avg turnaround",0Dh,0Ah,0
fmtRepCmpR  BYTE "%-14s  %5d.%02d       %5d.%02d",0Dh,0Ah,0
fmtRepBest  BYTE 0Dh,0Ah,"Best algorithm (lowest average waiting time): %s",0Dh,0Ah,0
fmtRepRow   BYTE "P%d  arrival %d  burst %d  priority %d  finish %d  waiting %d  turnaround %d",0Dh,0Ah,0
fmtRepAvg   BYTE 0Dh,0Ah,"Average waiting time    : %d.%02d",0Dh,0Ah,"Average turnaround time : %d.%02d",0Dh,0Ah,0

pidClr      DWORD CLR_P1, CLR_P2, CLR_P3, CLR_P4, CLR_P5, CLR_P6, CLR_P7, CLR_P8

hundred     DWORD 100
hInst       DWORD 0
hMain       DWORD 0
hBgBrush    DWORD 0
hDark       DWORD 0
hUi         DWORD 0
hUiB        DWORD 0
hTitleF     DWORD 0
hMono       DWORD 0
gSeed       DWORD 12345
showMode    DWORD 0                     ; 0 = nothing, 1 = single run, 2 = comparison
curAlgo     DWORD 0
cmpW        DWORD 4 DUP(0)              ; average waiting time * 100 per algorithm
cmpT        DWORD 4 DUP(0)              ; average turnaround * 100 per algorithm
rcPanel     RECTX <PANEL_X - 8, 0, 1000, 700>
buf         BYTE 256 DUP(0)
tmpBuf      BYTE 256 DUP(0)
rptBuf      BYTE 8192 DUP(0)

.code

; ---------------------------------------------------------------------------
; Rnd - own linear congruential generator, returns a value in [0, lim)
; ---------------------------------------------------------------------------
Rnd PROC USES ebx edx, lim:DWORD
    mov  eax, gSeed
    mov  ebx, 1103515245
    mul  ebx
    add  eax, 12345
    mov  gSeed, eax
    shr  eax, 16
    xor  edx, edx
    div  lim
    mov  eax, edx
    ret
Rnd ENDP

; ---------------------------------------------------------------------------
; AvgX100 - (sum of the PCB field at offset off) * 100 / procCount via the FPU
; ---------------------------------------------------------------------------
AvgX100 PROC USES ebx ecx esi, off:DWORD
    LOCAL sum:DWORD, res:DWORD
    mov  sum, 0
    mov  esi, OFFSET procs
    mov  ecx, procCount
    mov  ebx, off
av1:
    mov  eax, [esi + ebx]
    add  sum, eax
    add  esi, PROC_SIZE
    loop av1
    fild  sum
    fimul hundred
    fild  procCount
    fdivp st(1), st
    fistp res
    mov  eax, res
    ret
AvgX100 ENDP

Refresh PROC
    INVOKE InvalidateRect, hMain, ADDR rcPanel, 1
    ret
Refresh ENDP

Txt PROC hdc:DWORD, x:DWORD, y:DWORD, pText:DWORD
    INVOKE lstrlenA, pText
    INVOKE TextOutA, hdc, x, y, pText, eax
    ret
Txt ENDP

; ---------------------------------------------------------------------------
; Controls
; ---------------------------------------------------------------------------
MakeCtl PROC exStyle:DWORD, pClass:DWORD, pText:DWORD, style:DWORD, x:DWORD, y:DWORD, w:DWORD, h:DWORD, id:DWORD, font:DWORD
    INVOKE CreateWindowExA, exStyle, pClass, pText, style, x, y, w, h, hMain, id, hInst, 0
    push eax
    INVOKE SendMessageA, eax, WM_SETFONT, font, 1
    pop  eax
    ret
MakeCtl ENDP

BuildUI PROC
    ; static texts
    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tAppName, WS_CHILD or WS_VISIBLE, 15, 10, 225, 26, 0, hUiB
    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tAuthor, WS_CHILD or WS_VISIBLE, 15, 38, 225, 20, 0, hUi
    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tAddSec, WS_CHILD or WS_VISIBLE, 15, 70, 220, 22, 0, hUiB
    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tArr, WS_CHILD or WS_VISIBLE, 15, 104, 120, 22, 0, hUi
    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tBst, WS_CHILD or WS_VISIBLE, 15, 136, 120, 22, 0, hUi
    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tPri, WS_CHILD or WS_VISIBLE, 15, 168, 120, 22, 0, hUi
    ; inputs
    INVOKE MakeCtl, WS_EX_CLIENTEDGE, ADDR szEdit, ADDR tDef0, WS_CHILD or WS_VISIBLE or WS_TABSTOP or ES_NUMBER, 140, 100, 80, 26, IDC_ARR, hUi
    INVOKE MakeCtl, WS_EX_CLIENTEDGE, ADDR szEdit, ADDR tDef5, WS_CHILD or WS_VISIBLE or WS_TABSTOP or ES_NUMBER, 140, 132, 80, 26, IDC_BST, hUi
    INVOKE MakeCtl, WS_EX_CLIENTEDGE, ADDR szEdit, ADDR tDef1, WS_CHILD or WS_VISIBLE or WS_TABSTOP or ES_NUMBER, 140, 164, 80, 26, IDC_PRI, hUi
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tAdd, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 15, 204, 205, 34, IDB_ADD, hUiB

    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tRndSec, WS_CHILD or WS_VISIBLE, 15, 258, 220, 22, 0, hUiB
    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tCount, WS_CHILD or WS_VISIBLE, 15, 292, 120, 22, 0, hUi
    INVOKE MakeCtl, WS_EX_CLIENTEDGE, ADDR szEdit, ADDR tDef5, WS_CHILD or WS_VISIBLE or WS_TABSTOP or ES_NUMBER, 140, 288, 80, 26, IDC_CNT, hUi
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tRnd, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 15, 322, 205, 34, IDB_RND, hUi
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tClr, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 15, 364, 205, 34, IDB_CLR, hUi

    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tRunSec, WS_CHILD or WS_VISIBLE, 15, 418, 220, 22, 0, hUiB
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tFcfs, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 15, 450, 100, 34, IDB_FCFS, hUiB
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tSjf, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 120, 450, 100, 34, IDB_SJF, hUiB
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tPrio, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 15, 490, 100, 34, IDB_PRIO, hUiB
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tRr, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 120, 490, 100, 34, IDB_RR, hUiB
    INVOKE MakeCtl, 0, ADDR szStatic, ADDR tQuant, WS_CHILD or WS_VISIBLE, 15, 540, 120, 22, 0, hUi
    INVOKE MakeCtl, WS_EX_CLIENTEDGE, ADDR szEdit, ADDR tDef2, WS_CHILD or WS_VISIBLE or WS_TABSTOP or ES_NUMBER, 140, 536, 80, 26, IDC_QTM, hUi
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tCmp, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 15, 572, 205, 34, IDB_CMP, hUiB
    INVOKE MakeCtl, 0, ADDR szButton, ADDR tSave, WS_CHILD or WS_VISIBLE or WS_TABSTOP, 15, 612, 205, 34, IDB_SAVE, hUi
    ret
BuildUI ENDP

; GetField - read a numeric edit box and validate lo..hi; EAX = value or -1
GetField PROC USES ebx, id:DWORD, lo:DWORD, hi:DWORD
    LOCAL ok:DWORD
    mov  ok, 0
    INVOKE GetDlgItemInt, hMain, id, ADDR ok, 0
    mov  ebx, eax
    cmp  ok, 0
    je   bad
    cmp  ebx, lo
    jb   bad
    cmp  ebx, hi
    ja   bad
    mov  eax, ebx
    ret
bad:
    INVOKE MessageBoxA, hMain, ADDR szBad, ADDR szTitle, 30h
    mov  eax, -1
    ret
GetField ENDP

; ---------------------------------------------------------------------------
; Command handlers
; ---------------------------------------------------------------------------
DoAdd PROC USES ebx esi
    LOCAL a:DWORD, b:DWORD, p:DWORD
    cmp  procCount, 8
    jb   room
    INVOKE MessageBoxA, hMain, ADDR szFull, ADDR szTitle, 30h
    ret
room:
    INVOKE GetField, IDC_ARR, 0, 20
    cmp  eax, -1
    je   quit
    mov  a, eax
    INVOKE GetField, IDC_BST, 1, 20
    cmp  eax, -1
    je   quit
    mov  b, eax
    INVOKE GetField, IDC_PRI, 1, 9
    cmp  eax, -1
    je   quit
    mov  p, eax
    mov  eax, procCount
    shl  eax, 5                         ; * PROC_SIZE
    mov  esi, OFFSET procs
    add  esi, eax
    inc  procCount
    mov  eax, procCount
    mov  [esi + OFF_PID], eax
    mov  eax, a
    mov  [esi + OFF_ARR], eax
    mov  eax, b
    mov  [esi + OFF_BST], eax
    mov  [esi + OFF_REM], eax
    mov  eax, p
    mov  [esi + OFF_PRI], eax
    mov  showMode, 0
    call Refresh
quit:
    ret
DoAdd ENDP

ClearAll PROC USES eax ecx edi
    cld
    mov  edi, OFFSET procs
    mov  ecx, 64
    xor  eax, eax
    rep  stosd
    mov  procCount, 0
    mov  showMode, 0
    ret
ClearAll ENDP

DoClear PROC
    call ClearAll
    call Refresh
    ret
DoClear ENDP

DoRandom PROC USES ebx esi edi
    LOCAL n:DWORD
    INVOKE GetField, IDC_CNT, 1, 8
    cmp  eax, -1
    je   quit
    mov  n, eax
    call ClearAll
    INVOKE GetTickCount
    mov  gSeed, eax                     ; seed from the system clock
    mov  esi, OFFSET procs
    mov  edi, 1                         ; pid
fill:
    cmp  edi, n
    ja   done
    mov  [esi + OFF_PID], edi
    INVOKE Rnd, 8
    mov  [esi + OFF_ARR], eax
    INVOKE Rnd, 10
    inc  eax
    mov  [esi + OFF_BST], eax
    mov  [esi + OFF_REM], eax
    INVOKE Rnd, 5
    inc  eax
    mov  [esi + OFF_PRI], eax
    add  esi, PROC_SIZE
    inc  edi
    jmp  fill
done:
    mov  eax, n
    mov  procCount, eax
    call Refresh
quit:
    ret
DoRandom ENDP

DoRun PROC idx:DWORD
    cmp  procCount, 0
    jne  have
    INVOKE MessageBoxA, hMain, ADDR szNone, ADDR szTitle, 40h
    ret
have:
    cmp  idx, 3
    jne  go
    INVOKE GetField, IDC_QTM, 1, 10
    cmp  eax, -1
    je   quit
    mov  quantum, eax
go:
    mov  eax, idx
    cmp  eax, 0
    jne  r1
    INVOKE RunFCFS
    jmp  ran
r1:
    cmp  eax, 1
    jne  r2
    INVOKE RunSJF
    jmp  ran
r2:
    cmp  eax, 2
    jne  r3
    INVOKE RunPriority
    jmp  ran
r3:
    INVOKE RunRR, quantum
ran:
    mov  eax, idx
    mov  curAlgo, eax
    mov  showMode, 1
    call Refresh
quit:
    ret
DoRun ENDP

DoCompare PROC USES ebx
    cmp  procCount, 0
    jne  have
    INVOKE MessageBoxA, hMain, ADDR szNone, ADDR szTitle, 40h
    ret
have:
    INVOKE GetField, IDC_QTM, 1, 10
    cmp  eax, -1
    je   quit
    mov  quantum, eax
    INVOKE RunFCFS
    xor  ebx, ebx
    call StoreCmp
    INVOKE RunSJF
    mov  ebx, 1
    call StoreCmp
    INVOKE RunPriority
    mov  ebx, 2
    call StoreCmp
    INVOKE RunRR, quantum
    mov  ebx, 3
    call StoreCmp
    mov  showMode, 2
    call Refresh
quit:
    ret
DoCompare ENDP

StoreCmp PROC USES eax                  ; EBX = algorithm index
    INVOKE AvgX100, OFF_WAIT
    mov  cmpW[ebx*4], eax
    INVOKE AvgX100, OFF_TURN
    mov  cmpT[ebx*4], eax
    ret
StoreCmp ENDP

; RunByIdx - run algorithm 0 FCFS, 1 SJF, 2 Priority, 3 Round Robin
RunByIdx PROC idx:DWORD
    mov  eax, idx
    cmp  eax, 0
    jne  rb1
    INVOKE RunFCFS
    ret
rb1:
    cmp  eax, 1
    jne  rb2
    INVOKE RunSJF
    ret
rb2:
    cmp  eax, 2
    jne  rb3
    INVOKE RunPriority
    ret
rb3:
    INVOKE RunRR, quantum
    ret
RunByIdx ENDP

; DoSave - runs ALL four algorithms and writes one report: a section per
; algorithm, then the comparison table and the best algorithm.
DoSave PROC USES ebx esi edi
    LOCAL hFile:DWORD, written:DWORD, w1:DWORD, w2:DWORD, t1:DWORD, t2:DWORD, best:DWORD, bestVal:DWORD
    cmp  procCount, 0
    jne  have
    INVOKE MessageBoxA, hMain, ADDR szNone, ADDR szTitle, 40h
    ret
have:
    INVOKE GetField, IDC_QTM, 1, 10
    cmp  eax, -1
    je   quit
    mov  quantum, eax
    INVOKE wsprintfA, ADDR rptBuf, ADDR fmtRepHead, quantum
    xor  edi, edi                       ; EDI = algorithm index
algoLoop:
    INVOKE RunByIdx, edi
    mov  ebx, edi
    call StoreCmp                       ; keep its averages for the comparison table
    mov  eax, edi
    shl  eax, 4
    add  eax, OFFSET algoNames
    INVOKE wsprintfA, ADDR tmpBuf, ADDR fmtRepAlgo, eax
    INVOKE lstrcatA, ADDR rptBuf, ADDR tmpBuf
    mov  esi, OFFSET procs
    xor  ebx, ebx
srow:
    cmp  ebx, procCount
    jae  rowsDone
    INVOKE wsprintfA, ADDR tmpBuf, ADDR fmtRepRow, DWORD PTR [esi + OFF_PID], DWORD PTR [esi + OFF_ARR], DWORD PTR [esi + OFF_BST], DWORD PTR [esi + OFF_PRI], DWORD PTR [esi + OFF_FIN], DWORD PTR [esi + OFF_WAIT], DWORD PTR [esi + OFF_TURN]
    INVOKE lstrcatA, ADDR rptBuf, ADDR tmpBuf
    add  esi, PROC_SIZE
    inc  ebx
    jmp  srow
rowsDone:
    mov  eax, cmpW[edi*4]
    xor  edx, edx
    mov  ecx, 100
    div  ecx
    mov  w1, eax
    mov  w2, edx
    mov  eax, cmpT[edi*4]
    xor  edx, edx
    mov  ecx, 100
    div  ecx
    mov  t1, eax
    mov  t2, edx
    INVOKE wsprintfA, ADDR tmpBuf, ADDR fmtRepAvg, w1, w2, t1, t2
    INVOKE lstrcatA, ADDR rptBuf, ADDR tmpBuf
    inc  edi
    cmp  edi, 4
    jb   algoLoop

    INVOKE lstrcatA, ADDR rptBuf, ADDR fmtRepCmpH
    mov  bestVal, 0FFFFFFFFh
    mov  best, 0
    xor  ebx, ebx
crow:
    mov  eax, cmpW[ebx*4]
    xor  edx, edx
    mov  ecx, 100
    div  ecx
    mov  w1, eax
    mov  w2, edx
    mov  eax, cmpT[ebx*4]
    xor  edx, edx
    mov  ecx, 100
    div  ecx
    mov  t1, eax
    mov  t2, edx
    mov  eax, ebx
    shl  eax, 4
    add  eax, OFFSET algoNames
    INVOKE wsprintfA, ADDR tmpBuf, ADDR fmtRepCmpR, eax, w1, w2, t1, t2
    INVOKE lstrcatA, ADDR rptBuf, ADDR tmpBuf
    mov  eax, cmpW[ebx*4]
    cmp  eax, bestVal
    jae  notBest
    mov  bestVal, eax
    mov  best, ebx
notBest:
    inc  ebx
    cmp  ebx, 4
    jb   crow
    mov  eax, best
    shl  eax, 4
    add  eax, OFFSET algoNames
    INVOKE wsprintfA, ADDR tmpBuf, ADDR fmtRepBest, eax
    INVOKE lstrcatA, ADDR rptBuf, ADDR tmpBuf

    INVOKE CreateFileA, ADDR szReportFile, 40000000h, 0, 0, 2, 80h, 0
    cmp  eax, -1
    je   failed
    mov  hFile, eax
    INVOKE lstrlenA, ADDR rptBuf
    mov  ebx, eax                       ; ADDR of a LOCAL uses EAX, so keep the length in EBX
    INVOKE WriteFile, hFile, ADDR rptBuf, ebx, ADDR written, 0
    INVOKE CloseHandle, hFile

    cmp  showMode, 1                    ; put the screen back the way it was
    jne  showCmp
    INVOKE RunByIdx, curAlgo
    jmp  shown
showCmp:
    mov  showMode, 2                    ; otherwise show the comparison bars
shown:
    call Refresh
    INVOKE MessageBoxA, hMain, ADDR szSaved, ADDR szTitle, 40h
    ret
failed:
    INVOKE MessageBoxA, hMain, ADDR szSaveFail, ADDR szTitle, 30h
quit:
    ret
DoSave ENDP

HandleCmd PROC id:DWORD
    mov  eax, id
    cmp  eax, IDB_ADD
    jne  c1
    call DoAdd
    ret
c1: cmp  eax, IDB_RND
    jne  c2
    call DoRandom
    ret
c2: cmp  eax, IDB_CLR
    jne  c3
    call DoClear
    ret
c3: cmp  eax, IDB_FCFS
    jne  c4
    INVOKE DoRun, 0
    ret
c4: cmp  eax, IDB_SJF
    jne  c5
    INVOKE DoRun, 1
    ret
c5: cmp  eax, IDB_PRIO
    jne  c6
    INVOKE DoRun, 2
    ret
c6: cmp  eax, IDB_RR
    jne  c7
    INVOKE DoRun, 3
    ret
c7: cmp  eax, IDB_CMP
    jne  c8
    call DoCompare
    ret
c8: cmp  eax, IDB_SAVE
    jne  c9
    call DoSave
c9: ret
HandleCmd ENDP

; ---------------------------------------------------------------------------
; Painting
; ---------------------------------------------------------------------------
PaintGantt PROC USES ebx esi edi, hdc:DWORD
    LOCAL rc:RECTX, hbr:DWORD, unit:DWORD
    INVOKE SelectObject, hdc, hTitleF
    INVOKE SetTextColor, hdc, CLR_TITLE
    INVOKE Txt, hdc, PANEL_X, 316, ADDR tGantt

    mov  eax, 700                       ; available width in pixels
    xor  edx, edx
    div  totalTime
    cmp  eax, 40
    jbe  u1
    mov  eax, 40
u1: cmp  eax, 3
    jae  u2
    mov  eax, 3
u2: mov  unit, eax

    xor  esi, esi                       ; t = start of the current segment
seg1:
    cmp  esi, totalTime
    jae  gend
    mov  ebx, timeline[esi*4]           ; pid (0 = idle)
    mov  edi, esi
find:
    inc  edi
    cmp  edi, totalTime
    jae  found
    cmp  timeline[edi*4], ebx
    je   find
found:
    mov  eax, esi                       ; block geometry
    imul eax, unit
    add  eax, PANEL_X
    mov  rc.left, eax
    mov  eax, edi
    imul eax, unit
    add  eax, PANEL_X
    mov  rc.right, eax
    mov  rc.top, 352
    mov  rc.bottom, 402

    mov  ecx, CLR_IDLE
    test ebx, ebx
    jz   paintIt
    mov  ecx, pidClr[ebx*4 - 4]
paintIt:
    INVOKE CreateSolidBrush, ecx
    mov  hbr, eax
    INVOKE FillRect, hdc, ADDR rc, hbr
    INVOKE DeleteObject, hbr
    INVOKE FrameRect, hdc, ADDR rc, hDark

    test ebx, ebx
    jz   label1
    mov  eax, edi
    sub  eax, esi
    imul eax, unit
    cmp  eax, 26                        ; only print "Pn" if the block is wide enough
    jb   label1
    INVOKE SelectObject, hdc, hUiB
    INVOKE SetTextColor, hdc, CLR_WHITE
    INVOKE wsprintfA, ADDR buf, ADDR fmtP, ebx
    mov  eax, rc.left
    add  eax, 8
    INVOKE Txt, hdc, eax, 366, ADDR buf
label1:
    INVOKE SelectObject, hdc, hUi
    INVOKE SetTextColor, hdc, CLR_TEXT
    INVOKE wsprintfA, ADDR buf, ADDR fmtNum, esi
    INVOKE Txt, hdc, rc.left, 406, ADDR buf
    mov  esi, edi
    jmp  seg1
gend:
    INVOKE wsprintfA, ADDR buf, ADDR fmtNum, totalTime
    mov  eax, totalTime
    imul eax, unit
    add  eax, PANEL_X
    INVOKE Txt, hdc, eax, 406, ADDR buf
    ret
PaintGantt ENDP

PaintCompare PROC USES ebx esi edi, hdc:DWORD
    LOCAL rc:RECTX, hbr:DWORD, maxv:DWORD, y:DWORD, best:DWORD, bestVal:DWORD
    INVOKE SelectObject, hdc, hTitleF
    INVOKE SetTextColor, hdc, CLR_TITLE
    INVOKE Txt, hdc, PANEL_X, 270, ADDR tCompTitle
    INVOKE SelectObject, hdc, hUi
    INVOKE SetTextColor, hdc, CLR_GRAY
    INVOKE Txt, hdc, PANEL_X, 300, ADDR tLegend

    mov  maxv, 1                        ; largest value, used to scale the bars
    mov  bestVal, 0FFFFFFFFh
    mov  best, 0
    xor  ebx, ebx
mx:
    mov  eax, cmpW[ebx*4]
    cmp  eax, maxv
    jbe  m1
    mov  maxv, eax
m1: mov  eax, cmpT[ebx*4]
    cmp  eax, maxv
    jbe  m2
    mov  maxv, eax
m2: mov  eax, cmpW[ebx*4]
    cmp  eax, bestVal
    jae  m3
    mov  bestVal, eax
    mov  best, ebx
m3: inc  ebx
    cmp  ebx, 4
    jb   mx

    xor  ebx, ebx
bar:
    mov  eax, ebx
    imul eax, 66
    add  eax, 336
    mov  y, eax

    INVOKE SelectObject, hdc, hMono
    INVOKE SetTextColor, hdc, CLR_TEXT
    mov  eax, ebx
    shl  eax, 4
    add  eax, OFFSET algoNames
    mov  edx, y
    add  edx, 14
    INVOKE Txt, hdc, PANEL_X, edx, eax

    ; waiting-time bar
    mov  eax, cmpW[ebx*4]
    imul eax, 380
    xor  edx, edx
    div  maxv
    add  eax, 3
    mov  esi, eax
    mov  rc.left, 400
    add  eax, 400
    mov  rc.right, eax
    mov  eax, y
    mov  rc.top, eax
    add  eax, 24
    mov  rc.bottom, eax
    INVOKE CreateSolidBrush, CLR_BAR1
    mov  hbr, eax
    INVOKE FillRect, hdc, ADDR rc, hbr
    INVOKE DeleteObject, hbr
    mov  eax, cmpW[ebx*4]
    xor  edx, edx
    mov  ecx, 100
    div  ecx
    INVOKE wsprintfA, ADDR buf, ADDR fmtVal, eax, edx
    mov  eax, rc.right
    add  eax, 8
    mov  edx, rc.top
    add  edx, 3
    INVOKE Txt, hdc, eax, edx, ADDR buf

    ; turnaround bar
    mov  eax, cmpT[ebx*4]
    imul eax, 380
    xor  edx, edx
    div  maxv
    add  eax, 3
    add  eax, 400
    mov  rc.right, eax
    mov  eax, y
    add  eax, 28
    mov  rc.top, eax
    add  eax, 24
    mov  rc.bottom, eax
    INVOKE CreateSolidBrush, CLR_BAR2
    mov  hbr, eax
    INVOKE FillRect, hdc, ADDR rc, hbr
    INVOKE DeleteObject, hbr
    mov  eax, cmpT[ebx*4]
    xor  edx, edx
    mov  ecx, 100
    div  ecx
    INVOKE wsprintfA, ADDR buf, ADDR fmtVal, eax, edx
    mov  eax, rc.right
    add  eax, 8
    mov  edx, rc.top
    add  edx, 3
    INVOKE Txt, hdc, eax, edx, ADDR buf

    inc  ebx
    cmp  ebx, 4
    jb   bar

    INVOKE SelectObject, hdc, hUiB
    INVOKE SetTextColor, hdc, CLR_TITLE
    mov  eax, best
    shl  eax, 4
    add  eax, OFFSET algoNames
    INVOKE wsprintfA, ADDR buf, ADDR fmtBest, eax
    INVOKE Txt, hdc, PANEL_X, 612, ADDR buf
    ret
PaintCompare ENDP

PaintAll PROC USES ebx esi edi, hdc:DWORD
    LOCAL rc:RECTX, hbr:DWORD, w1:DWORD, w2:DWORD, t1:DWORD, t2:DWORD, util:DWORD
    INVOKE SetBkMode, hdc, 1            ; transparent text background

    ; vertical separator between the controls and the drawing area
    mov  rc.left, PANEL_X - 14
    mov  rc.right, PANEL_X - 12
    mov  rc.top, 8
    mov  rc.bottom, 650
    INVOKE CreateSolidBrush, CLR_SEP
    mov  hbr, eax
    INVOKE FillRect, hdc, ADDR rc, hbr
    INVOKE DeleteObject, hbr

    INVOKE SelectObject, hdc, hTitleF
    INVOKE SetTextColor, hdc, CLR_TITLE
    INVOKE Txt, hdc, PANEL_X, 12, ADDR tProcTitle

    INVOKE SelectObject, hdc, hMono
    INVOKE SetTextColor, hdc, CLR_GRAY
    cmp  showMode, 1
    je   hdrFull
    INVOKE Txt, hdc, PANEL_X, 44, ADDR tHdrBasic
    jmp  rows
hdrFull:
    INVOKE Txt, hdc, PANEL_X, 44, ADDR tHdrFull
rows:
    cmp  procCount, 0
    jne  haveRows
    INVOKE SelectObject, hdc, hUi
    INVOKE Txt, hdc, PANEL_X, 70, ADDR tEmpty
    ret
haveRows:
    mov  esi, OFFSET procs
    xor  ebx, ebx
prow:
    cmp  ebx, procCount
    jae  rowsDone
    mov  eax, [esi + OFF_PID]
    mov  ecx, pidClr[eax*4 - 4]
    INVOKE SetTextColor, hdc, ecx
    cmp  showMode, 1
    je   fullRow
    INVOKE wsprintfA, ADDR buf, ADDR fmtBasic, DWORD PTR [esi + OFF_PID], DWORD PTR [esi + OFF_ARR], DWORD PTR [esi + OFF_BST], DWORD PTR [esi + OFF_PRI]
    jmp  drawRow
fullRow:
    INVOKE wsprintfA, ADDR buf, ADDR fmtFull, DWORD PTR [esi + OFF_PID], DWORD PTR [esi + OFF_ARR], DWORD PTR [esi + OFF_BST], DWORD PTR [esi + OFF_PRI], DWORD PTR [esi + OFF_FIN], DWORD PTR [esi + OFF_WAIT], DWORD PTR [esi + OFF_TURN]
drawRow:
    mov  eax, ebx
    imul eax, 24
    add  eax, 70
    INVOKE Txt, hdc, PANEL_X, eax, ADDR buf
    add  esi, PROC_SIZE
    inc  ebx
    jmp  prow
rowsDone:
    cmp  showMode, 1
    je   single
    cmp  showMode, 2
    jne  fin
    INVOKE PaintCompare, hdc
    jmp  fin
single:
    ; statistics line: averages from the FPU helper, utilisation by integer maths
    INVOKE AvgX100, OFF_WAIT
    xor  edx, edx
    mov  ecx, 100
    div  ecx
    mov  w1, eax
    mov  w2, edx
    INVOKE AvgX100, OFF_TURN
    xor  edx, edx
    mov  ecx, 100
    div  ecx
    mov  t1, eax
    mov  t2, edx
    mov  esi, OFFSET procs              ; busy time = sum of bursts
    xor  ebx, ebx
    xor  edi, edi
bz: cmp  ebx, procCount
    jae  bzd
    add  edi, [esi + OFF_BST]
    add  esi, PROC_SIZE
    inc  ebx
    jmp  bz
bzd:
    mov  eax, edi
    imul eax, 100
    xor  edx, edx
    div  totalTime
    mov  util, eax
    mov  eax, curAlgo
    shl  eax, 4
    add  eax, OFFSET algoNames
    INVOKE wsprintfA, ADDR buf, ADDR fmtStats, eax, w1, w2, t1, t2, util
    INVOKE SelectObject, hdc, hUiB
    INVOKE SetTextColor, hdc, CLR_TEXT
    INVOKE Txt, hdc, PANEL_X, 278, ADDR buf
    INVOKE PaintGantt, hdc
fin:
    ret
PaintAll ENDP

; ---------------------------------------------------------------------------
; Window procedure
; ---------------------------------------------------------------------------
WndProc PROC USES ebx esi edi, hWnd:DWORD, uMsg:DWORD, wParam:DWORD, lParam:DWORD
    LOCAL ps:PAINTSTRUCTX
    mov  eax, uMsg
    cmp  eax, WM_CREATE
    je   onCreate
    cmp  eax, WM_COMMAND
    je   onCommand
    cmp  eax, WM_PAINT
    je   onPaint
    cmp  eax, WM_CTLCOLORSTATIC
    je   onColor
    cmp  eax, WM_DESTROY
    je   onDestroy
    INVOKE DefWindowProcA, hWnd, uMsg, wParam, lParam
    ret
onCreate:
    mov  eax, hWnd
    mov  hMain, eax
    call BuildUI
    xor  eax, eax
    ret
onCommand:
    mov  eax, wParam
    shr  eax, 16                        ; notification code (high word)
    cmp  eax, 100h                      ; EN_SETFOCUS: select the whole number
    jne  notFocus
    INVOKE PostMessageA, lParam, 0B1h, 0, -1   ; EM_SETSEL(0,-1), posted so it runs after the click
    xor  eax, eax
    ret
notFocus:
    test eax, eax                       ; BN_CLICKED = 0
    jnz  cmdDone
    movzx eax, WORD PTR wParam          ; control id (low word)
    INVOKE HandleCmd, eax
cmdDone:
    xor  eax, eax
    ret
onPaint:
    INVOKE BeginPaint, hWnd, ADDR ps
    INVOKE PaintAll, eax
    INVOKE EndPaint, hWnd, ADDR ps
    xor  eax, eax
    ret
onColor:                                ; static labels share the window colour
    INVOKE SetBkMode, wParam, 1
    INVOKE SetTextColor, wParam, CLR_TEXT
    mov  eax, hBgBrush
    ret
onDestroy:
    INVOKE PostQuitMessage, 0
    xor  eax, eax
    ret
WndProc ENDP

; ---------------------------------------------------------------------------
; Entry point
; ---------------------------------------------------------------------------
main PROC
    LOCAL wc:WNDCLASSEXX, msg:MSGX
    INVOKE GetModuleHandleA, 0
    mov  hInst, eax

    INVOKE CreateFontA, -15, 0, 0, 0, 400, 0, 0, 0, 1, 0, 0, 5, 0, ADDR szUiFont
    mov  hUi, eax
    INVOKE CreateFontA, -15, 0, 0, 0, 700, 0, 0, 0, 1, 0, 0, 5, 0, ADDR szUiFont
    mov  hUiB, eax
    INVOKE CreateFontA, -20, 0, 0, 0, 700, 0, 0, 0, 1, 0, 0, 5, 0, ADDR szUiFont
    mov  hTitleF, eax
    INVOKE CreateFontA, -17, 0, 0, 0, 400, 0, 0, 0, 1, 0, 0, 5, 49, ADDR szMonoFont
    mov  hMono, eax
    INVOKE GetStockObject, 4            ; BLACK_BRUSH, used for block outlines
    mov  hDark, eax
    INVOKE CreateSolidBrush, CLR_BG
    mov  hBgBrush, eax

    mov  wc.cbSize, SIZEOF WNDCLASSEXX
    mov  wc.style, 3                    ; CS_HREDRAW or CS_VREDRAW
    mov  wc.lpfnWndProc, OFFSET WndProc
    mov  wc.cbClsExtra, 0
    mov  wc.cbWndExtra, 0
    mov  eax, hInst
    mov  wc.hInstance, eax
    mov  wc.hIcon, 0
    INVOKE LoadCursorA, 0, 32512        ; IDC_ARROW
    mov  wc.hCursor, eax
    mov  eax, hBgBrush
    mov  wc.hbrBackground, eax
    mov  wc.lpszMenuName, 0
    mov  wc.lpszClassName, OFFSET szClass
    mov  wc.hIconSm, 0
    INVOKE RegisterClassExA, ADDR wc

    INVOKE CreateWindowExA, 0, ADDR szClass, ADDR szTitle, WS_MAINWND, 60, 4, 1000, 690, 0, 0, hInst, 0
    mov  hMain, eax
    INVOKE ShowWindow, hMain, 5
    INVOKE UpdateWindow, hMain

msgLoop:
    INVOKE GetMessageA, ADDR msg, 0, 0, 0
    test eax, eax
    jz   quit
    INVOKE TranslateMessage, ADDR msg
    INVOKE DispatchMessageA, ADDR msg
    jmp  msgLoop
quit:
    INVOKE ExitProcess, msg.wParam
main ENDP

END main
