; ===========================================================================
; algos.asm - FCFS, SJF, Priority (non-preemptive) and Round Robin
; Every algorithm fills timeline[] (pid per time unit), the finish time of
; each process and totalTime; ComputeStats then derives waiting/turnaround.
; ===========================================================================
INCLUDE sched.inc

.data
doneMask    DWORD 0             ; bit i set = process i has finished (BTS/BT)
queuedMask  DWORD 0             ; bit i set = process i was queued (RR)
rrQueue     DWORD 64 DUP(0)     ; circular queue of process indexes
qHead       DWORD 0
qTail       DWORD 0

.code

; ---------------------------------------------------------------------------
; ResetSim - restore remaining time, clear results and the timeline
; ---------------------------------------------------------------------------
ResetSim PROC USES eax ecx esi edi
    mov  esi, OFFSET procs
    mov  ecx, procCount
    jecxz noProcs
top:
    mov  eax, [esi].PCB.burst
    mov  [esi].PCB.remain, eax
    mov  [esi].PCB.finish, 0
    mov  [esi].PCB.waitT, 0
    mov  [esi].PCB.turnT, 0
    add  esi, PROC_SIZE
    loop top
noProcs:
    cld
    mov  edi, OFFSET timeline
    mov  ecx, MAX_TIME + 1
    xor  eax, eax
    rep  stosd
    mov  totalTime, 0
    mov  doneMask, 0
    ret
ResetSim ENDP

; ---------------------------------------------------------------------------
; ComputeStats - turnaround = finish - arrival ; waiting = turnaround - burst
; ---------------------------------------------------------------------------
ComputeStats PROC USES eax ecx esi
    mov  esi, OFFSET procs
    mov  ecx, procCount
    jecxz none
cs1:
    mov  eax, [esi].PCB.finish
    sub  eax, [esi].PCB.arrival
    mov  [esi].PCB.turnT, eax
    sub  eax, [esi].PCB.burst
    mov  [esi].PCB.waitT, eax
    add  esi, PROC_SIZE
    loop cs1
none:
    ret
ComputeStats ENDP

; ---------------------------------------------------------------------------
; RunNonPre - generic non-preemptive scheduler.
; keyOff = byte offset of the field to minimise (arrival / burst / priority).
; The next process is the arrived, unfinished one with the smallest key;
; ties go to the lower table position.
; ---------------------------------------------------------------------------
RunNonPre PROC USES ebx ecx edx esi edi, keyOff:DWORD
    LOCAL finished:DWORD, best:DWORD, bestKey:DWORD
    INVOKE ResetSim
    mov  finished, 0
    xor  edi, edi                       ; EDI = current time
mainLoop:
    mov  eax, finished
    cmp  eax, procCount
    jae  allDone

    mov  best, -1
    mov  bestKey, 0FFFFFFFFh
    mov  esi, OFFSET procs
    xor  ecx, ecx                       ; ECX = process index
scan:
    cmp  ecx, procCount
    jae  picked
    bt   doneMask, ecx                  ; already finished?
    jc   nextP
    cmp  [esi].PCB.arrival, edi         ; not arrived yet?
    ja   nextP
    mov  ebx, keyOff
    mov  eax, [esi + ebx]               ; base + index addressing
    cmp  eax, bestKey
    jae  nextP
    mov  bestKey, eax
    mov  best, ecx
nextP:
    add  esi, PROC_SIZE
    inc  ecx
    jmp  scan

picked:
    cmp  best, -1
    jne  runIt
    inc  edi                            ; nobody ready: CPU idles one tick
    jmp  mainLoop

runIt:
    mov  eax, best
    shl  eax, PROC_SHIFT
    mov  esi, OFFSET procs
    add  esi, eax
    mov  ecx, [esi].PCB.burst
    mov  edx, [esi].PCB.pid
tick:
    mov  timeline[edi*4], edx           ; scaled-index addressing
    inc  edi
    loop tick
    mov  [esi].PCB.finish, edi
    mov  [esi].PCB.remain, 0
    mov  eax, best
    bts  doneMask, eax                  ; mark process as finished
    inc  finished
    jmp  mainLoop

allDone:
    mov  totalTime, edi
    INVOKE ComputeStats
    ret
RunNonPre ENDP

RunFCFS PROC
    INVOKE RunNonPre, FLD_ARRIVAL
    ret
RunFCFS ENDP

RunSJF PROC
    INVOKE RunNonPre, FLD_BURST
    ret
RunSJF ENDP

RunPriority PROC
    INVOKE RunNonPre, FLD_PRIO
    ret
RunPriority ENDP

; ---------------------------------------------------------------------------
; EnqueueArrived - push every process with arrival <= now that is not queued
; ---------------------------------------------------------------------------
EnqueueArrived PROC USES eax ebx ecx esi, now:DWORD
    mov  esi, OFFSET procs
    xor  ecx, ecx
nxt:
    cmp  ecx, procCount
    jae  fin
    mov  eax, [esi].PCB.arrival
    cmp  eax, now
    ja   skp
    bts  queuedMask, ecx                ; CF = previous bit value
    jc   skp                            ; already queued
    mov  ebx, qTail
    and  ebx, 63                        ; circular buffer of 64
    mov  rrQueue[ebx*4], ecx
    inc  qTail
skp:
    add  esi, PROC_SIZE
    inc  ecx
    jmp  nxt
fin:
    ret
EnqueueArrived ENDP

; ---------------------------------------------------------------------------
; RunRR - Round Robin with time quantum qtm
; ---------------------------------------------------------------------------
RunRR PROC USES ebx ecx edx esi edi, qtm:DWORD
    LOCAL finished:DWORD
    INVOKE ResetSim
    mov  finished, 0
    mov  qHead, 0
    mov  qTail, 0
    mov  queuedMask, 0
    xor  edi, edi                       ; EDI = current time
rrLoop:
    mov  eax, finished
    cmp  eax, procCount
    jae  rrDone
    INVOKE EnqueueArrived, edi
    mov  eax, qHead
    cmp  eax, qTail
    jne  haveJob
    inc  edi                            ; queue empty -> idle tick
    jmp  rrLoop
haveJob:
    and  eax, 63
    mov  ebx, rrQueue[eax*4]            ; EBX = process index
    inc  qHead
    mov  esi, ebx
    shl  esi, PROC_SHIFT
    add  esi, OFFSET procs
    mov  ecx, [esi].PCB.remain
    mov  eax, qtm
    cmp  ecx, eax
    cmova ecx, eax                      ; slice = min(remain, quantum)
    mov  edx, [esi].PCB.pid
    sub  [esi].PCB.remain, ecx
slice:
    mov  timeline[edi*4], edx
    inc  edi
    loop slice
    INVOKE EnqueueArrived, edi          ; new arrivals queue before the preempted job
    cmp  [esi].PCB.remain, 0
    jne  requeue
    mov  [esi].PCB.finish, edi
    inc  finished
    jmp  rrLoop
requeue:
    mov  eax, qTail
    and  eax, 63
    mov  rrQueue[eax*4], ebx
    inc  qTail
    jmp  rrLoop
rrDone:
    mov  totalTime, edi
    INVOKE ComputeStats
    ret
RunRR ENDP

; ---------------------------------------------------------------------------
; SortProcs - bubble sort the table ascending by the field at fieldOff.
; Whole structures are swapped dword by dword with XCHG.
; ---------------------------------------------------------------------------
SortProcs PROC USES eax ebx ecx edx esi edi, fieldOff:DWORD
    mov  ecx, procCount
    cmp  ecx, 2
    jb   sdone
    dec  ecx                            ; number of passes
outer:
    push ecx
    mov  esi, OFFSET procs
inner:
    mov  ebx, fieldOff
    mov  eax, [esi + ebx]
    cmp  eax, [esi + ebx + PROC_SIZE]
    jbe  noswap
    mov  edi, esi
    add  edi, PROC_SIZE
    mov  edx, PROC_SIZE / 4
swp:
    mov  eax, [esi]
    xchg eax, [edi]
    mov  [esi], eax
    add  esi, 4
    add  edi, 4
    dec  edx
    jnz  swp
    sub  esi, PROC_SIZE                 ; back to the start of the pair
noswap:
    add  esi, PROC_SIZE
    loop inner
    pop  ecx
    loop outer
sdone:
    ret
SortProcs ENDP

END
