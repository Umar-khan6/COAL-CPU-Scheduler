; ===========================================================================
; input.asm - validated input, process creation, LCG random generator
; ===========================================================================
INCLUDE sched.inc

.data
msgBad      BYTE "  Invalid input - try again.",0Dh,0Ah,0
msgFull     BYTE "  Process table is full (max 8).",0Dh,0Ah,0
txtNew      BYTE 0Dh,0Ah,"--- New process P",0
pArrival    BYTE "  Arrival time (0-20): ",0
pBurst      BYTE "  Burst time   (1-20): ",0
pPrio       BYTE "  Priority (1-9, 1 = highest): ",0
pCount      BYTE "  How many processes (1-8): ",0

.code

; ---------------------------------------------------------------------------
; ReadRange - prompt until the user types an integer in [lo, hi]. Returns EAX.
; ---------------------------------------------------------------------------
ReadRange PROC USES edx, prompt:PTR BYTE, lo:DWORD, hi:DWORD
again:
    mov  edx, prompt
    call WriteString
    call ReadInt
    jo   bad                    ; OF set by ReadInt on non-numeric input
    cmp  eax, lo
    jl   bad
    cmp  eax, hi
    jg   bad
    ret
bad:
    PrintStr msgBad
    jmp  again
ReadRange ENDP

; ---------------------------------------------------------------------------
; LcgNext - own linear congruential generator:  x = x*1103515245 + 12345
; Returns EAX = (x >> 16) mod limit        (limit must be >= 1)
; ---------------------------------------------------------------------------
LcgNext PROC USES ebx edx, limit:DWORD
    mov  eax, lcgSeed
    mov  ebx, 1103515245
    mul  ebx                    ; EDX:EAX = EAX * EBX, low 32 bits kept
    add  eax, 12345
    mov  lcgSeed, eax
    shr  eax, 16                ; the high bits are the "random" ones
    xor  edx, edx
    div  limit
    mov  eax, edx               ; remainder = value in [0, limit)
    ret
LcgNext ENDP

; ---------------------------------------------------------------------------
; ClearProcesses - zero the process table (REP STOSD)
; ---------------------------------------------------------------------------
ClearProcesses PROC USES eax ecx edi
    cld
    mov  edi, OFFSET procs
    mov  ecx, (MAX_PROCS * PROC_SIZE) / 4
    xor  eax, eax
    rep  stosd
    mov  procCount, 0
    mov  lastValid, 0
    ret
ClearProcesses ENDP

; ---------------------------------------------------------------------------
; AddProcess - read one process from the keyboard and append it
; ---------------------------------------------------------------------------
AddProcess PROC USES eax esi
    cmp  procCount, MAX_PROCS
    jb   room
    PrintStr msgFull
    ret
room:
    mov  eax, procCount
    shl  eax, PROC_SHIFT        ; index * 32 = byte offset into the array
    mov  esi, OFFSET procs
    add  esi, eax
    inc  procCount
    mov  eax, procCount
    mov  [esi].PCB.pid, eax     ; pids are 1..N

    PrintStr txtNew
    call WriteDec
    call Crlf

    INVOKE ReadRange, ADDR pArrival, 0, 20
    mov  [esi].PCB.arrival, eax
    INVOKE ReadRange, ADDR pBurst, 1, 20
    mov  [esi].PCB.burst, eax
    mov  [esi].PCB.remain, eax
    INVOKE ReadRange, ADDR pPrio, 1, 9
    mov  [esi].PCB.prio, eax
    ret
AddProcess ENDP

; ---------------------------------------------------------------------------
; GenerateRandom - fill the table with random processes using LcgNext
; ---------------------------------------------------------------------------
GenerateRandom PROC USES eax ebx ecx esi
    INVOKE ReadRange, ADDR pCount, 1, MAX_PROCS
    push eax
    INVOKE ClearProcesses
    INVOKE GetTickCount
    mov  lcgSeed, eax           ; seed from the system clock
    pop  ecx
    mov  procCount, ecx
    mov  esi, OFFSET procs
    xor  ebx, ebx               ; pid counter
fill:
    inc  ebx
    mov  [esi].PCB.pid, ebx
    INVOKE LcgNext, 8
    mov  [esi].PCB.arrival, eax          ; 0..7
    INVOKE LcgNext, 10
    inc  eax
    mov  [esi].PCB.burst, eax            ; 1..10
    mov  [esi].PCB.remain, eax
    INVOKE LcgNext, 5
    inc  eax
    mov  [esi].PCB.prio, eax             ; 1..5
    add  esi, PROC_SIZE
    loop fill
    ret
GenerateRandom ENDP

END
