; ===========================================================================
; ui.asm - text-mode GUI: framed panels, coloured header, arrow-key menu,
; live process panel and status bar. Uses Gotoxy (SetConsoleCursorPosition)
; and ReadConsoleInput for keyboard events.
; Box characters are code page 437 values (0C9h = top-left corner, ...).
; ===========================================================================
INCLUDE sched.inc

PrintAt MACRO x, y, txt
    MoveTo x, y
    PrintStr txt
ENDM

.data
keyRec      BYTE 32 DUP(0)              ; one INPUT_RECORD (20 bytes)
nRead       DWORD 0
curInfo     DWORD 25, 1                 ; CONSOLE_CURSOR_INFO: size, visible
menuSel     DWORD 0                     ; highlighted menu row

conTitle    BYTE "CPU Scheduling Simulator - COAL Project",0
tHead       BYTE "   CPU SCHEDULING SIMULATOR",0
tSub        BYTE "   x86 Assembly (MASM / Irvine32)   |   Muhammad Umar Khan   01-134222-170",0
tHelp       BYTE " Up/Down: move   Enter: select   1-9, S, C, 0: shortcuts   Esc: exit",0
tMenu       BYTE " MENU ",0
tProcs      BYTE " PROCESSES ",0
hInfo       BYTE "PID  Arr  Bst  Pri",0
txtEmpty    BYTE "(no processes yet)",0
txtNProc    BYTE "Processes : ",0
txtQuant    BYTE "Quantum   : ",0
txtLast     BYTE "Last run  : ",0
txtAvg      BYTE "Avg wait  : ",0
txtDash     BYTE "-",0
msgPress    BYTE 0Dh,0Ah,"  Press any key to return to the menu...",0

mi0         BYTE " 1  Add a process",0
mi1         BYTE " 2  Generate random processes",0
mi2         BYTE " 3  Show process table",0
mi3         BYTE " 4  Sort process table",0
mi4         BYTE " 5  Run FCFS",0
mi5         BYTE " 6  Run SJF",0
mi6         BYTE " 7  Run Priority",0
mi7         BYTE " 8  Run Round Robin",0
mi8         BYTE " 9  Compare all algorithms",0
mi9         BYTE " S  Save last result to file",0
mi10        BYTE " C  Clear all processes",0
mi11        BYTE " 0  Exit",0
menuItems   DWORD OFFSET mi0, OFFSET mi1, OFFSET mi2, OFFSET mi3
            DWORD OFFSET mi4, OFFSET mi5, OFFSET mi6, OFFSET mi7
            DWORD OFFSET mi8, OFFSET mi9, OFFSET mi10, OFFSET mi11

.code

SetupConsole PROC
    INVOKE SetConsoleTitle, ADDR conTitle
    ret
SetupConsole ENDP

; ---------------------------------------------------------------------------
; ReadKeyVK - wait for a key press; EAX = virtual key code, DL = ASCII
; (raw Win32 ReadConsoleInput; only key-down events are accepted)
; ---------------------------------------------------------------------------
ReadKeyVK PROC USES ebx
    INVOKE GetStdHandle, STD_INPUT_HANDLE
    mov  ebx, eax
again:
    INVOKE ReadConsoleInput, ebx, ADDR keyRec, 1, ADDR nRead
    cmp  WORD PTR keyRec, KEY_EVENT
    jne  again
    cmp  DWORD PTR keyRec[4], 0         ; bKeyDown
    je   again
    movzx eax, WORD PTR keyRec[10]      ; wVirtualKeyCode
    mov  dl, BYTE PTR keyRec[14]        ; AsciiChar
    ret
ReadKeyVK ENDP

PressKey PROC USES eax edx
    INVOKE GetStdHandle, STD_INPUT_HANDLE
    INVOKE FlushConsoleInputBuffer, eax
    SetColor yellow
    PrintStr msgPress
    SetColor white
    call ReadKeyVK
    ret
PressKey ENDP

HideCursor PROC USES eax
    INVOKE GetStdHandle, STD_OUTPUT_HANDLE
    mov  DWORD PTR curInfo + 4, 0
    INVOKE SetConsoleCursorInfo, eax, ADDR curInfo
    ret
HideCursor ENDP

ShowCursor PROC USES eax
    INVOKE GetStdHandle, STD_OUTPUT_HANDLE
    mov  DWORD PTR curInfo + 4, 1
    INVOKE SetConsoleCursorInfo, eax, ADDR curInfo
    ret
ShowCursor ENDP

; ---------------------------------------------------------------------------
; DrawBox - double-line frame at (px,py), size pw x ph; interior is cleared
; ---------------------------------------------------------------------------
DrawBox PROC USES eax ebx ecx edx, px:DWORD, py:DWORD, pw:DWORD, ph:DWORD
    mov  edx, py                        ; top edge: DH = row, DL = column
    shl  edx, 8
    or   edx, px
    call Gotoxy
    mov  al, 0C9h
    call WriteChar
    mov  ecx, pw
    sub  ecx, 2
top1:
    mov  al, 0CDh
    call WriteChar
    loop top1
    mov  al, 0BBh
    call WriteChar

    mov  ebx, 1                         ; side rows 1 .. ph-2
side1:
    mov  ecx, ph
    dec  ecx
    cmp  ebx, ecx
    jae  bottom
    mov  edx, py
    add  edx, ebx
    shl  edx, 8
    or   edx, px
    call Gotoxy
    mov  al, 0BAh
    call WriteChar
    mov  ecx, pw
    sub  ecx, 2
side2:
    mov  al, ' '
    call WriteChar
    loop side2
    mov  al, 0BAh
    call WriteChar
    inc  ebx
    jmp  side1

bottom:
    mov  edx, py
    add  edx, ph
    dec  edx
    shl  edx, 8
    or   edx, px
    call Gotoxy
    mov  al, 0C8h
    call WriteChar
    mov  ecx, pw
    sub  ecx, 2
bot1:
    mov  al, 0CDh
    call WriteChar
    loop bot1
    mov  al, 0BCh
    call WriteChar
    ret
DrawBox ENDP

; ---------------------------------------------------------------------------
; FillBar - a full-width (80 column) coloured bar with text at the left
; ---------------------------------------------------------------------------
FillBar PROC USES eax ecx edx, row:DWORD, attr:DWORD, txt:PTR BYTE
    mov  edx, row
    shl  edx, 8                         ; column 0
    call Gotoxy
    mov  eax, attr
    call SetTextColor
    mov  edx, txt
    call WriteString
    INVOKE Str_length, txt
    mov  ecx, 80
    sub  ecx, eax
    jle  fdone
fpad:
    mov  al, ' '
    call WriteChar
    loop fpad
fdone:
    SetColor white
    ret
FillBar ENDP

DrawHeader PROC
    INVOKE FillBar, 0, ATTR_HEAD, ADDR tHead
    INVOKE FillBar, 1, ATTR_SUB, ADDR tSub
    ret
DrawHeader ENDP

; ---------------------------------------------------------------------------
; DrawInfo - right-hand panel: process table preview and run statistics
; ---------------------------------------------------------------------------
DrawInfo PROC USES eax ebx ecx edx esi
    SetColor lightGreen
    PrintAt 40, 4, hInfo
    mov  esi, OFFSET procs
    xor  ebx, ebx
irow:
    cmp  ebx, procCount
    jae  idone
    mov  edx, ebx
    add  edx, 5
    shl  edx, 8
    or   edx, 39
    call Gotoxy
    mov  eax, [esi].PCB.pid
    movzx eax, pidColor[eax]            ; each pid has its own colour
    call SetTextColor
    mov  al, ' '
    call WriteChar
    mov  al, 'P'
    call WriteChar
    mov  eax, [esi].PCB.pid
    call WriteDec
    mov  eax, [esi].PCB.arrival
    call PrintPad
    mov  eax, [esi].PCB.burst
    call PrintPad
    mov  eax, [esi].PCB.prio
    call PrintPad
    add  esi, PROC_SIZE
    inc  ebx
    jmp  irow
idone:
    SetColor gray
    cmp  procCount, 0
    jne  stats
    PrintAt 40, 5, txtEmpty
stats:
    SetColor white
    PrintAt 40, 14, txtNProc
    mov  eax, procCount
    call WriteDec
    PrintAt 40, 15, txtQuant
    mov  eax, quantum
    call WriteDec
    PrintAt 40, 16, txtLast
    cmp  lastValid, 0
    jne  haveRun
    PrintStr txtDash
    PrintAt 40, 17, txtAvg
    PrintStr txtDash
    jmp  infoEnd
haveRun:
    mov  eax, lastAlgo
    call PrintAlgoName
    PrintAt 40, 17, txtAvg
    mov  ebx, lastAlgo
    INVOKE PrintX100, cmpTable[ebx*8]
infoEnd:
    ret
DrawInfo ENDP

; ---------------------------------------------------------------------------
; Menu
; ---------------------------------------------------------------------------
DrawMenuItems PROC USES eax ebx ecx edx
    xor  ebx, ebx
mrow:
    cmp  ebx, MENU_COUNT
    jae  mdone
    mov  edx, ebx
    add  edx, 5
    shl  edx, 8
    or   edx, 3
    call Gotoxy
    cmp  ebx, menuSel
    jne  plain
    SetColor ATTR_SEL                   ; highlighted row
    jmp  mprint
plain:
    SetColor white
mprint:
    mov  edx, menuItems[ebx*4]          ; scaled index into the pointer table
    call WriteString
    INVOKE Str_length, edx
    mov  ecx, 30
    sub  ecx, eax
    jle  mnext
mpad:
    mov  al, ' '
    call WriteChar
    loop mpad
mnext:
    SetColor white
    inc  ebx
    jmp  mrow
mdone:
    ret
DrawMenuItems ENDP

DrawMainScreen PROC
    SetColor ATTR_BOX
    INVOKE DrawBox, 1, 3, 34, 17
    INVOKE DrawBox, 37, 3, 42, 17
    SetColor yellow
    PrintAt 3, 3, tMenu
    PrintAt 39, 3, tProcs
    call DrawInfo
    INVOKE FillBar, 22, ATTR_STATUS, ADDR tHelp
    ret
DrawMainScreen ENDP

; ---------------------------------------------------------------------------
; MenuSelect - arrow-key menu. Returns the chosen index (0..11) in EAX.
; ---------------------------------------------------------------------------
MenuSelect PROC
    INVOKE GetStdHandle, STD_INPUT_HANDLE
    INVOKE FlushConsoleInputBuffer, eax
    call HideCursor
mloop:
    call DrawMenuItems
    call ReadKeyVK
    cmp  eax, VK_UP
    je   kUp
    cmp  eax, VK_DOWN
    je   kDown
    cmp  eax, VK_HOME
    je   kHome
    cmp  eax, VK_END
    je   kEnd
    cmp  eax, VK_RETURN
    je   kPick
    cmp  eax, VK_ESCAPE
    je   kExit
    cmp  eax, 30h                       ; '0'
    je   kExit
    cmp  eax, 53h                       ; 'S'
    je   kSave
    cmp  eax, 43h                       ; 'C'
    je   kClear
    cmp  eax, 31h                       ; '1'..'9'
    jb   mloop
    cmp  eax, 39h
    ja   mloop
    sub  eax, 31h
    mov  menuSel, eax
    jmp  kPick
kUp:
    mov  eax, menuSel
    dec  eax
    jns  setSel
    mov  eax, MENU_COUNT - 1            ; wrap to the last item
    jmp  setSel
kDown:
    mov  eax, menuSel
    inc  eax
    cmp  eax, MENU_COUNT
    jb   setSel
    xor  eax, eax                       ; wrap to the first item
setSel:
    mov  menuSel, eax
    jmp  mloop
kHome:
    mov  menuSel, 0
    jmp  mloop
kEnd:
    mov  menuSel, MENU_COUNT - 1
    jmp  mloop
kSave:
    mov  menuSel, 9
    jmp  kPick
kClear:
    mov  menuSel, 10
    jmp  kPick
kExit:
    mov  menuSel, MENU_COUNT - 1
kPick:
    call DrawMenuItems                  ; show the final highlight
    call ShowCursor
    mov  eax, menuSel
    ret
MenuSelect ENDP

END
