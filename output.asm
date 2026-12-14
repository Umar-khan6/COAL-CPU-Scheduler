; ===========================================================================
; output.asm - tables, Gantt chart, FPU averages, comparison, file report
; ===========================================================================
INCLUDE sched.inc

.data
hundred     DWORD 100
nl          BYTE 0Dh,0Ah,0
strP        BYTE "  P",0
strDot      BYTE ".",0
strZero     BYTE "0",0
strSp       BYTE " ",0
fileName    BYTE "schedule_report.txt",0

hdrIn       BYTE 0Dh,0Ah," PID  Arr  Bst  Pri",0Dh,0Ah
            BYTE "----------------------",0Dh,0Ah,0
hdrRes      BYTE " PID  Arr  Bst  Fin Wait Turn",0Dh,0Ah
            BYTE "-----------------------------",0Dh,0Ah,0
txtNone     BYTE "  No processes yet.",0Dh,0Ah,0
txtTitle    BYTE 0Dh,0Ah,"=== Results: ",0
txtAvgW     BYTE "  Average waiting time    : ",0
txtAvgT     BYTE "  Average turnaround time : ",0
txtUtil     BYTE "  CPU utilisation         : ",0
txtPct      BYTE " %",0Dh,0Ah,0
gHead       BYTE 0Dh,0Ah,"Gantt chart:",0Dh,0Ah,0
cmpHead     BYTE 0Dh,0Ah,"=== Algorithm comparison ===",0Dh,0Ah
            BYTE "Algorithm        Avg wait   Avg turnaround",0Dh,0Ah
            BYTE "--------------------------------------------",0Dh,0Ah,0
txtBest     BYTE 0Dh,0Ah,"Best (lowest average waiting time): ",0
txtQ        BYTE "  (Round Robin quantum = ",0
txtQend     BYTE ")",0Dh,0Ah,0
idleCell    BYTE " -- ",0
pidColor    BYTE gray, lightCyan, lightGreen, yellow, lightMagenta
            BYTE lightRed, lightBlue, brown, cyan

; ---- report file text
rptTitle    BYTE "CPU Scheduling Simulator report",0Dh,0Ah,"Algorithm: ",0
rptHdr      BYTE "PID Arrival Burst Priority Finish Wait Turnaround",0Dh,0Ah,0
rptAvgW     BYTE "Average waiting time    : ",0
rptAvgT     BYTE "Average turnaround time : ",0
msgSaved    BYTE "  Report saved to schedule_report.txt",0Dh,0Ah,0
msgFail     BYTE "  Could not create the report file.",0Dh,0Ah,0
msgFirst    BYTE "  Run an algorithm first.",0Dh,0Ah,0
rptPtr      DWORD 0
rptBuf      BYTE 2048 DUP(0)

.code

; ---------------------------------------------------------------------------
; PrintPad - EAX printed right-aligned in a 5-character column.
; Uses ENTER / LEAVE for a one-dword local variable.
; ---------------------------------------------------------------------------
PrintPad PROC
    enter 4, 0
    pushad
    mov  [ebp-4], eax
    mov  ecx, 4
    cmp  eax, 10
    jb   doPad
    mov  ecx, 3
    cmp  eax, 100
    jb   doPad
    mov  ecx, 2
    cmp  eax, 1000
    jb   doPad
    mov  ecx, 1
doPad:
    mov  al, ' '
    call WriteChar
    loop doPad
    mov  eax, [ebp-4]
    call WriteDec
    popad
    leave
    ret
PrintPad ENDP

; PrintLeft - print n left-aligned in a column of width w (w >= 3)
PrintLeft PROC USES eax ecx, n:DWORD, w:DWORD
    mov  eax, n
    mov  ecx, 1
    cmp  eax, 10
    jb   pl1
    mov  ecx, 2
    cmp  eax, 100
    jb   pl1
    mov  ecx, 3
pl1:
    call WriteDec
    neg  ecx
    add  ecx, w                         ; padding = width - digits
    jle  pldone
sp1:
    mov  al, ' '
    call WriteChar
    loop sp1
pldone:
    ret
PrintLeft ENDP

; PrintAlgoName - EAX = algorithm index (row of the 16-byte string table)
PrintAlgoName PROC USES eax edx
    shl  eax, 4
    mov  edx, OFFSET algoNames
    add  edx, eax
    call WriteString
    ret
PrintAlgoName ENDP

; ---------------------------------------------------------------------------
; ShowProcesses - print the input table
; ---------------------------------------------------------------------------
ShowProcesses PROC USES eax ecx esi
    cmp  procCount, 0
    jne  have
    PrintStr txtNone
    ret
have:
    PrintStr hdrIn
    mov  esi, OFFSET procs
    mov  ecx, procCount
row:
    PrintStr strP
    mov  eax, [esi].PCB.pid
    call WriteDec
    mov  eax, [esi].PCB.arrival
    call PrintPad
    mov  eax, [esi].PCB.burst
    call PrintPad
    mov  eax, [esi].PCB.prio
    call PrintPad
    call Crlf
    add  esi, PROC_SIZE
    loop row
    ret
ShowProcesses ENDP

; ---------------------------------------------------------------------------
; AverageX100 - EAX = (sum of the field at fieldOff) * 100 / procCount,
; computed with the FPU so two decimals can be shown.
; ---------------------------------------------------------------------------
AverageX100 PROC USES ebx ecx esi, fieldOff:DWORD
    LOCAL sum:DWORD, res:DWORD
    mov  sum, 0
    mov  esi, OFFSET procs
    mov  ecx, procCount
    mov  ebx, fieldOff
sl:
    mov  eax, [esi + ebx]
    add  sum, eax
    add  esi, PROC_SIZE
    loop sl
    fild  sum                   ; ST0 = sum
    fimul hundred               ; ST0 = sum * 100
    fild  procCount             ; ST0 = N, ST1 = sum * 100
    fdivp st(1), st             ; ST0 = sum * 100 / N
    fistp res
    mov  eax, res
    ret
AverageX100 ENDP

; UtilPercent - EAX = busy time * 100 / totalTime (FPU)
UtilPercent PROC USES ebx ecx esi
    LOCAL busy:DWORD, res:DWORD
    mov  busy, 0
    mov  esi, OFFSET procs
    mov  ecx, procCount
ul:
    mov  eax, [esi].PCB.burst
    add  busy, eax
    add  esi, PROC_SIZE
    loop ul
    fild  busy
    fimul hundred
    fild  totalTime
    fdivp st(1), st
    fistp res
    mov  eax, res
    ret
UtilPercent ENDP

; PrintX100 - print value/100 with two decimals, e.g. 733 -> 7.33
PrintX100 PROC USES eax ebx edx, value:DWORD
    mov  eax, value
    xor  edx, edx
    mov  ebx, 100
    div  ebx
    call WriteDec
    mov  al, '.'
    call WriteChar
    mov  eax, edx
    cmp  eax, 10
    jae  two
    push eax
    mov  al, '0'
    call WriteChar
    pop  eax
two:
    call WriteDec
    ret
PrintX100 ENDP

; StoreCompare - save the two averages of the last run in cmpTable[algo]
StoreCompare PROC USES eax ebx, algoIdx:DWORD
    mov  ebx, algoIdx
    INVOKE AverageX100, FLD_WAIT
    mov  cmpTable[ebx*8], eax           ; row = algo, 8 bytes per row
    INVOKE AverageX100, FLD_TURN
    mov  cmpTable[ebx*8 + 4], eax
    ret
StoreCompare ENDP

; ---------------------------------------------------------------------------
; ShowResults - result table + averages for the algorithm that just ran
; ---------------------------------------------------------------------------
ShowResults PROC USES eax ebx ecx esi, algoIdx:DWORD
    mov  eax, algoIdx
    mov  lastAlgo, eax
    mov  lastValid, 1
    INVOKE StoreCompare, algoIdx

    SetColor yellow
    PrintStr txtTitle
    mov  eax, algoIdx
    call PrintAlgoName
    call Crlf
    SetColor white
    PrintStr hdrRes

    mov  esi, OFFSET procs
    mov  ecx, procCount
rrow:
    PrintStr strP
    mov  eax, [esi].PCB.pid
    call WriteDec
    mov  eax, [esi].PCB.arrival
    call PrintPad
    mov  eax, [esi].PCB.burst
    call PrintPad
    mov  eax, [esi].PCB.finish
    call PrintPad
    mov  eax, [esi].PCB.waitT
    call PrintPad
    mov  eax, [esi].PCB.turnT
    call PrintPad
    call Crlf
    add  esi, PROC_SIZE
    loop rrow

    mov  ebx, algoIdx
    call Crlf
    PrintStr txtAvgW
    INVOKE PrintX100, cmpTable[ebx*8]
    call Crlf
    PrintStr txtAvgT
    INVOKE PrintX100, cmpTable[ebx*8 + 4]
    call Crlf
    PrintStr txtUtil
    INVOKE UtilPercent
    call WriteDec
    PrintStr txtPct
    ret
ShowResults ENDP

; ---------------------------------------------------------------------------
; Gantt chart - drawn in rows up to GANTT_COLS wide, bars then time labels
; ---------------------------------------------------------------------------

; DrawCell - one Gantt block: '|' then w coloured characters.
; Block width is proportional to the run length (2 characters per time unit).
DrawCell PROC USES eax ebx ecx edx, pid:DWORD, w:DWORD
    mov  al, '|'
    call WriteChar
    mov  ebx, pid
    test ebx, ebx
    jz   isIdle
    movzx eax, pidColor[ebx]            ; background colour for this pid
    shl  eax, 4
    call SetTextColor                   ; black text on a coloured background
    mov  al, ' '
    call WriteChar
    mov  al, 'P'
    call WriteChar
    mov  eax, ebx
    call WriteDec
    mov  ecx, w
    sub  ecx, 3                         ; ' ', 'P' and one digit already written
    mov  dl, ' '
    jmp  fillIt
isIdle:
    SetColor gray
    mov  ecx, w
    mov  dl, '-'
fillIt:
    mov  al, dl
    call WriteChar
    loop fillIt
    SetColor white
    ret
DrawCell ENDP

; GanttPass - mode 0 = bars, mode 1 = time labels. Starts at time startT and
; stops when the next block would not fit in GANTT_COLS characters; returns
; EAX = time where the next row starts.
GanttPass PROC USES ebx ecx edx esi edi, mode:DWORD, startT:DWORD
    LOCAL used:DWORD, w:DWORD
    mov  used, 0
    mov  esi, startT
gl:
    cmp  esi, totalTime
    jae  gend
    mov  ebx, timeline[esi*4]           ; pid of this segment
    mov  edi, esi
dl1:
    inc  edi                            ; find where the segment ends
    cmp  edi, totalTime
    jae  dend
    cmp  timeline[edi*4], ebx
    je   dl1
dend:
    mov  eax, edi
    sub  eax, esi                       ; duration
    shl  eax, 1                         ; 2 characters per time unit
    cmp  eax, 4
    jae  wok
    mov  eax, 4                         ; minimum block width
wok:
    mov  w, eax
    mov  ecx, used
    add  ecx, eax
    inc  ecx                            ; +1 for the '|' separator
    cmp  ecx, GANTT_COLS
    jbe  fits
    cmp  used, 0
    jne  gend                           ; row is full (first block always fits)
fits:
    mov  used, ecx
    cmp  mode, 0
    jne  lbl
    INVOKE DrawCell, ebx, w
    jmp  nextSeg
lbl:
    mov  eax, w
    inc  eax
    INVOKE PrintLeft, esi, eax
nextSeg:
    mov  esi, edi
    jmp  gl
gend:
    cmp  mode, 0
    jne  endLbl
    mov  al, '|'
    call WriteChar
    jmp  fin
endLbl:
    mov  eax, esi
    call WriteDec
fin:
    mov  eax, esi
    ret
GanttPass ENDP

ShowGantt PROC USES eax ebx
    PrintStr gHead
    xor  ebx, ebx
rowLoop:
    cmp  ebx, totalTime
    jae  gdone
    INVOKE GanttPass, 0, ebx
    call Crlf
    INVOKE GanttPass, 1, ebx
    call Crlf
    call Crlf
    mov  ebx, eax                       ; next row starts where this one ended
    jmp  rowLoop
gdone:
    ret
ShowGantt ENDP

; ---------------------------------------------------------------------------
; CompareAll - run all four algorithms and print a side-by-side table
; ---------------------------------------------------------------------------
CompareAll PROC USES eax ebx ecx edx esi
    INVOKE RunFCFS
    INVOKE StoreCompare, 0
    INVOKE RunSJF
    INVOKE StoreCompare, 1
    INVOKE RunPriority
    INVOKE StoreCompare, 2
    INVOKE RunRR, quantum
    INVOKE StoreCompare, 3
    mov  lastValid, 0                   ; timeline now holds the RR run only

    SetColor yellow
    PrintStr cmpHead
    SetColor white
    mov  ecx, 0FFFFFFFFh                ; best (lowest) average wait so far
    xor  esi, esi                       ; index of the best algorithm
    xor  ebx, ebx
cl1:
    mov  eax, ebx
    call PrintAlgoName
    mov  edx, ebx
    shl  edx, 4
    add  edx, OFFSET algoNames
    INVOKE Str_length, edx              ; EAX = name length
    push ecx
    mov  ecx, 17
    sub  ecx, eax                       ; pad the name to 17 columns
pd:
    mov  al, ' '
    call WriteChar
    loop pd
    pop  ecx
    INVOKE PrintX100, cmpTable[ebx*8]
    push ecx                            ; ECX holds the best-so-far value
    mov  ecx, 3
gap:
    mov  al, ' '
    call WriteChar
    loop gap
    pop  ecx
    INVOKE PrintX100, cmpTable[ebx*8 + 4]
    call Crlf
    mov  eax, cmpTable[ebx*8]
    cmp  eax, ecx
    cmovb ecx, eax                      ; track the minimum without a branch
    cmovb esi, ebx
    inc  ebx
    cmp  ebx, 4
    jb   cl1

    PrintStr txtBest
    mov  eax, esi
    call PrintAlgoName
    call Crlf
    PrintStr txtQ
    mov  eax, quantum
    call WriteDec
    PrintStr txtQend
    ret
CompareAll ENDP

; ---------------------------------------------------------------------------
; Report buffer helpers (string primitives with REP prefixes)
; ---------------------------------------------------------------------------
BufStr PROC USES eax ecx esi edi, src:PTR BYTE
    cld
    mov  edi, src
    xor  eax, eax
    mov  ecx, 0FFFFh
    repne scasb                         ; find the terminating zero
    mov  eax, 0FFFFh
    sub  eax, ecx
    dec  eax                            ; EAX = string length
    mov  ecx, eax
    mov  esi, src
    mov  edi, rptPtr
    rep  movsb                          ; copy to the report buffer
    mov  rptPtr, edi
    ret
BufStr ENDP

BufNum PROC USES eax ebx ecx edx edi, n:DWORD
    cld
    mov  eax, n
    mov  ebx, 10
    xor  ecx, ecx
dg:
    xor  edx, edx
    div  ebx
    push edx                            ; digits come out in reverse
    inc  ecx
    test eax, eax
    jnz  dg
    mov  edi, rptPtr
wr:
    pop  eax
    add  al, '0'
    stosb
    loop wr
    mov  rptPtr, edi
    ret
BufNum ENDP

BufX100 PROC USES eax ebx edx, value:DWORD
    mov  eax, value
    xor  edx, edx
    mov  ebx, 100
    div  ebx
    INVOKE BufNum, eax
    INVOKE BufStr, ADDR strDot
    cmp  edx, 10
    jae  b2
    INVOKE BufStr, ADDR strZero
b2:
    INVOKE BufNum, edx
    ret
BufX100 ENDP

; ---------------------------------------------------------------------------
; SaveReport - write the last run to schedule_report.txt (Win32 file API)
; ---------------------------------------------------------------------------
SaveReport PROC USES eax ebx ecx esi
    LOCAL hFile:DWORD, written:DWORD
    cmp  lastValid, 0
    jne  ready
    PrintStr msgFirst
    ret
ready:
    mov  rptPtr, OFFSET rptBuf
    INVOKE BufStr, ADDR rptTitle
    mov  eax, lastAlgo
    shl  eax, 4
    add  eax, OFFSET algoNames
    INVOKE BufStr, eax
    INVOKE BufStr, ADDR nl
    INVOKE BufStr, ADDR rptHdr

    mov  esi, OFFSET procs
    mov  ecx, procCount
rl:
    push ecx
    INVOKE BufNum, [esi].PCB.pid
    INVOKE BufStr, ADDR strSp
    INVOKE BufNum, [esi].PCB.arrival
    INVOKE BufStr, ADDR strSp
    INVOKE BufNum, [esi].PCB.burst
    INVOKE BufStr, ADDR strSp
    INVOKE BufNum, [esi].PCB.prio
    INVOKE BufStr, ADDR strSp
    INVOKE BufNum, [esi].PCB.finish
    INVOKE BufStr, ADDR strSp
    INVOKE BufNum, [esi].PCB.waitT
    INVOKE BufStr, ADDR strSp
    INVOKE BufNum, [esi].PCB.turnT
    INVOKE BufStr, ADDR nl
    pop  ecx
    add  esi, PROC_SIZE
    dec  ecx                            ; LOOP cannot reach this far back
    jnz  rl

    INVOKE BufStr, ADDR rptAvgW
    mov  ebx, lastAlgo
    INVOKE BufX100, cmpTable[ebx*8]
    INVOKE BufStr, ADDR nl
    INVOKE BufStr, ADDR rptAvgT
    INVOKE BufX100, cmpTable[ebx*8 + 4]
    INVOKE BufStr, ADDR nl

    INVOKE CreateFile, ADDR fileName, GENERIC_WRITE, 0, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0
    cmp  eax, INVALID_HANDLE_VALUE
    je   failed
    mov  hFile, eax
    mov  ecx, rptPtr
    sub  ecx, OFFSET rptBuf             ; bytes to write
    INVOKE WriteFile, hFile, ADDR rptBuf, ecx, ADDR written, 0
    INVOKE CloseHandle, hFile
    PrintStr msgSaved
    ret
failed:
    PrintStr msgFail
    ret
SaveReport ENDP

END
