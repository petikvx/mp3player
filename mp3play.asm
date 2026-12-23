; ============================================================================
; Lecteur MP3 Win32 en TASM 5.0 (via winmm.dll / MCI)
; Fonctionnalites :
;   - Interface Win32 (Ouvrir, Lecture, Pause, Stop, Prec., Suiv.)
;   - Barre de defilement + affichage du temps (MM:SS / MM:SS)
;   - Controle du volume
;   - Liste de lecture (Playlist) + enchainement automatique
;   - Glisser-deposer (Drag & Drop) de fichiers MP3
;   - Lecture des tags ID3v1 (Titre - Artiste)
;   - Raccourcis clavier (Espace = Lecture/Pause, Fleches Gauche/Droite = -/+ 5s)
; ============================================================================

.386
.MODEL FLAT, STDCALL
LOCALS
JUMPS

; --- Constantes Win32 ---
NULL                EQU 0
TRUE                EQU 1
FALSE               EQU 0

; Styles de fenetre
WS_OVERLAPPED       EQU 00000000h
WS_CAPTION          EQU 00C00000h
WS_SYSMENU          EQU 00080000h
WS_MINIMIZEBOX      EQU 00020000h
WS_VISIBLE          EQU 10000000h
WS_CHILD            EQU 40000000h
WS_BORDER           EQU 00800000h
WS_VSCROLL          EQU 00200000h
BS_PUSHBUTTON       EQU 00000000h
SS_LEFT             EQU 00000000h
SS_PATHELLIPSIS     EQU 00008000h
LBS_NOTIFY          EQU 00000001h
LBN_DBLCLK          EQU 2

WS_MAIN             EQU WS_OVERLAPPED OR WS_CAPTION OR WS_SYSMENU OR WS_MINIMIZEBOX OR WS_VISIBLE

; Messages Windows
WM_CREATE           EQU 0001h
WM_DESTROY          EQU 0002h
WM_KEYDOWN          EQU 0100h
WM_COMMAND          EQU 0111h
WM_TIMER            EQU 0113h
WM_HSCROLL          EQU 0114h
WM_CTLCOLORSTATIC   EQU 0138h
WM_DROPFILES        EQU 0233h

TRANSPARENT         EQU 1

; Touches clavier
VK_SPACE            EQU 20h
VK_LEFT             EQU 25h
VK_RIGHT            EQU 27h

; ListBox messages
LB_ADDSTRING        EQU 0180h
LB_GETCURSEL        EQU 0188h
LB_SETCURSEL        EQU 0186h
LB_GETCOUNT         EQU 018Bh
LB_GETTEXT          EQU 0189h

; Scrollbar
SBS_HORZ            EQU 0000h
SB_CTL              EQU 2
SB_LINELEFT         EQU 0
SB_LINERIGHT        EQU 1
SB_PAGELEFT         EQU 2
SB_PAGERIGHT        EQU 3
SB_THUMBPOSITION    EQU 4
SB_THUMBTRACK       EQU 5

; Fichiers (CreateFileA / SetFilePointer)
GENERIC_READ        EQU 80000000h
FILE_SHARE_READ     EQU 00000001h
OPEN_EXISTING       EQU 3
FILE_ATTRIBUTE_NORM EQU 00000080h
INVALID_HANDLE_VAL  EQU -1
FILE_END            EQU 2

; Couleurs / Curseurs / Icones
COLOR_BTNFACE       EQU 15
IDI_APPLICATION     EQU 32512
IDC_ARROW           EQU 32512
SW_SHOWNORMAL       EQU 1
CW_USEDEFAULT       EQU 80000000h

; OpenFileName flags
OFN_FILEMUSTEXIST   EQU 00001000h
OFN_PATHMUSTEXIST   EQU 00000800h
OFN_HIDEREADONLY    EQU 00000004h

; IDs des controles
ID_LABEL_FILE       EQU 100
ID_BTN_OPEN         EQU 101
ID_BTN_PLAY         EQU 102
ID_BTN_PAUSE        EQU 103
ID_BTN_STOP         EQU 104
ID_SCROLL_POS       EQU 105
ID_LABEL_TIME       EQU 106
ID_BTN_PREV         EQU 107
ID_BTN_NEXT         EQU 108
ID_SCROLL_VOL       EQU 109
ID_LABEL_ID3        EQU 110
ID_LIST_PLAYLIST    EQU 111
ID_TIMER_UPDATE     EQU 1

; --- Structures ---
WNDCLASSEXA STRUC
    wc_cbSize           DD ?
    wc_style            DD ?
    wc_lpfnWndProc      DD ?
    wc_cbClsExtra       DD ?
    wc_cbWndExtra       DD ?
    wc_hInstance        DD ?
    wc_hIcon            DD ?
    wc_hCursor          DD ?
    wc_hbrBackground    DD ?
    wc_lpszMenuName     DD ?
    wc_lpszClassName    DD ?
    wc_hIconSm          DD ?
WNDCLASSEXA ENDS

MSG STRUC
    msg_hwnd            DD ?
    msg_message         DD ?
    msg_wParam          DD ?
    msg_lParam          DD ?
    msg_time            DD ?
    msg_pt_x            DD ?
    msg_pt_y            DD ?
MSG ENDS

OPENFILENAMEA STRUC
    ofn_lStructSize     DD ?
    ofn_hwndOwner       DD ?
    ofn_hInstance       DD ?
    ofn_lpstrFilter     DD ?
    ofn_lpstrCustomFilt DD ?
    ofn_nMaxCustFilter  DD ?
    ofn_nFilterIndex    DD ?
    ofn_lpstrFile       DD ?
    ofn_nMaxFile        DD ?
    ofn_lpstrFileTitle  DD ?
    ofn_nMaxFileTitle   DD ?
    ofn_lpstrInitialDir DD ?
    ofn_lpstrTitle      DD ?
    ofn_Flags           DD ?
    ofn_nFileOffset     DW ?
    ofn_nFileExtension  DW ?
    ofn_lpstrDefExt     DD ?
    ofn_lCustData       DD ?
    ofn_lpfnHook        DD ?
    ofn_lpTemplateName  DD ?
OPENFILENAMEA ENDS

; --- Fonctions externes (import32.lib) ---
EXTRN GetModuleHandleA:PROC
EXTRN LoadIconA:PROC
EXTRN LoadCursorA:PROC
EXTRN RegisterClassExA:PROC
EXTRN CreateWindowExA:PROC
EXTRN ShowWindow:PROC
EXTRN UpdateWindow:PROC
EXTRN GetMessageA:PROC
EXTRN TranslateMessage:PROC
EXTRN DispatchMessageA:PROC
EXTRN PostQuitMessage:PROC
EXTRN DefWindowProcA:PROC
EXTRN ExitProcess:PROC
EXTRN SetWindowTextA:PROC
EXTRN MessageBoxA:PROC
EXTRN SendMessageA:PROC
EXTRN SetFocus:PROC
EXTRN GetOpenFileNameA:PROC
EXTRN mciSendStringA:PROC
EXTRN SetTimer:PROC
EXTRN KillTimer:PROC
EXTRN SetScrollRange:PROC
EXTRN SetScrollPos:PROC
EXTRN DragAcceptFiles:PROC
EXTRN DragQueryFileA:PROC
EXTRN DragFinish:PROC
EXTRN CreateFileA:PROC
EXTRN SetFilePointer:PROC
EXTRN ReadFile:PROC
EXTRN CloseHandle:PROC
EXTRN SetBkMode:PROC
EXTRN GetSysColorBrush:PROC

; ============================================================================
.DATA
; ============================================================================
szClassName     DB "TasmMp3PlayerClass", 0
szWindowTitle   DB "Lecteur MP3 - TASM5 - PetiK (c) 2026", 0

szStaticClass   DB "STATIC", 0
szButtonClass   DB "BUTTON", 0
szScrollClass   DB "SCROLLBAR", 0
szListClass     DB "LISTBOX", 0

szNoFile        DB "Aucun fichier charge (Glisser-deposer possible)", 0
szNoId3         DB "ID3v1 : -", 0
szTimeZero      DB "00:00 / 00:00", 0
szVolLabel      DB "Vol:", 0

szBtnOpen       DB "Ouvrir...", 0
szBtnPlay       DB "Lecture", 0
szBtnPause      DB "Pause", 0
szBtnStop       DB "Stop", 0
szBtnPrev       DB "Prec.", 0
szBtnNext       DB "Suiv.", 0

szOpenTitle     DB "Choisir un fichier MP3", 0
szFilter        DB "Fichiers MP3 (*.mp3)", 0, "*.mp3", 0
                DB "Tous les fichiers (*.*)", 0, "*.*", 0, 0

szErrTitle      DB "Erreur", 0
szErrMciOpen    DB "Impossible d'ouvrir le fichier MP3.", 0

; Commandes MCI
szMciOpenPre    DB 'open "', 0
szMciOpenSuf    DB '" type mpegvideo alias mp3', 0
szMciTimeMs     DB "set mp3 time format milliseconds", 0
szMciLen        DB "status mp3 length", 0
szMciPos        DB "status mp3 position", 0
szMciMode       DB "status mp3 mode", 0
szMciSeekPre    DB "seek mp3 to ", 0
szMciSeekStart  DB "seek mp3 to start", 0
szMciVolPre     DB "setaudio mp3 volume to ", 0
szMciPlay       DB "play mp3", 0
szMciPause      DB "pause mp3", 0
szMciStop       DB "stop mp3", 0
szMciClose      DB "close mp3", 0
szStopped       DB "stopped", 0

; Etat
bFileLoaded     DD 0
bIsPlaying      DD 0
dwTotalMs       DD 0
dwCurMs         DD 0
dwVolume        DD 800

; ============================================================================
.DATA?
; ============================================================================
hInstance       DD ?
hMainWnd        DD ?
hLabelFile      DD ?
hLabelId3       DD ?
hScrollBar      DD ?
hLabelTime      DD ?
hScrollVol      DD ?
hListBox        DD ?

wc              WNDCLASSEXA <>
msg             MSG <>
ofn             OPENFILENAMEA <>

szFilePath      DB 260 DUP (?)
szMciCmd        DB 512 DUP (?)
szMciRet        DB 64 DUP (?)
szTimeBuf       DB 32 DUP (?)
szId3Raw        DB 128 DUP (?)
szId3Text       DB 96 DUP (?)
dwBytesRead     DD ?

; ============================================================================
.CODE
; ============================================================================
START:
    push    NULL
    call    GetModuleHandleA
    mov     [hInstance], eax

    ; Remplir WNDCLASSEXA
    mov     [wc.wc_cbSize], SIZE WNDCLASSEXA
    mov     [wc.wc_style], 0
    mov     [wc.wc_lpfnWndProc], OFFSET WndProc
    mov     [wc.wc_cbClsExtra], 0
    mov     [wc.wc_cbWndExtra], 0
    mov     eax, [hInstance]
    mov     [wc.wc_hInstance], eax

    push    100
    push    [hInstance]
    call    LoadIconA
    mov     [wc.wc_hIcon], eax
    mov     [wc.wc_hIconSm], eax

    push    IDC_ARROW
    push    NULL
    call    LoadCursorA
    mov     [wc.wc_hCursor], eax

    mov     [wc.wc_hbrBackground], COLOR_BTNFACE + 1
    mov     [wc.wc_lpszMenuName], NULL
    mov     [wc.wc_lpszClassName], OFFSET szClassName

    push    OFFSET wc
    call    RegisterClassExA
    test    eax, eax
    jz      @@Exit

    ; Creer la fenetre principale (460 x 340)
    push    NULL
    push    [hInstance]
    push    NULL
    push    NULL
    push    340
    push    460
    push    CW_USEDEFAULT
    push    CW_USEDEFAULT
    push    WS_MAIN
    push    OFFSET szWindowTitle
    push    OFFSET szClassName
    push    0
    call    CreateWindowExA
    test    eax, eax
    jz      @@Exit
    mov     [hMainWnd], eax

    push    SW_SHOWNORMAL
    push    [hMainWnd]
    call    ShowWindow

    push    [hMainWnd]
    call    UpdateWindow

    ; Boucle de messages
@@MsgLoop:
    push    0
    push    0
    push    NULL
    push    OFFSET msg
    call    GetMessageA
    test    eax, eax
    jz      @@Exit

    ; Intercepter les raccourcis clavier globalement dans la fenetre
    cmp     [msg.msg_message], WM_KEYDOWN
    jne     @@NormalMsg
    mov     eax, [msg.msg_wParam]
    cmp     eax, VK_SPACE
    je      @@HandleKey
    cmp     eax, VK_LEFT
    je      @@HandleKey
    cmp     eax, VK_RIGHT
    je      @@HandleKey
    jmp     @@NormalMsg
@@HandleKey:
    push    0
    push    eax
    push    WM_KEYDOWN
    push    [hMainWnd]
    call    SendMessageA
    jmp     @@MsgLoop

@@NormalMsg:
    push    OFFSET msg
    call    TranslateMessage

    push    OFFSET msg
    call    DispatchMessageA
    jmp     @@MsgLoop

@@Exit:
    push    0
    call    ExitProcess

; ============================================================================
; WndProc(hwnd, uMsg, wParam, lParam)
; ============================================================================
WndProc PROC hwnd:DWORD, uMsg:DWORD, wParam:DWORD, lParam:DWORD
    mov     eax, [uMsg]

    cmp     eax, WM_CREATE
    je      @@OnCreate
    cmp     eax, WM_COMMAND
    je      @@OnCommand
    cmp     eax, WM_TIMER
    je      @@OnTimer
    cmp     eax, WM_HSCROLL
    je      @@OnHScroll
    cmp     eax, WM_CTLCOLORSTATIC
    je      @@OnCtlColorStatic
    cmp     eax, WM_DROPFILES
    je      @@OnDropFiles
    cmp     eax, WM_KEYDOWN
    je      @@OnKeyDown
    cmp     eax, WM_DESTROY
    je      @@OnDestroy

    push    [lParam]
    push    [wParam]
    push    [uMsg]
    push    [hwnd]
    call    DefWindowProcA
    ret

@@OnCreate:
    ; Activer le Drag & Drop
    push    TRUE
    push    [hwnd]
    call    DragAcceptFiles

    ; Label du fichier
    push    NULL
    push    [hInstance]
    push    ID_LABEL_FILE
    push    [hwnd]
    push    20
    push    430
    push    12
    push    12
    push    WS_CHILD OR WS_VISIBLE OR SS_LEFT OR SS_PATHELLIPSIS
    push    OFFSET szNoFile
    push    OFFSET szStaticClass
    push    0
    call    CreateWindowExA
    mov     [hLabelFile], eax

    ; Label ID3v1
    push    NULL
    push    [hInstance]
    push    ID_LABEL_ID3
    push    [hwnd]
    push    20
    push    430
    push    34
    push    12
    push    WS_CHILD OR WS_VISIBLE OR SS_LEFT OR SS_PATHELLIPSIS
    push    OFFSET szNoId3
    push    OFFSET szStaticClass
    push    0
    call    CreateWindowExA
    mov     [hLabelId3], eax

    ; Barre de defilement position
    push    NULL
    push    [hInstance]
    push    ID_SCROLL_POS
    push    [hwnd]
    push    18
    push    325
    push    60
    push    12
    push    WS_CHILD OR WS_VISIBLE OR SBS_HORZ
    push    NULL
    push    OFFSET szScrollClass
    push    0
    call    CreateWindowExA
    mov     [hScrollBar], eax

    ; Label du temps (00:00 / 00:00)
    push    NULL
    push    [hInstance]
    push    ID_LABEL_TIME
    push    [hwnd]
    push    18
    push    95
    push    61
    push    345
    push    WS_CHILD OR WS_VISIBLE OR SS_LEFT
    push    OFFSET szTimeZero
    push    OFFSET szStaticClass
    push    0
    call    CreateWindowExA
    mov     [hLabelTime], eax

    ; Label Volume
    push    NULL
    push    [hInstance]
    push    0
    push    [hwnd]
    push    18
    push    30
    push    89
    push    12
    push    WS_CHILD OR WS_VISIBLE OR SS_LEFT
    push    OFFSET szVolLabel
    push    OFFSET szStaticClass
    push    0
    call    CreateWindowExA

    ; Barre de defilement Volume (0..1000)
    push    NULL
    push    [hInstance]
    push    ID_SCROLL_VOL
    push    [hwnd]
    push    18
    push    130
    push    88
    push    45
    push    WS_CHILD OR WS_VISIBLE OR SBS_HORZ
    push    NULL
    push    OFFSET szScrollClass
    push    0
    call    CreateWindowExA
    mov     [hScrollVol], eax

    push    TRUE
    push    1000
    push    0
    push    SB_CTL
    push    [hScrollVol]
    call    SetScrollRange

    push    TRUE
    push    [dwVolume]
    push    SB_CTL
    push    [hScrollVol]
    call    SetScrollPos

    ; Boutons (Ouvrir, Lecture, Pause, Stop, Prec., Suiv.)
    push    NULL
    push    [hInstance]
    push    ID_BTN_OPEN
    push    [hwnd]
    push    26
    push    68
    push    118
    push    12
    push    WS_CHILD OR WS_VISIBLE OR BS_PUSHBUTTON
    push    OFFSET szBtnOpen
    push    OFFSET szButtonClass
    push    0
    call    CreateWindowExA

    push    NULL
    push    [hInstance]
    push    ID_BTN_PLAY
    push    [hwnd]
    push    26
    push    68
    push    118
    push    86
    push    WS_CHILD OR WS_VISIBLE OR BS_PUSHBUTTON
    push    OFFSET szBtnPlay
    push    OFFSET szButtonClass
    push    0
    call    CreateWindowExA

    push    NULL
    push    [hInstance]
    push    ID_BTN_PAUSE
    push    [hwnd]
    push    26
    push    68
    push    118
    push    160
    push    WS_CHILD OR WS_VISIBLE OR BS_PUSHBUTTON
    push    OFFSET szBtnPause
    push    OFFSET szButtonClass
    push    0
    call    CreateWindowExA

    push    NULL
    push    [hInstance]
    push    ID_BTN_STOP
    push    [hwnd]
    push    26
    push    68
    push    118
    push    234
    push    WS_CHILD OR WS_VISIBLE OR BS_PUSHBUTTON
    push    OFFSET szBtnStop
    push    OFFSET szButtonClass
    push    0
    call    CreateWindowExA

    push    NULL
    push    [hInstance]
    push    ID_BTN_PREV
    push    [hwnd]
    push    26
    push    68
    push    118
    push    308
    push    WS_CHILD OR WS_VISIBLE OR BS_PUSHBUTTON
    push    OFFSET szBtnPrev
    push    OFFSET szButtonClass
    push    0
    call    CreateWindowExA

    push    NULL
    push    [hInstance]
    push    ID_BTN_NEXT
    push    [hwnd]
    push    26
    push    68
    push    118
    push    382
    push    WS_CHILD OR WS_VISIBLE OR BS_PUSHBUTTON
    push    OFFSET szBtnNext
    push    OFFSET szButtonClass
    push    0
    call    CreateWindowExA

    ; Liste de lecture (LISTBOX)
    push    NULL
    push    [hInstance]
    push    ID_LIST_PLAYLIST
    push    [hwnd]
    push    140
    push    436
    push    154
    push    12
    push    WS_CHILD OR WS_VISIBLE OR WS_BORDER OR WS_VSCROLL OR LBS_NOTIFY
    push    NULL
    push    OFFSET szListClass
    push    0
    call    CreateWindowExA
    mov     [hListBox], eax

    ; Timer toutes les 500 ms
    push    NULL
    push    500
    push    ID_TIMER_UPDATE
    push    [hwnd]
    call    SetTimer

    xor     eax, eax
    ret

@@OnCommand:
    mov     eax, [wParam]
    mov     edx, eax
    and     eax, 0FFFFh             ; LOWORD = ID
    shr     edx, 16                 ; HIWORD = notification

    cmp     eax, ID_BTN_OPEN
    je      @@CmdOpen
    cmp     eax, ID_BTN_PLAY
    je      @@CmdPlay
    cmp     eax, ID_BTN_PAUSE
    je      @@CmdPause
    cmp     eax, ID_BTN_STOP
    je      @@CmdStop
    cmp     eax, ID_BTN_PREV
    je      @@CmdPrev
    cmp     eax, ID_BTN_NEXT
    je      @@CmdNext
    cmp     eax, ID_LIST_PLAYLIST
    je      @@CmdList
    xor     eax, eax
    ret

@@CmdOpen:
    push    [hwnd]
    call    OpenMp3Dialog
    xor     eax, eax
    ret

@@CmdPlay:
    cmp     [bFileLoaded], 0
    je      @@CmdDone
    push    0
    push    0
    push    0
    push    OFFSET szMciPlay
    call    mciSendStringA
    mov     [bIsPlaying], 1
    jmp     @@CmdDone

@@CmdPause:
    cmp     [bFileLoaded], 0
    je      @@CmdDone
    push    0
    push    0
    push    0
    push    OFFSET szMciPause
    call    mciSendStringA
    mov     [bIsPlaying], 0
    jmp     @@CmdDone

@@CmdStop:
    cmp     [bFileLoaded], 0
    je      @@CmdDone
    mov     [bIsPlaying], 0
    push    0
    push    0
    push    0
    push    OFFSET szMciStop
    call    mciSendStringA

    push    0
    push    0
    push    0
    push    OFFSET szMciSeekStart
    call    mciSendStringA

    call    UpdateTimeDisplay
    jmp     @@CmdDone

@@CmdPrev:
    call    PlayPrevTrack
    jmp     @@CmdDone

@@CmdNext:
    call    PlayNextTrack
    jmp     @@CmdDone

@@CmdList:
    cmp     edx, LBN_DBLCLK
    jne     @@CmdDone
    call    PlaySelectedTrack

@@CmdDone:
    xor     eax, eax
    ret

@@OnTimer:
    cmp     [bFileLoaded], 0
    je      @@TimerDone
    call    UpdateTimeDisplay

    ; Verifier si le morceau est termine pour enchainer
    cmp     [bIsPlaying], 1
    jne     @@TimerDone
    push    0
    push    64
    push    OFFSET szMciRet
    push    OFFSET szMciMode
    call    mciSendStringA

    mov     esi, OFFSET szMciRet
    mov     edi, OFFSET szStopped
    call    StrCmp
    test    eax, eax
    jnz     @@TimerDone

    ; Fin du morceau -> morceau suivant
    call    PlayNextTrack

@@TimerDone:
    xor     eax, eax
    ret

@@OnHScroll:
    mov     eax, [lParam]
    cmp     eax, [hScrollVol]
    je      @@HandleVolScroll
    cmp     eax, [hScrollBar]
    je      @@HandlePosScroll
    xor     eax, eax
    ret

@@HandleVolScroll:
    mov     eax, [wParam]
    and     eax, 0FFFFh
    cmp     eax, SB_THUMBPOSITION
    je      @@VolThumb
    cmp     eax, SB_THUMBTRACK
    je      @@VolThumb
    cmp     eax, SB_LINELEFT
    je      @@VolDec
    cmp     eax, SB_PAGELEFT
    je      @@VolDecPage
    cmp     eax, SB_LINERIGHT
    je      @@VolInc
    cmp     eax, SB_PAGERIGHT
    je      @@VolIncPage
    xor     eax, eax
    ret
@@VolThumb:
    mov     eax, [wParam]
    shr     eax, 16
    jmp     @@SetVol
@@VolDec:
    mov     eax, [dwVolume]
    sub     eax, 50
    jns     @@SetVol
    xor     eax, eax
    jmp     @@SetVol
@@VolDecPage:
    mov     eax, [dwVolume]
    sub     eax, 150
    jns     @@SetVol
    xor     eax, eax
    jmp     @@SetVol
@@VolInc:
    mov     eax, [dwVolume]
    add     eax, 50
    cmp     eax, 1000
    jbe     @@SetVol
    mov     eax, 1000
    jmp     @@SetVol
@@VolIncPage:
    mov     eax, [dwVolume]
    add     eax, 150
    cmp     eax, 1000
    jbe     @@SetVol
    mov     eax, 1000
@@SetVol:
    mov     [dwVolume], eax
    push    TRUE
    push    eax
    push    SB_CTL
    push    [hScrollVol]
    call    SetScrollPos
    call    ApplyVolume
    xor     eax, eax
    ret

@@HandlePosScroll:
    cmp     [bFileLoaded], 0
    je      @@HScrollDone
    mov     eax, [wParam]
    and     eax, 0FFFFh
    cmp     eax, SB_THUMBPOSITION
    je      @@DoSeekThumb
    cmp     eax, SB_THUMBTRACK
    je      @@DoSeekThumb
    cmp     eax, SB_LINELEFT
    je      @@DoSeekLeft
    cmp     eax, SB_PAGELEFT
    je      @@DoSeekPageLeft
    cmp     eax, SB_LINERIGHT
    je      @@DoSeekRight
    cmp     eax, SB_PAGERIGHT
    je      @@DoSeekPageRight
    jmp     @@HScrollDone

@@DoSeekThumb:
    mov     eax, [wParam]
    shr     eax, 16
    imul    eax, 1000
    jmp     @@ExecSeek
@@DoSeekLeft:
    mov     eax, [dwCurMs]
    sub     eax, 5000
    jns     @@ExecSeek
    xor     eax, eax
    jmp     @@ExecSeek
@@DoSeekPageLeft:
    mov     eax, [dwCurMs]
    sub     eax, 15000
    jns     @@ExecSeek
    xor     eax, eax
    jmp     @@ExecSeek
@@DoSeekRight:
    mov     eax, [dwCurMs]
    add     eax, 5000
    cmp     eax, [dwTotalMs]
    jbe     @@ExecSeek
    mov     eax, [dwTotalMs]
    jmp     @@ExecSeek
@@DoSeekPageRight:
    mov     eax, [dwCurMs]
    add     eax, 15000
    cmp     eax, [dwTotalMs]
    jbe     @@ExecSeek
    mov     eax, [dwTotalMs]

@@ExecSeek:
    call    SeekToMs
@@HScrollDone:
    xor     eax, eax
    ret

@@OnDropFiles:
    ; Nombre de fichiers deposes
    push    0
    push    NULL
    push    0FFFFFFFFh
    push    [wParam]
    call    DragQueryFileA
    mov     ecx, eax
    test    ecx, ecx
    jz      @@DropDone

    xor     ebx, ebx                ; index = 0
@@DropLoop:
    push    ecx
    push    260
    push    OFFSET szFilePath
    push    ebx
    push    [wParam]
    call    DragQueryFileA

    push    OFFSET szFilePath
    push    0
    push    LB_ADDSTRING
    push    [hListBox]
    call    SendMessageA

    ; Si c'est le premier fichier depose, le selectionner et le lire
    test    ebx, ebx
    jnz     @@DropNext
    push    0
    push    eax
    push    LB_SETCURSEL
    push    [hListBox]
    call    SendMessageA
    call    LoadAndPlayCurrentPath

@@DropNext:
    pop     ecx
    inc     ebx
    cmp     ebx, ecx
    jb      @@DropLoop

@@DropDone:
    push    [wParam]
    call    DragFinish
    xor     eax, eax
    ret

@@OnKeyDown:
    cmp     [bFileLoaded], 0
    je      @@KeyDone
    mov     eax, [wParam]
    cmp     eax, VK_SPACE
    je      @@KeySpace
    cmp     eax, VK_LEFT
    je      @@KeyLeft
    cmp     eax, VK_RIGHT
    je      @@KeyRight
    jmp     @@KeyDone

@@KeySpace:
    cmp     [bIsPlaying], 1
    je      @@CmdPause
    jmp     @@CmdPlay

@@KeyLeft:
    mov     eax, [dwCurMs]
    sub     eax, 5000
    jns     @@KeySeek
    xor     eax, eax
@@KeySeek:
    call    SeekToMs
    jmp     @@KeyDone

@@KeyRight:
    mov     eax, [dwCurMs]
    add     eax, 5000
    cmp     eax, [dwTotalMs]
    jbe     @@KeySeek
    mov     eax, [dwTotalMs]
    jmp     @@KeySeek

@@KeyDone:
    xor     eax, eax
    ret

@@OnCtlColorStatic:
    push    TRANSPARENT
    push    [wParam]
    call    SetBkMode
    push    COLOR_BTNFACE
    call    GetSysColorBrush
    ret

@@OnDestroy:
    push    ID_TIMER_UPDATE
    push    [hwnd]
    call    KillTimer

    push    0
    push    0
    push    0
    push    OFFSET szMciClose
    call    mciSendStringA

    push    0
    call    PostQuitMessage
    xor     eax, eax
    ret
WndProc ENDP

; ============================================================================
; OpenMp3Dialog(hwnd)
; ============================================================================
OpenMp3Dialog PROC hwnd:DWORD
    mov     BYTE PTR [szFilePath], 0

    mov     [ofn.ofn_lStructSize], SIZE OPENFILENAMEA
    mov     eax, [hwnd]
    mov     [ofn.ofn_hwndOwner], eax
    mov     eax, [hInstance]
    mov     [ofn.ofn_hInstance], eax
    mov     [ofn.ofn_lpstrFilter], OFFSET szFilter
    mov     [ofn.ofn_nFilterIndex], 1
    mov     [ofn.ofn_lpstrFile], OFFSET szFilePath
    mov     [ofn.ofn_nMaxFile], 260
    mov     [ofn.ofn_lpstrTitle], OFFSET szOpenTitle
    mov     [ofn.ofn_Flags], OFN_FILEMUSTEXIST OR OFN_PATHMUSTEXIST OR OFN_HIDEREADONLY

    push    OFFSET ofn
    call    GetOpenFileNameA
    test    eax, eax
    jz      @@OpenCancel

    ; Ajouter a la playlist et selectionner
    push    OFFSET szFilePath
    push    0
    push    LB_ADDSTRING
    push    [hListBox]
    call    SendMessageA

    push    0
    push    eax
    push    LB_SETCURSEL
    push    [hListBox]
    call    SendMessageA

    call    LoadAndPlayCurrentPath

@@OpenCancel:
    ret
OpenMp3Dialog ENDP

; ============================================================================
; LoadAndPlayCurrentPath : Charge szFilePath via MCI, lit ID3v1 et joue
; ============================================================================
LoadAndPlayCurrentPath PROC
    push    0
    push    0
    push    0
    push    OFFSET szMciClose
    call    mciSendStringA

    ; Construire "open "<chemin>" type mpegvideo alias mp3"
    mov     edi, OFFSET szMciCmd
    mov     esi, OFFSET szMciOpenPre
@@CpPre:
    lodsb
    test    al, al
    jz      @@CpPath
    stosb
    jmp     @@CpPre
@@CpPath:
    mov     esi, OFFSET szFilePath
@@CpPathL:
    lodsb
    test    al, al
    jz      @@CpSuf
    stosb
    jmp     @@CpPathL
@@CpSuf:
    mov     esi, OFFSET szMciOpenSuf
@@CpSufL:
    lodsb
    stosb
    test    al, al
    jnz     @@CpSufL

    push    0
    push    0
    push    0
    push    OFFSET szMciCmd
    call    mciSendStringA
    test    eax, eax
    jnz     @@LoadErr

    mov     [bFileLoaded], 1

    push    0
    push    0
    push    0
    push    OFFSET szMciTimeMs
    call    mciSendStringA

    push    0
    push    64
    push    OFFSET szMciRet
    push    OFFSET szMciLen
    call    mciSendStringA

    mov     esi, OFFSET szMciRet
    call    Atoi
    mov     [dwTotalMs], eax

    xor     edx, edx
    mov     ecx, 1000
    div     ecx
    push    TRUE
    push    eax
    push    0
    push    SB_CTL
    push    [hScrollBar]
    call    SetScrollRange

    push    OFFSET szFilePath
    push    [hLabelFile]
    call    SetWindowTextA

    call    ReadId3v1Tag
    call    ApplyVolume

    push    0
    push    0
    push    0
    push    OFFSET szMciPlay
    call    mciSendStringA
    mov     [bIsPlaying], 1

    call    UpdateTimeDisplay
    ret

@@LoadErr:
    mov     [bFileLoaded], 0
    mov     [bIsPlaying], 0
    push    0
    push    OFFSET szErrTitle
    push    OFFSET szErrMciOpen
    push    [hMainWnd]
    call    MessageBoxA
    ret
LoadAndPlayCurrentPath ENDP

; ============================================================================
; Playlist : PlaySelectedTrack / PlayNextTrack / PlayPrevTrack
; ============================================================================
PlaySelectedTrack PROC
    push    0
    push    0
    push    LB_GETCURSEL
    push    [hListBox]
    call    SendMessageA
    cmp     eax, -1
    je      @@PsDone

    push    OFFSET szFilePath
    push    eax
    push    LB_GETTEXT
    push    [hListBox]
    call    SendMessageA
    call    LoadAndPlayCurrentPath
@@PsDone:
    ret
PlaySelectedTrack ENDP

PlayNextTrack PROC
    push    0
    push    0
    push    LB_GETCOUNT
    push    [hListBox]
    call    SendMessageA
    test    eax, eax
    jz      @@PnDone
    mov     ebx, eax                ; count

    push    0
    push    0
    push    LB_GETCURSEL
    push    [hListBox]
    call    SendMessageA
    inc     eax
    cmp     eax, ebx
    jb      @@PnSet
    xor     eax, eax                ; boucler au debut
@@PnSet:
    push    0
    push    eax
    push    LB_SETCURSEL
    push    [hListBox]
    call    SendMessageA
    call    PlaySelectedTrack
@@PnDone:
    ret
PlayNextTrack ENDP

PlayPrevTrack PROC
    push    0
    push    0
    push    LB_GETCOUNT
    push    [hListBox]
    call    SendMessageA
    test    eax, eax
    jz      @@PpDone
    mov     ebx, eax                ; count

    push    0
    push    0
    push    LB_GETCURSEL
    push    [hListBox]
    call    SendMessageA
    dec     eax
    jns     @@PpSet
    mov     eax, ebx
    dec     eax                     ; boucler a la fin
@@PpSet:
    push    0
    push    eax
    push    LB_SETCURSEL
    push    [hListBox]
    call    SendMessageA
    call    PlaySelectedTrack
@@PpDone:
    ret
PlayPrevTrack ENDP

; ============================================================================
; SeekToMs : EAX = position en millisecondes
; ============================================================================
SeekToMs PROC
    push    eax
    mov     edi, OFFSET szMciCmd
    mov     esi, OFFSET szMciSeekPre
@@SkPre:
    lodsb
    test    al, al
    jz      @@SkNum
    stosb
    jmp     @@SkPre
@@SkNum:
    pop     eax
    call    Itoa

    push    0
    push    0
    push    0
    push    OFFSET szMciCmd
    call    mciSendStringA

    cmp     [bIsPlaying], 1
    jne     @@SkUpd
    push    0
    push    0
    push    0
    push    OFFSET szMciPlay
    call    mciSendStringA
@@SkUpd:
    call    UpdateTimeDisplay
    ret
SeekToMs ENDP

; ============================================================================
; ApplyVolume : Applique dwVolume (0..1000) via MCI
; ============================================================================
ApplyVolume PROC
    cmp     [bFileLoaded], 0
    je      @@VolDone
    mov     edi, OFFSET szMciCmd
    mov     esi, OFFSET szMciVolPre
@@VolPre:
    lodsb
    test    al, al
    jz      @@VolNum
    stosb
    jmp     @@VolPre
@@VolNum:
    mov     eax, [dwVolume]
    call    Itoa

    push    0
    push    0
    push    0
    push    OFFSET szMciCmd
    call    mciSendStringA
@@VolDone:
    ret
ApplyVolume ENDP

; ============================================================================
; ReadId3v1Tag : Lit les 128 derniers octets de szFilePath et affiche Titre - Artiste
; ============================================================================
ReadId3v1Tag PROC
    push    NULL
    push    FILE_ATTRIBUTE_NORM
    push    OPEN_EXISTING
    push    NULL
    push    FILE_SHARE_READ
    push    GENERIC_READ
    push    OFFSET szFilePath
    call    CreateFileA
    cmp     eax, INVALID_HANDLE_VAL
    je      @@NoTag
    mov     ebx, eax                ; hFile

    push    FILE_END
    push    NULL
    push    -128
    push    ebx
    call    SetFilePointer
    cmp     eax, -1
    je      @@CloseNoTag

    push    NULL
    push    OFFSET dwBytesRead
    push    128
    push    OFFSET szId3Raw
    push    ebx
    call    ReadFile

    push    ebx
    call    CloseHandle

    cmp     [dwBytesRead], 128
    jne     @@NoTag

    ; Verifier signature "TAG"
    cmp     BYTE PTR [szId3Raw], 'T'
    jne     @@NoTag
    cmp     BYTE PTR [szId3Raw+1], 'A'
    jne     @@NoTag
    cmp     BYTE PTR [szId3Raw+2], 'G'
    jne     @@NoTag

    ; Copier Titre (30 octets a +3) en supprimant les espaces de fin
    mov     edi, OFFSET szId3Text
    mov     esi, OFFSET szId3Raw + 3
    mov     ecx, 30
    call    CopyTrimmed

    mov     BYTE PTR [edi], ' '
    inc     edi
    mov     BYTE PTR [edi], '-'
    inc     edi
    mov     BYTE PTR [edi], ' '
    inc     edi

    ; Copier Artiste (30 octets a +33)
    mov     esi, OFFSET szId3Raw + 33
    mov     ecx, 30
    call    CopyTrimmed
    mov     BYTE PTR [edi], 0

    push    OFFSET szId3Text
    push    [hLabelId3]
    call    SetWindowTextA
    ret

@@CloseNoTag:
    push    ebx
    call    CloseHandle
@@NoTag:
    push    OFFSET szNoId3
    push    [hLabelId3]
    call    SetWindowTextA
    ret
ReadId3v1Tag ENDP

; CopyTrimmed : ESI = src, ECX = maxLen, EDI = dst -> copie et avance EDI
CopyTrimmed PROC
    push    ebx
    mov     ebx, edi                ; debut dans dst
@@CtLoop:
    lodsb
    test    al, al
    jz      @@CtTrim
    stosb
    loop    @@CtLoop
@@CtTrim:
    cmp     edi, ebx
    jbe     @@CtDone
    cmp     BYTE PTR [edi-1], ' '
    jne     @@CtDone
    dec     edi
    jmp     @@CtTrim
@@CtDone:
    pop     ebx
    ret
CopyTrimmed ENDP

; ============================================================================
; UpdateTimeDisplay : Met a jour la barre de defilement et "MM:SS / MM:SS"
; ============================================================================
UpdateTimeDisplay PROC
    push    0
    push    64
    push    OFFSET szMciRet
    push    OFFSET szMciPos
    call    mciSendStringA
    test    eax, eax
    jnz     @@UpdDone

    mov     esi, OFFSET szMciRet
    call    Atoi
    mov     [dwCurMs], eax

    xor     edx, edx
    mov     ecx, 1000
    div     ecx
    push    TRUE
    push    eax
    push    SB_CTL
    push    [hScrollBar]
    call    SetScrollPos

    mov     edi, OFFSET szTimeBuf
    mov     eax, [dwCurMs]
    call    FormatTimeMs

    mov     BYTE PTR [edi], ' '
    inc     edi
    mov     BYTE PTR [edi], '/'
    inc     edi
    mov     BYTE PTR [edi], ' '
    inc     edi

    mov     eax, [dwTotalMs]
    call    FormatTimeMs
    mov     BYTE PTR [edi], 0

    push    OFFSET szTimeBuf
    push    [hLabelTime]
    call    SetWindowTextA

@@UpdDone:
    ret
UpdateTimeDisplay ENDP

; ============================================================================
; FormatTimeMs : EAX = ms, EDI = buffer sortie -> ecrit "MM:SS" et avance EDI
; ============================================================================
FormatTimeMs PROC
    xor     edx, edx
    mov     ecx, 1000
    div     ecx
    xor     edx, edx
    mov     ecx, 60
    div     ecx
    push    edx
    call    FormatTwoDigits
    mov     BYTE PTR [edi], ':'
    inc     edi
    pop     eax
    call    FormatTwoDigits
    ret
FormatTimeMs ENDP

FormatTwoDigits PROC
    cmp     eax, 99
    jbe     @@FtdOk
    mov     eax, 99
@@FtdOk:
    xor     edx, edx
    mov     ecx, 10
    div     ecx
    add     al, '0'
    stosb
    mov     al, dl
    add     al, '0'
    stosb
    ret
FormatTwoDigits ENDP

; ============================================================================
; StrCmp : ESI = s1, EDI = s2 -> EAX = 0 si egal
; ============================================================================
StrCmp PROC
@@ScLoop:
    mov     al, [esi]
    mov     dl, [edi]
    cmp     al, dl
    jne     @@ScDiff
    test    al, al
    jz      @@ScEq
    inc     esi
    inc     edi
    jmp     @@ScLoop
@@ScEq:
    xor     eax, eax
    ret
@@ScDiff:
    mov     eax, 1
    ret
StrCmp ENDP

; ============================================================================
; Atoi : ESI = chaine ASCII -> EAX = entier non signe
; ============================================================================
Atoi PROC
    xor     eax, eax
@@AtoiLoop:
    movzx   ecx, BYTE PTR [esi]
    inc     esi
    cmp     cl, '0'
    jb      @@AtoiDone
    cmp     cl, '9'
    ja      @@AtoiDone
    sub     cl, '0'
    imul    eax, 10
    add     eax, ecx
    jmp     @@AtoiLoop
@@AtoiDone:
    ret
Atoi ENDP

; ============================================================================
; Itoa : EAX = entier non signe, EDI = buffer sortie -> ecrit chaine + '\0'
; ============================================================================
Itoa PROC
    xor     ecx, ecx
    mov     ebx, 10
@@ItoaDiv:
    xor     edx, edx
    div     ebx
    push    edx
    inc     ecx
    test    eax, eax
    jnz     @@ItoaDiv
@@ItoaPop:
    pop     eax
    add     al, '0'
    stosb
    loop    @@ItoaPop
    mov     BYTE PTR [edi], 0
    ret
Itoa ENDP

END START
