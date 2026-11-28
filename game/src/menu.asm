; KINCORE pause / settings menu (Esc).
; While it is open the match is paused (main.asm skips game_update).
; Mouse: hover a row, left-click to change it (left/right half of the value
; steps down/up). Keyboard: Up/Down select, Left/Right change, Enter activates.
; Settings persist in kincore.cfg through main.asm's save_cfg.
%include "macros.inc"

extern ui_rect, ui_text
extern sb_buf, sb_reset, sb_str, sb_int, sb_chr
extern g_mouse_x, g_mouse_y, g_ss, g_ss_lock, g_perf_on, g_hwnd, g_rclick
extern mon_count, mon_index, cycle_req, save_cfg
extern DestroyWindow

global menu_toggle, menu_key, menu_click, menu_update, menu_draw
global g_menu_open, g_vol_master, g_vol_music, g_vol_sfx, g_quality, g_show_fps

C_INK     equ 0xFF0F0806
C_INK50   equ 0x800F0806
C_PANEL   equ 0xFF261A15
C_PANEL2  equ 0xFF3A2A22
C_AMBER   equ 0xFF3DBEFF
C_WHITE   equ 0xFFFAF5F2
C_HULLL   equ 0xFFEADCD5
C_HULL2   equ 0xFF927A6F
C_BLUE3   equ 0xFFFF8B3B

N_ITEMS   equ 9
PX        equ 510                       ; panel
PY        equ 190
PW        equ 900
PH        equ 700
ROW_X     equ 540
ROW_W     equ 540
ROW_Y     equ 290
ROW_H     equ 52
VAL_L     equ 860                       ; value column: left arrow .. right arrow
VAL_R     equ 1060

; item kinds
K_ACTION  equ 0
K_VOLUME  equ 1
K_ENUM    equ 2
K_BOOL    equ 3

section .data
align 8
g_vol_master dd 80
g_vol_music  dd 70
g_vol_sfx    dd 100
g_quality    dd 0                       ; 0 auto, 1 fast (1x), 2 sharp (2x)
g_show_fps   dd 1

s_title   db "PAUSED", 0
s_sub     db "SETTINGS", 0
i0 db "RESUME", 0
i1 db "MASTER VOLUME", 0
i2 db "MUSIC VOLUME", 0
i3 db "EFFECTS VOLUME", 0
i4 db "GRAPHICS", 0
i5 db "MONITOR", 0
i6 db "FPS COUNTER", 0
i7 db "PERFORMANCE OVERLAY", 0
i8 db "QUIT GAME", 0
item_names dq i0, i1, i2, i3, i4, i5, i6, i7, i8
item_kind  dd K_ACTION, K_VOLUME, K_VOLUME, K_VOLUME, K_ENUM, K_ACTION, K_BOOL, K_BOOL, K_ACTION
s_auto    db "AUTO", 0
s_fast    db "FAST  1X", 0
s_sharp   db "SHARP  2X", 0
q_names   dq s_auto, s_fast, s_sharp
s_on      db "ON", 0
s_off     db "OFF", 0
s_of      db " OF ", 0
s_lt      db "<", 0
s_gt      db ">", 0
s_pct     db "%", 0
s_audio   db "NO SOUND IN THE GAME YET. VOLUMES ARE SAVED FOR WHEN IT ARRIVES.", 0
s_help    db "ESC  RESUME      ARROWS  CHOOSE      ENTER / CLICK  CHANGE", 0
s_ctl     db "CONTROLS", 0
c0 db "RIGHT-CLICK   MOVE / ATTACK", 0
c1 db "Q W E R   ABILITIES", 0
c2 db "SPACE   CENTER CAMERA", 0
c3 db "ARROWS   PAN CAMERA", 0
c4 db "Y   CAMERA LOCK", 0
c5 db "F2   NEXT MONITOR", 0
c6 db "F12   SCREENSHOT", 0
c7 db ".   PERFORMANCE", 0
c8 db "`  /  F1   CONSOLE", 0
c9 db "ESC   THIS MENU", 0
ctl_lines dq c0, c1, c2, c3, c4, c5, c6, c7, c8, c9, 0

section .bss
g_menu_open resd 1
sel        resd 1
pend_vk    resd 1                       ; key queued by wndproc
pend_click resd 1
dirty      resd 1
row_tmp    resd 1

section .text

menu_toggle:
    xor dword [g_menu_open], 1
    mov dword [g_rclick], 0             ; no stale move order after closing
    mov dword [sel], 0
    ret

; menu_key(ecx = virtual key), from wndproc: queue only
menu_key:
    mov [pend_vk], ecx
    ret

menu_click:
    mov dword [pend_click], 1
    ret

; which row is the mouse over? -> eax row or -1
hover_row:
    mov eax, [g_mouse_x]
    cmp eax, ROW_X
    jl .none
    cmp eax, ROW_X+ROW_W
    jge .none
    mov eax, [g_mouse_y]
    sub eax, ROW_Y
    jl .none
    xor edx, edx
    mov ecx, ROW_H
    div ecx
    cmp eax, N_ITEMS
    jae .none
    ret
.none:
    mov eax, -1
    ret

; change item ebx by edx (+1 / -1); for actions, edx is ignored
change:
    PROLOGUE
    mov esi, edx
    mov dword [dirty], 1
    cmp ebx, 0
    je .resume
    cmp ebx, 1
    je .vm
    cmp ebx, 2
    je .vmu
    cmp ebx, 3
    je .vs
    cmp ebx, 4
    je .quality
    cmp ebx, 5
    je .monitor
    cmp ebx, 6
    je .fps
    cmp ebx, 7
    je .perf
    ; quit
    mov rcx, [g_hwnd]
    call DestroyWindow
    jmp .out
.resume:
    call menu_toggle
    jmp .out
.vm:
    lea rdi, [g_vol_master]
    jmp .vol
.vmu:
    lea rdi, [g_vol_music]
    jmp .vol
.vs:
    lea rdi, [g_vol_sfx]
.vol:
    imul eax, esi, 10
    add eax, [rdi]
    cmp eax, 0
    jge .v0
    xor eax, eax
.v0:
    cmp eax, 100
    jle .v1
    mov eax, 100
.v1:
    mov [rdi], eax
    jmp .out
.quality:
    mov eax, [g_quality]
    add eax, esi
    add eax, 3
    xor edx, edx
    mov ecx, 3
    div ecx
    mov [g_quality], edx
    call apply_quality
    jmp .out
.monitor:
    mov dword [cycle_req], 1
    jmp .out
.fps:
    xor dword [g_show_fps], 1
    jmp .out
.perf:
    xor dword [g_perf_on], 1
    mov dword [dirty], 0                ; not a saved setting
.out:
    EPILOGUE

; g_quality -> supersampling (auto lets main.asm drop to 1x when slow)
global apply_quality
apply_quality:
    mov eax, [g_quality]
    test eax, eax
    jnz .fixed
    mov dword [g_ss_lock], 0
    ret
.fixed:
    mov [g_ss], eax
    mov dword [g_ss_lock], 1
    ret

; once per frame while open
menu_update:
    PROLOGUE
    cmp dword [g_menu_open], 0
    je .out
    ; mouse hover selects
    call hover_row
    cmp eax, -1
    je .keys
    mov [sel], eax
.keys:
    mov ecx, [pend_vk]
    mov dword [pend_vk], 0
    test ecx, ecx
    jz .click
    mov ebx, [sel]
    cmp ecx, 0x26                       ; up
    jne .k1
    add ebx, N_ITEMS-1
    jmp .wrap
.k1:
    cmp ecx, 0x28                       ; down
    jne .k2
    inc ebx
.wrap:
    mov eax, ebx
    xor edx, edx
    mov ecx, N_ITEMS
    div ecx
    mov [sel], edx
    jmp .click
.k2:
    mov edx, -1
    cmp ecx, 0x25                       ; left
    je .chg
    mov edx, 1
    cmp ecx, 0x27                       ; right
    je .chg_val
    cmp ecx, 0x0D                       ; enter
    je .chg
    cmp ecx, 0x20                       ; space
    je .chg
    jmp .click
.chg_val:
.chg:
    ; left/right on an action row does nothing (no accidental quit)
    mov eax, [sel]
    lea r8, [item_kind]
    cmp dword [r8+rax*4], K_ACTION
    jne .do
    cmp ecx, 0x0D
    je .do
    cmp ecx, 0x20
    jne .click
.do:
    mov ebx, [sel]
    call change
.click:
    cmp dword [pend_click], 0
    je .save
    mov dword [pend_click], 0
    call hover_row
    cmp eax, -1
    je .save
    mov ebx, eax
    mov edx, 1
    mov eax, [g_mouse_x]
    cmp eax, VAL_L+(VAL_R-VAL_L)/2      ; left half of the value: step down
    jge .cl
    cmp eax, VAL_L-20
    jl .cl
    mov edx, -1
.cl:
    call change
.save:
    cmp dword [dirty], 0
    je .out
    mov dword [dirty], 0
    call save_cfg
.out:
    EPILOGUE

; draw string rcx at (xmm0, xmm1), size xmm2, colour r8d, align edx
%macro TXT 6
    LDF xmm0, %1
    LDF xmm1, %2
    LDF xmm2, %3
    lea rcx, [%4]
    mov r8d, %5
    mov edx, %6
    call ui_text
%endmacro

%macro RECT 5
    LDF xmm0, %1
    LDF xmm1, %2
    LDF xmm2, %3
    LDF xmm3, %4
    mov r8d, %5
    call ui_rect
%endmacro

menu_draw:
    PROLOGUE
    cmp dword [g_menu_open], 0
    je .out
    ; dim the game, then the panel
    RECT 0.0, 0.0, 1920.0, 1080.0, C_INK50
    RECT 516.0, 196.0, 900.0, 700.0, C_INK50
    RECT 510.0, 190.0, 900.0, 700.0, C_INK
    RECT 512.0, 192.0, 896.0, 696.0, C_PANEL
    RECT 512.0, 192.0, 896.0, 4.0, C_AMBER
    TXT 540.0, 216.0, 40.0, s_title, C_WHITE, 0
    TXT 1380.0, 230.0, 20.0, s_sub, C_HULL2, 2

    ; rows
    xor ebx, ebx
.row:
    cvtsi2ss xmm1, ebx
    LDF xmm4, 52.0
    mulss xmm1, xmm4
    LDF xmm4, 290.0
    addss xmm1, xmm4
    movss [row_tmp], xmm1
    cmp ebx, [sel]
    jne .label
    LDF xmm0, 540.0
    LDF xmm2, 540.0
    LDF xmm3, 46.0
    mov r8d, C_PANEL2
    call ui_rect
    LDF xmm0, 540.0
    movss xmm1, [row_tmp]
    LDF xmm2, 4.0
    LDF xmm3, 46.0
    mov r8d, C_AMBER
    call ui_rect
.label:
    LDF xmm0, 564.0
    movss xmm1, [row_tmp]
    LDF xmm4, 12.0
    addss xmm1, xmm4
    LDF xmm2, 22.0
    lea rax, [item_names]
    mov rcx, [rax+rbx*8]
    mov r8d, C_HULLL
    cmp ebx, [sel]
    jne .lc
    mov r8d, C_WHITE
.lc:
    xor edx, edx
    call ui_text
    ; value text
    call sb_reset
    lea rax, [item_kind]
    mov eax, [rax+rbx*4]
    cmp eax, K_VOLUME
    je .v_vol
    cmp eax, K_ENUM
    je .v_enum
    cmp eax, K_BOOL
    je .v_bool
    cmp ebx, 5
    jne .next                           ; resume / quit: no value
    mov ecx, [mon_index]
    inc ecx
    call sb_int
    lea rcx, [s_of]
    call sb_str
    mov ecx, [mon_count]
    call sb_int
    jmp .v_draw
.v_vol:
    lea rax, [g_vol_master]
    cmp ebx, 1
    je .vv
    lea rax, [g_vol_music]
    cmp ebx, 2
    je .vv
    lea rax, [g_vol_sfx]
.vv:
    mov ecx, [rax]
    call sb_int
    lea rcx, [s_pct]
    call sb_str
    jmp .v_arrows
.v_enum:
    mov eax, [g_quality]
    lea rcx, [q_names]
    mov rcx, [rcx+rax*8]
    call sb_str
    jmp .v_arrows
.v_bool:
    lea rcx, [s_on]
    lea rax, [g_show_fps]
    cmp ebx, 6
    je .vb
    lea rax, [g_perf_on]
.vb:
    cmp dword [rax], 0
    jne .vb2
    lea rcx, [s_off]
.vb2:
    call sb_str
.v_arrows:
    LDF xmm0, 860.0
    movss xmm1, [row_tmp]
    LDF xmm4, 12.0
    addss xmm1, xmm4
    LDF xmm2, 22.0
    lea rcx, [s_lt]
    mov r8d, C_HULL2
    xor edx, edx
    call ui_text
    LDF xmm0, 1060.0
    movss xmm1, [row_tmp]
    LDF xmm4, 12.0
    addss xmm1, xmm4
    LDF xmm2, 22.0
    lea rcx, [s_gt]
    mov r8d, C_HULL2
    mov edx, 2
    call ui_text
.v_draw:
    LDF xmm0, 960.0
    movss xmm1, [row_tmp]
    LDF xmm4, 12.0
    addss xmm1, xmm4
    LDF xmm2, 22.0
    lea rcx, [sb_buf]
    mov r8d, C_BLUE3
    mov edx, 1
    call ui_text
.next:
    inc ebx
    cmp ebx, N_ITEMS
    jb .row

    ; controls column
    TXT 1120.0, 290.0, 20.0, s_ctl, C_AMBER, 0
    lea rsi, [ctl_lines]
    LDF xmm0, 330.0
    movss [row_tmp], xmm0
.ctl:
    mov rcx, [rsi]
    test rcx, rcx
    jz .ctl_done
    LDF xmm0, 1120.0
    movss xmm1, [row_tmp]
    LDF xmm2, 17.0
    mov r8d, C_HULLL
    xor edx, edx
    call ui_text
    movss xmm0, [row_tmp]
    LDF xmm4, 30.0
    addss xmm0, xmm4
    movss [row_tmp], xmm0
    add rsi, 8
    jmp .ctl
.ctl_done:
    TXT 540.0, 810.0, 16.0, s_audio, C_HULL2, 0
    TXT 540.0, 844.0, 16.0, s_help, C_HULL2, 0
.out:
    EPILOGUE
