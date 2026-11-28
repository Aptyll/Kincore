; KINCORE HUD: rebuilt every frame into the ui.asm batch.
; Style guide rules: opaque panels, 2 px borders, ink drop shadows, alpha only
; at 25/50/100%, HP = team colour, labels uppercase. Layout is in 1080p pixels.
%include "macros.inc"

extern ui_begin, ui_rect, ui_text, ui_textw, fmt_int
extern g_width, g_height, g_cam, g_so, g_time, g_fps
extern perf_overlay, con_draw, menu_draw, g_show_fps
extern g_ships, g_hover, g_ftexts, g_kill_t, g_kill_team
global hud_build

SH_INST   equ 0
SH_TEAM   equ 16
SH_ALIVE  equ 20
SH_HP     equ 24
SH_MAXHP  equ 28
SH_CDQ    equ 60
SH_SLOW   equ 76
SH_OVER   equ 80
SH_RESP   equ 84
SH_FLASH  equ 120
SH_SCORE  equ 124
SH_SIZE   equ 144
FT_X      equ 0
FT_Y      equ 4
FT_Z      equ 8
FT_VAL    equ 12
FT_T      equ 16
FT_COL    equ 20
FT_SIZE   equ 32
MAX_FT    equ 32

; colours, 0xAABBGGRR
C_INK     equ 0xFF0F0806
C_INK50   equ 0x800F0806
C_INK25   equ 0x400F0806
C_PANEL   equ 0xFF261A15
C_PANEL2  equ 0xFF2F211B
C_BLUE0   equ 0xFF57220B
C_BLUE1   equ 0xFFA84615
C_BLUE2   equ 0xFFDB6422
C_BLUE3   equ 0xFFFF8B3B
C_BLUEL   equ 0xFFFFCB8C
C_RED0    equ 0xFF190D56
C_RED1    equ 0xFF291BA1
C_RED2    equ 0xFF2E30D9
C_RED3    equ 0xFF455AFF
C_AMBER   equ 0xFF3DBEFF
C_WHITE   equ 0xFFFAF5F2
C_WHITE50 equ 0x80FAF5F2
C_HULLL   equ 0xFFEADCD5
C_HULL2   equ 0xFF927A6F

section .data
align 16
f_half    dd 0.5
f_sinp    dd 0.81915204
f_cosp    dd 0.57357644
f_ft_time dd 1.1
s_you     db "YOU", 0
s_razor   db "RAZOR", 0
s_slowed  db "SLOWED", 0
s_over    db "OVERCHARGE", 0
s_slash   db " / ", 0
s_lancer  db "LANCER", 0
s_rebuild db "REBUILDING", 0
s_rdest   db "RAZOR DESTROYED", 0
s_ldest   db "LANCER DESTROYED", 0
s_fps     db " FPS", 0
s_hint    db "RIGHT-CLICK  MOVE / ATTACK      Q W E R  ABILITIES", 0
s_hint2   db "SPACE  CENTER      Y  CAMERA LOCK      F2  NEXT MONITOR", 0
s_hint3   db ".  PERFORMANCE      `  CONSOLE      ESC  MENU", 0
s_keys    db "Q", 0, "W", 0, "E", 0, "R", 0
s_ab0     db "RAIL SHOT", 0
s_ab1     db "PHASE FOLD", 0
s_ab2     db "SENSOR SPIKE", 0
s_ab3     db "OVERCHARGE", 0
ab_names  dq s_ab0, s_ab1, s_ab2, s_ab3
ab_cds    dd 6.0, 9.0, 11.0, 28.0
hint_rows dq s_hint, s_hint2, s_hint3, 0
s_blue    db "BLUE", 0
s_red     db "RED", 0

section .bss
alignb 16
W_f       resd 1
H_f       resd 1
px        resd 1
py        resd 1
bw        resd 1
frac      resd 1
loc       resd 8
numbuf    resb 32
strbuf    resb 64

section .text

; project(xmm0 x, xmm1 y, xmm2 z) -> px, py (screen pixels)
project:
    subss xmm0, [g_cam]
    mulss xmm0, [g_so]
    movss xmm3, [W_f]
    mulss xmm3, [f_half]
    addss xmm0, xmm3
    movss [px], xmm0
    subss xmm2, [g_cam+8]
    mulss xmm1, [f_cosp]
    mulss xmm2, [f_sinp]
    subss xmm1, xmm2
    mulss xmm1, [g_so]
    movss xmm3, [H_f]
    mulss xmm3, [f_half]
    subss xmm3, xmm1
    movss [py], xmm3
    ret

; RECT x, y, w, h, colour  (x/y/w/h: float literals)
%macro RECT 5
    LDF xmm0, %1
    LDF xmm1, %2
    LDF xmm2, %3
    LDF xmm3, %4
    mov r8d, %5
    call ui_rect
%endmacro
; rect at (px + dx, py + dy)
%macro RECTP 5
    movss xmm0, [px]
    LDF xmm4, %1
    addss xmm0, xmm4
    movss xmm1, [py]
    LDF xmm4, %2
    addss xmm1, xmm4
    LDF xmm2, %3
    LDF xmm3, %4
    mov r8d, %5
    call ui_rect
%endmacro
; text at (px + dx, py + dy)
%macro TEXTP 6                          ; dx, dy, size, str, colour, align
    movss xmm0, [px]
    LDF xmm4, %1
    addss xmm0, xmm4
    movss xmm1, [py]
    LDF xmm4, %2
    addss xmm1, xmm4
    LDF xmm2, %3
    lea rcx, [%4]
    mov r8d, %5
    mov edx, %6
    call ui_text
%endmacro

; hp_bar(rbx = ship, px/py = top-left, bw = width, xmm? none) height 12
; draws ink frame, dark well, team fill, 100-HP ticks and hit flash
hp_bar:
    PROLOGUE
    movss xmm0, [px]
    LDF xmm4, 2.0
    subss xmm0, xmm4
    movss xmm1, [py]
    subss xmm1, xmm4
    movss xmm2, [bw]
    LDF xmm4, 4.0
    addss xmm2, xmm4
    LDF xmm3, 16.0
    mov r8d, C_INK
    call ui_rect
    movss xmm0, [px]
    movss xmm1, [py]
    movss xmm2, [bw]
    LDF xmm3, 12.0
    mov r8d, C_PANEL2
    call ui_rect
    movss xmm0, [rbx+SH_HP]
    divss xmm0, [rbx+SH_MAXHP]
    xorps xmm1, xmm1
    maxss xmm0, xmm1
    movss [frac], xmm0
    movss xmm2, [bw]
    mulss xmm2, xmm0
    movss xmm0, [px]
    movss xmm1, [py]
    LDF xmm3, 12.0
    mov r8d, C_BLUE3
    cmp dword [rbx+SH_TEAM], 1
    je .col
    mov r8d, C_RED3
.col:
    call ui_rect
    ; ticks every 100 HP
    mov esi, 100
.tick:
    cvtsi2ss xmm0, esi
    comiss xmm0, [rbx+SH_HP]
    jae .ticks_done
    divss xmm0, [rbx+SH_MAXHP]
    mulss xmm0, [bw]
    addss xmm0, [px]
    movss xmm1, [py]
    LDF xmm2, 2.0
    LDF xmm3, 12.0
    mov r8d, C_INK50
    call ui_rect
    add esi, 100
    jmp .tick
.ticks_done:
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_FLASH]
    jae .out
    movss xmm0, [px]
    movss xmm1, [py]
    movss xmm2, [bw]
    LDF xmm3, 12.0
    mov r8d, C_WHITE50
    call ui_rect
.out:
    EPILOGUE

; ---------------------------------------------------------------- world-space bits
ship_overlay:                           ; rbx = ship, r12d = index
    PROLOGUE
    cmp dword [rbx+SH_ALIVE], 0
    je .out
    mov rax, [rbx+SH_INST]
    movss xmm0, [rax+INST_X]
    movss xmm1, [rax+INST_Y]
    movss xmm2, [rax+INST_Z]
    call project
    ; enemy under the cursor: red corner brackets (style guide command rule)
    test r12d, r12d
    jz .bar
    cmp dword [g_hover], 0
    je .bar
    RECTP -64.0, -56.0, 22.0, 5.0, C_RED3
    RECTP -64.0, -56.0, 5.0, 22.0, C_RED3
    RECTP  42.0, -56.0, 22.0, 5.0, C_RED3
    RECTP  59.0, -56.0, 5.0, 22.0, C_RED3
    RECTP -64.0, 51.0, 22.0, 5.0, C_RED3
    RECTP -64.0, 34.0, 5.0, 22.0, C_RED3
    RECTP  42.0, 51.0, 22.0, 5.0, C_RED3
    RECTP  59.0, 34.0, 5.0, 22.0, C_RED3
.bar:
    ; name + HP bar floating above the hull
    lea rcx, [s_you]
    test r12d, r12d
    jz .name
    lea rcx, [s_razor]
.name:
    movss xmm0, [px]
    LDF xmm4, -60.0
    addss xmm0, xmm4
    movss xmm1, [py]
    LDF xmm4, -104.0
    addss xmm1, xmm4
    LDF xmm2, 22.0
    mov r8d, C_WHITE
    xor edx, edx
    call ui_text
    movss xmm0, [px]
    LDF xmm4, -60.0
    addss xmm0, xmm4
    movss [px], xmm0
    movss xmm0, [py]
    LDF xmm4, -80.0
    addss xmm0, xmm4
    movss [py], xmm0
    LDF xmm0, 120.0
    movss [bw], xmm0
    call hp_bar
    ; status tags under the bar
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_SLOW]
    jae .no_slow
    TEXTP 0.0, 18.0, 18.0, s_slowed, C_AMBER, 0
.no_slow:
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_OVER]
    jae .out
    TEXTP 0.0, 18.0, 18.0, s_over, C_BLUEL, 0
.out:
    EPILOGUE

floating_texts:
    PROLOGUE
    lea rbx, [g_ftexts]
    mov esi, MAX_FT
.loop:
    movss xmm0, [rbx+FT_T]
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    jbe .next
    ; alpha steps 100 / 50 / 25 % as it ages
    divss xmm0, [f_ft_time]
    mov r12d, [rbx+FT_COL]
    and r12d, 0x00FFFFFF
    LDF xmm1, 0.5
    comiss xmm0, xmm1
    jb .a50
    or r12d, 0xFF000000
    jmp .draw
.a50:
    LDF xmm1, 0.25
    comiss xmm0, xmm1
    jb .a25
    or r12d, 0x80000000
    jmp .draw
.a25:
    or r12d, 0x40000000
.draw:
    movss xmm0, [rbx+FT_X]
    movss xmm1, [rbx+FT_Y]
    movss xmm2, [rbx+FT_Z]
    call project
    mov ecx, [rbx+FT_VAL]
    lea rdx, [numbuf]
    call fmt_int
    ; ink drop shadow, then the number
    movss xmm0, [px]
    LDF xmm4, 3.0
    addss xmm0, xmm4
    movss xmm1, [py]
    addss xmm1, xmm4
    LDF xmm2, 40.0
    lea rcx, [numbuf]
    mov r8d, r12d
    and r8d, 0xFF000000
    or r8d, 0x000F0806
    mov edx, 1
    call ui_text
    movss xmm0, [px]
    movss xmm1, [py]
    LDF xmm2, 40.0
    lea rcx, [numbuf]
    mov r8d, r12d
    mov edx, 1
    call ui_text
.next:
    add rbx, FT_SIZE
    dec esi
    jnz .loop
    EPILOGUE

; ---------------------------------------------------------------- screen-space panels
ability_panel:
    PROLOGUE
    lea rbx, [g_ships]
    ; panel: x = W/2 - 280 .. +280, y = H - 196 .. H - 16
    movss xmm0, [W_f]
    mulss xmm0, [f_half]
    LDF xmm4, -280.0
    addss xmm0, xmm4
    movss [loc], xmm0                   ; panel left
    movss xmm1, [H_f]
    LDF xmm4, -196.0
    addss xmm1, xmm4
    movss [loc+4], xmm1                 ; panel top
    ; drop shadow, border, body
    movss xmm0, [loc]
    LDF xmm4, 4.0
    addss xmm0, xmm4
    movss xmm1, [loc+4]
    addss xmm1, xmm4
    LDF xmm2, 560.0
    LDF xmm3, 180.0
    mov r8d, C_INK
    call ui_rect
    movss xmm0, [loc]
    movss xmm1, [loc+4]
    LDF xmm2, 560.0
    LDF xmm3, 180.0
    mov r8d, C_BLUE1
    call ui_rect
    movss xmm0, [loc]
    LDF xmm4, 2.0
    addss xmm0, xmm4
    movss xmm1, [loc+4]
    addss xmm1, xmm4
    LDF xmm2, 556.0
    LDF xmm3, 176.0
    mov r8d, C_PANEL
    call ui_rect
    ; ship name
    movss xmm0, [loc]
    LDF xmm4, 20.0
    addss xmm0, xmm4
    movss xmm1, [loc+4]
    LDF xmm4, 10.0
    addss xmm1, xmm4
    LDF xmm2, 20.0
    lea rcx, [s_lancer]
    mov r8d, C_HULLL
    xor edx, edx
    call ui_text

    ; four ability slots
    xor esi, esi
.slot:
    cvtsi2ss xmm0, esi
    LDF xmm4, 132.0
    mulss xmm0, xmm4
    addss xmm0, [loc]
    LDF xmm4, 24.0
    addss xmm0, xmm4
    movss [px], xmm0
    movss xmm1, [loc+4]
    LDF xmm4, 40.0
    addss xmm1, xmm4
    movss [py], xmm1
    ; frame: bright when R is active, blue otherwise
    mov r8d, C_BLUE2
    cmp esi, 3
    jne .frame
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_OVER]
    jae .frame
    mov r8d, C_BLUEL
.frame:
    RECTP 0.0, 0.0, 116.0, 84.0, r8d
    RECTP 3.0, 3.0, 110.0, 78.0, C_BLUE0
    ; key letter, big and centred
    lea rcx, [s_keys]
    lea rcx, [rcx+rsi*2]
    movss xmm0, [px]
    LDF xmm4, 58.0
    addss xmm0, xmm4
    movss xmm1, [py]
    LDF xmm4, 14.0
    addss xmm1, xmm4
    LDF xmm2, 58.0
    mov r8d, C_WHITE
    mov edx, 1
    call ui_text
    ; cooldown shade (50% ink, shrinks as it recovers) + seconds left
    movss xmm0, [rbx+SH_CDQ+rsi*4]
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    jbe .name
    lea rax, [ab_cds]
    divss xmm0, [rax+rsi*4]
    LDF xmm3, 78.0
    mulss xmm3, xmm0
    movss xmm0, [px]
    LDF xmm4, 3.0
    addss xmm0, xmm4
    movss xmm1, [py]
    addss xmm1, xmm4
    LDF xmm2, 110.0
    mov r8d, C_INK50
    call ui_rect
    RECTP 3.0, 3.0, 110.0, 78.0, C_INK25
    movss xmm0, [rbx+SH_CDQ+rsi*4]
    LDF xmm4, 0.999
    addss xmm0, xmm4
    cvttss2si ecx, xmm0
    lea rdx, [numbuf]
    call fmt_int
    TEXTP 106.0, 46.0, 30.0, numbuf, C_WHITE, 2
.name:
    lea rax, [ab_names]
    mov rcx, [rax+rsi*8]
    movss xmm0, [px]
    LDF xmm4, 58.0
    addss xmm0, xmm4
    movss xmm1, [py]
    LDF xmm4, 90.0
    addss xmm1, xmm4
    LDF xmm2, 17.0
    mov r8d, C_HULLL
    mov edx, 1
    call ui_text
    inc esi
    cmp esi, 4
    jb .slot

    ; big HP bar with numbers
    movss xmm0, [loc]
    LDF xmm4, 24.0
    addss xmm0, xmm4
    movss [px], xmm0
    movss xmm1, [loc+4]
    LDF xmm4, 152.0
    addss xmm1, xmm4
    movss [py], xmm1
    LDF xmm0, 512.0
    movss [bw], xmm0
    call hp_bar
    movss xmm0, [rbx+SH_HP]
    xorps xmm1, xmm1
    maxss xmm0, xmm1
    cvttss2si ecx, xmm0
    lea rdx, [strbuf]
    call fmt_int
    lea rdi, [strbuf]
.end1:
    cmp byte [rdi], 0
    je .cat
    inc rdi
    jmp .end1
.cat:
    mov dword [rdi], ' / '
    add rdi, 3
    cvttss2si ecx, [rbx+SH_MAXHP]
    mov rdx, rdi
    call fmt_int
    movss xmm0, [loc]
    LDF xmm4, 280.0
    addss xmm0, xmm4
    movss xmm1, [loc+4]
    LDF xmm4, 148.0
    addss xmm1, xmm4
    LDF xmm2, 20.0
    lea rcx, [strbuf]
    mov r8d, C_WHITE
    mov edx, 1
    call ui_text
    EPILOGUE

score_panel:
    PROLOGUE
    movss xmm0, [W_f]
    mulss xmm0, [f_half]
    movss [loc], xmm0                   ; centre x
    ; shadow + blue / timer / red blocks
    movss xmm0, [loc]
    LDF xmm4, -196.0
    addss xmm0, xmm4
    LDF xmm1, 20.0
    LDF xmm2, 400.0
    LDF xmm3, 56.0
    mov r8d, C_INK
    call ui_rect
    movss xmm0, [loc]
    LDF xmm4, -200.0
    addss xmm0, xmm4
    LDF xmm1, 16.0
    LDF xmm2, 140.0
    LDF xmm3, 56.0
    mov r8d, C_BLUE2
    call ui_rect
    movss xmm0, [loc]
    LDF xmm4, -60.0
    addss xmm0, xmm4
    LDF xmm1, 16.0
    LDF xmm2, 120.0
    LDF xmm3, 56.0
    mov r8d, C_PANEL
    call ui_rect
    movss xmm0, [loc]
    LDF xmm4, 60.0
    addss xmm0, xmm4
    LDF xmm1, 16.0
    LDF xmm2, 140.0
    LDF xmm3, 56.0
    mov r8d, C_RED2
    call ui_rect
    ; scores
    mov ecx, [g_ships+SH_SCORE]
    lea rdx, [numbuf]
    call fmt_int
    movss xmm0, [loc]
    LDF xmm4, -130.0
    addss xmm0, xmm4
    LDF xmm1, 14.0
    LDF xmm2, 54.0
    lea rcx, [numbuf]
    mov r8d, C_WHITE
    mov edx, 1
    call ui_text
    mov ecx, [g_ships+SH_SIZE+SH_SCORE]
    lea rdx, [numbuf]
    call fmt_int
    movss xmm0, [loc]
    LDF xmm4, 130.0
    addss xmm0, xmm4
    LDF xmm1, 14.0
    LDF xmm2, 54.0
    lea rcx, [numbuf]
    mov r8d, C_WHITE
    mov edx, 1
    call ui_text
    ; match clock mm:ss
    cvttss2si eax, [g_time]
    xor edx, edx
    mov ecx, 60
    div ecx
    mov esi, edx                        ; seconds
    lea rdi, [strbuf]
    mov ecx, eax
    mov rdx, rdi
    call fmt_int
.e:
    cmp byte [rdi], 0
    je .colon
    inc rdi
    jmp .e
.colon:
    mov byte [rdi], ':'
    mov eax, esi
    xor edx, edx
    mov ecx, 10
    div ecx
    add al, '0'
    add dl, '0'
    mov [rdi+1], al
    mov [rdi+2], dl
    mov byte [rdi+3], 0
    movss xmm0, [loc]
    LDF xmm1, 22.0
    LDF xmm2, 40.0
    lea rcx, [strbuf]
    mov r8d, C_WHITE
    mov edx, 1
    call ui_text
    EPILOGUE

banners:
    PROLOGUE
    movss xmm0, [W_f]
    mulss xmm0, [f_half]
    movss [loc], xmm0
    ; kill banner
    xorps xmm0, xmm0
    comiss xmm0, [g_kill_t]
    jae .rebuild
    lea rcx, [s_rdest]
    mov r8d, C_RED3
    cmp dword [g_kill_team], 2
    je .kb
    lea rcx, [s_ldest]
    mov r8d, C_BLUE3
.kb:
    movss xmm0, [loc]
    LDF xmm1, 92.0
    LDF xmm2, 34.0
    mov edx, 1
    call ui_text
.rebuild:
    cmp dword [g_ships+SH_ALIVE], 0
    jne .out
    movss xmm0, [loc]
    LDF xmm4, -180.0
    addss xmm0, xmm4
    movss xmm1, [H_f]
    mulss xmm1, [f_half]
    LDF xmm4, -150.0
    addss xmm1, xmm4
    movss [loc+4], xmm1
    LDF xmm2, 360.0
    LDF xmm3, 70.0
    mov r8d, C_PANEL
    call ui_rect
    movss xmm0, [g_ships+SH_RESP]
    LDF xmm4, 0.999
    addss xmm0, xmm4
    cvttss2si ecx, xmm0
    lea rdx, [numbuf]
    call fmt_int
    movss xmm0, [loc]
    LDF xmm4, -160.0
    addss xmm0, xmm4
    movss xmm1, [loc+4]
    LDF xmm4, 12.0
    addss xmm1, xmm4
    LDF xmm2, 44.0
    lea rcx, [s_rebuild]
    mov r8d, C_WHITE
    xor edx, edx
    call ui_text
    movss xmm0, [loc]
    LDF xmm4, 160.0
    addss xmm0, xmm4
    movss xmm1, [loc+4]
    LDF xmm4, 12.0
    addss xmm1, xmm4
    LDF xmm2, 44.0
    lea rcx, [numbuf]
    mov r8d, C_AMBER
    mov edx, 2
    call ui_text
.out:
    EPILOGUE

; ---------------------------------------------------------------- entry
hud_build:
    PROLOGUE
    call ui_begin
    cvtsi2ss xmm0, dword [g_width]
    movss [W_f], xmm0
    cvtsi2ss xmm0, dword [g_height]
    movss [H_f], xmm0

    lea rbx, [g_ships]
    xor r12d, r12d
    call ship_overlay
    lea rbx, [g_ships+SH_SIZE]
    mov r12d, 1
    call ship_overlay
    call floating_texts
    call ability_panel
    call score_panel
    call banners

    ; fps, top right
    cmp dword [g_show_fps], 0
    je .no_fps
    mov ecx, [g_fps]
    lea rdx, [strbuf]
    call fmt_int
    lea rdi, [strbuf]
.e:
    cmp byte [rdi], 0
    je .cat
    inc rdi
    jmp .e
.cat:
    mov dword [rdi], ' FPS'
    mov byte [rdi+4], 0
    movss xmm0, [W_f]
    LDF xmm4, -20.0
    addss xmm0, xmm4
    LDF xmm1, 16.0
    LDF xmm2, 18.0
    lea rcx, [strbuf]
    mov r8d, C_HULL2
    mov edx, 2
    call ui_text
.no_fps:
    ; controls hint, bottom left, three rows
    lea rsi, [hint_rows]
    LDF xmm0, -88.0
    movss [px], xmm0
.hint:
    mov rcx, [rsi]
    test rcx, rcx
    jz .hint_done
    LDF xmm0, 20.0
    movss xmm1, [H_f]
    addss xmm1, [px]
    LDF xmm2, 16.0
    mov r8d, C_HULL2
    xor edx, edx
    call ui_text
    movss xmm0, [px]
    LDF xmm4, 24.0
    addss xmm0, xmm4
    movss [px], xmm0
    add rsi, 8
    jmp .hint
.hint_done:
    call perf_overlay
    call menu_draw
    call con_draw
    EPILOGUE
