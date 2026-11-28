; KINCORE developer tools: the performance overlay ('.') and the console (` or F1).
;
; Console flow: wndproc feeds typed characters to con_char (no Win32 calls
; there); Enter only queues the line, and con_update runs it from the main
; loop, so commands may call into the game or Win32 with a normal stack.
%include "macros.inc"

extern ui_rect, ui_text, ui_textw
extern sb_buf, sb_reset, sb_str, sb_int, sb_fix2, sb_chr
extern g_perf, g_perf_on, g_fps, g_ss, g_adapter, g_width, g_height, g_time
extern g_ships, g_hwnd, game_debug_kill, menu_toggle
extern DestroyWindow, CreateFileA, ReadFile, CloseHandle, CreateDirectoryA, GetLocalTime
extern g_rclick, g_click_x, g_click_y, g_mouse_x, g_mouse_y, g_keys, g_frame

global perf_overlay, con_draw, con_toggle, con_char, con_update, con_print
global con_run, script_load, shot_request, g_shot_req, g_shot_path
global g_con_open, g_god, g_nocd, g_timescale, g_ss_lock

SH_ALIVE  equ 20
SH_HP     equ 24
SH_MAXHP  equ 28

C_INK     equ 0xFF0F0806
C_PANEL   equ 0xFF261A15
C_PANEL2  equ 0xFF2F211B
C_AMBER   equ 0xFF3DBEFF
C_WHITE   equ 0xFFFAF5F2
C_HULLL   equ 0xFFEADCD5
C_HULL2   equ 0xFF927A6F
C_GOOD    equ 0xFF7AD66A
C_WARN    equ 0xFF3DBEFF
C_BAD     equ 0xFF455AFF

CON_LINES equ 14
CON_COLS  equ 96
CON_INPUT equ 72

section .data
align 16
g_timescale dd 1.0
f_three   dd 3.0
f_graphh  dd 120.0
f_warn_ms dd 17.5
f_bad_ms  dd 34.0
f_128     dd 128.0
s_perf    db "PERFORMANCE", 0
s_hide    db "PRESS . TO HIDE", 0
s_gpu     db "GPU  ", 0
s_render  db "RENDER ", 0
s_x       db " X ", 0
s_ssx     db "   SUPERSAMPLE ", 0
s_ssx2    db "X", 0
s_fps     db "   FPS ", 0
s_frame   db "FRAME  AVG ", 0
s_max     db " MS   WORST ", 0
s_ms      db " MS", 0
s_target  db "   (60 FPS NEEDS 16.67)", 0
s_cpu     db "CPU   UPDATE ", 0
s_hud     db "  HUD ", 0
s_submit  db "  SUBMIT ", 0
s_present db "  PRESENT ", 0
s_idle    db "  IDLE ", 0
s_gpu2    db "GPU   SHADOW ", 0
s_scene   db "  SCENE ", 0
s_outl    db "  OUTLINE ", 0
s_down    db "  DOWN ", 0
s_total   db "  TOTAL ", 0
s_gpuna   db "GPU   TIMERS NOT AVAILABLE ON THIS DRIVER", 0
s_draws   db "DRAWS ", 0
s_tris    db "   TRIANGLES ", 0
s_verts   db "   HUD VERTICES ", 0
s_l16     db "16.7", 0
s_l33     db "33.3", 0
s_prompt  db "> ", 0
s_cursor  db "_", 0
s_contitle db "CONSOLE   (` OR F1 TO CLOSE, TYPE HELP)", 0

; commands
c_help    db "help", 0
c_clear   db "clear", 0
c_fps     db "fps", 0
c_perf    db "perf", 0
c_ss      db "ss", 0
c_god     db "god", 0
c_nocd    db "nocd", 0
c_heal    db "heal", 0
c_kill    db "kill", 0
c_speed   db "speed", 0
c_quit    db "quit", 0
c_shot    db "screenshot", 0
c_rclick  db "rclick", 0
c_mouse   db "mouse", 0
c_key     db "key", 0
c_menu    db "menu", 0
r_xy_bad  db "usage: rclick 960 540   (screen pixels at 1920x1080)", 0
r_key_bad db "usage: key q   (q, w, e or r)", 0
r_noscript db "could not open script: ", 0
r_script  db "running script: ", 0
s_shotdir db "screenshots", 0
s_shotpre db "screenshots\kincore_", 0
a_auto    db "auto", 0

h0 db "commands:", 0
h1 db "fps - toggle the performance overlay (same as .)", 0
h2 db "ss 1 / ss 2 / ss auto - supersampling: 1 = fast, 2 = sharp, auto = drop when slow", 0
h3 db "speed 0.5 - game speed, 0.1 to 5 (1 is normal)", 0
h4 db "god - your ship takes no damage", 0
h5 db "nocd - abilities have no cooldown", 0
h6 db "heal - refill your hp", 0
h7 db "kill - destroy the enemy ship", 0
h8a db "screenshot [file.png] - save a PNG (also F12)", 0
h8b db "rclick x y / mouse x y / key q / menu - fake input (for scripts)", 0
h8 db "clear - empty this log      quit - close the game", 0
help_lines dq h0, h1, h2, h3, h4, h5, h6, h7, h8a, h8b, h8, 0

r_perf_on  db "performance overlay on", 0
r_perf_off db "performance overlay off", 0
r_ss       db "supersampling ", 0
r_ss_auto  db "supersampling auto", 0
r_ss_bad   db "usage: ss 1 | ss 2 | ss auto", 0
r_god_on   db "god mode on", 0
r_god_off  db "god mode off", 0
r_cd_on    db "cooldowns off", 0
r_cd_off   db "cooldowns on", 0
r_heal     db "hp refilled", 0
r_kill     db "enemy destroyed", 0
r_dead     db "nothing to do: ship is not alive", 0
r_speed    db "game speed ", 0
r_spd_bad  db "usage: speed 0.5   (0.1 to 5)", 0
r_unknown  db "unknown command: ", 0
r_typehelp db "   (type help)", 0
r_hello    db "kincore console. type help for commands.", 0

section .bss
alignb 16
px0       resd 1
py0       resd 1
lny       resd 1
avg_ms    resd 1
max_ms    resd 1
g_con_open resd 1
g_god     resd 1
g_nocd    resd 1
g_ss_lock resd 1
con_skip  resd 1                    ; swallow the WM_CHAR of the toggle key
con_head  resd 1                    ; next line slot
con_count resd 1
con_ilen  resd 1
con_req   resd 1                    ; a line is waiting to run
con_said  resd 1
con_input resb CON_INPUT+8
con_cmd   resb CON_INPUT+8
con_text  resb CON_LINES*CON_COLS
g_shot_req  resd 1
shot_seq    resd 1
g_shot_path resb 272
systime     resw 8
script_buf  resb 65536
script_pos  resq 1
script_end  resq 1
script_tmp  resq 1

section .text

; ================================================================ perf overlay
; draw sb_buf at (px0+20, lny) in colour r8d, then move down a line
perf_line:
    sub rsp, 40
    movss xmm0, [px0]
    LDF xmm4, 20.0
    addss xmm0, xmm4
    movss xmm1, [lny]
    LDF xmm2, 18.0
    lea rcx, [sb_buf]
    xor edx, edx
    call ui_text
    movss xmm1, [lny]
    LDF xmm4, 26.0
    addss xmm1, xmm4
    movss [lny], xmm1
    add rsp, 40
    ret

; append "label value" with value = float at g_perf+offset
%macro PMS 2
    lea rcx, [%1]
    call sb_str
    movss xmm0, [g_perf+%2]
    call sb_fix2
%endmacro

perf_overlay:
    PROLOGUE
    cmp dword [g_perf_on], 0
    je .out
    LDF xmm0, 20.0
    movss [px0], xmm0
    LDF xmm0, 60.0
    movss [py0], xmm0

    ; average and worst frame over the 128-frame history
    xorps xmm0, xmm0
    xorps xmm1, xmm1
    lea rax, [g_perf+64]
    xor ecx, ecx
.hist:
    movss xmm2, [rax+rcx*4]
    addss xmm0, xmm2
    maxss xmm1, xmm2
    inc ecx
    cmp ecx, 128
    jb .hist
    divss xmm0, [f_128]
    movss [avg_ms], xmm0
    movss [max_ms], xmm1

    ; panel: drop shadow, ink border, fill
    movss xmm0, [px0]
    LDF xmm4, 4.0
    addss xmm0, xmm4
    movss xmm1, [py0]
    addss xmm1, xmm4
    LDF xmm2, 640.0
    LDF xmm3, 380.0
    mov r8d, 0x800F0806
    call ui_rect
    movss xmm0, [px0]
    movss xmm1, [py0]
    LDF xmm2, 640.0
    LDF xmm3, 380.0
    mov r8d, C_INK
    call ui_rect
    movss xmm0, [px0]
    LDF xmm4, 2.0
    addss xmm0, xmm4
    movss xmm1, [py0]
    addss xmm1, xmm4
    LDF xmm2, 636.0
    LDF xmm3, 376.0
    mov r8d, C_PANEL
    call ui_rect

    ; title row
    movss xmm0, [px0]
    LDF xmm4, 20.0
    addss xmm0, xmm4
    movss xmm1, [py0]
    LDF xmm4, 14.0
    addss xmm1, xmm4
    LDF xmm2, 20.0
    lea rcx, [s_perf]
    mov r8d, C_AMBER
    xor edx, edx
    call ui_text
    movss xmm0, [px0]
    LDF xmm4, 620.0
    addss xmm0, xmm4
    movss xmm1, [py0]
    LDF xmm4, 16.0
    addss xmm1, xmm4
    LDF xmm2, 16.0
    lea rcx, [s_hide]
    mov r8d, C_HULL2
    mov edx, 2
    call ui_text
    movss xmm1, [py0]
    LDF xmm4, 48.0
    addss xmm1, xmm4
    movss [lny], xmm1

    ; GPU name
    call sb_reset
    lea rcx, [s_gpu]
    call sb_str
    lea rcx, [g_adapter]
    call sb_str
    mov r8d, C_HULLL
    call perf_line

    ; resolution, supersampling, fps
    call sb_reset
    lea rcx, [s_render]
    call sb_str
    mov ecx, [g_width]
    call sb_int
    lea rcx, [s_x]
    call sb_str
    mov ecx, [g_height]
    call sb_int
    lea rcx, [s_ssx]
    call sb_str
    mov ecx, [g_ss]
    call sb_int
    lea rcx, [s_ssx2]
    call sb_str
    lea rcx, [s_fps]
    call sb_str
    mov ecx, [g_fps]
    call sb_int
    mov r8d, C_HULLL
    call perf_line

    ; frame time
    call sb_reset
    lea rcx, [s_frame]
    call sb_str
    movss xmm0, [avg_ms]
    call sb_fix2
    lea rcx, [s_max]
    call sb_str
    movss xmm0, [max_ms]
    call sb_fix2
    lea rcx, [s_ms]
    call sb_str
    lea rcx, [s_target]
    call sb_str
    mov r8d, C_GOOD
    movss xmm0, [avg_ms]
    comiss xmm0, [f_warn_ms]
    jb .fcol
    mov r8d, C_WARN
    comiss xmm0, [f_bad_ms]
    jb .fcol
    mov r8d, C_BAD
.fcol:
    call perf_line

    ; CPU breakdown
    call sb_reset
    PMS s_cpu, 8
    PMS s_hud, 12
    PMS s_submit, 16
    PMS s_present, 20
    PMS s_idle, 24
    mov r8d, C_HULLL
    call perf_line

    ; GPU breakdown (timestamps lag a few frames; zero until the driver answers)
    call sb_reset
    xorps xmm0, xmm0
    comiss xmm0, [g_perf+48]
    jb .gpu_ok
    lea rcx, [s_gpuna]
    call sb_str
    jmp .gpu_draw
.gpu_ok:
    PMS s_gpu2, 28
    PMS s_scene, 32
    PMS s_outl, 36
    PMS s_down, 40
    PMS s_hud, 44
    PMS s_total, 48
.gpu_draw:
    mov r8d, C_HULLL
    call perf_line

    ; counts
    call sb_reset
    lea rcx, [s_draws]
    call sb_str
    mov ecx, [g_perf+52]
    call sb_int
    lea rcx, [s_tris]
    call sb_str
    mov ecx, [g_perf+56]
    call sb_int
    lea rcx, [s_verts]
    call sb_str
    mov ecx, [g_perf+60]
    call sb_int
    mov r8d, C_HULL2
    call perf_line

    ; frame-time graph: 128 bars, 3 px per ms, oldest on the left
    ; baseline y = py0 + 360, x = px0 + 20, bar 4 px wide
    movss xmm0, [px0]
    LDF xmm4, 18.0
    addss xmm0, xmm4
    movss xmm1, [py0]
    LDF xmm4, 238.0
    addss xmm1, xmm4
    LDF xmm2, 516.0
    LDF xmm3, 124.0
    mov r8d, C_INK
    call ui_rect
    ; reference lines at 16.7 and 33.3 ms
    xor esi, esi
.ref:
    movss xmm0, [px0]
    LDF xmm4, 20.0
    addss xmm0, xmm4
    movss xmm1, [py0]
    LDF xmm4, 310.0                     ; 360 - 50
    test esi, esi
    jz .ref_y
    LDF xmm4, 260.0                     ; 360 - 100
.ref_y:
    addss xmm1, xmm4
    LDF xmm2, 512.0
    LDF xmm3, 1.0
    mov r8d, C_HULL2
    call ui_rect
    movss xmm0, [px0]
    LDF xmm4, 544.0
    addss xmm0, xmm4
    movss xmm1, [py0]
    LDF xmm4, 302.0
    lea rcx, [s_l16]
    test esi, esi
    jz .lab_y
    LDF xmm4, 252.0
    lea rcx, [s_l33]
.lab_y:
    addss xmm1, xmm4
    LDF xmm2, 15.0
    mov r8d, C_HULL2
    xor edx, edx
    call ui_text
    inc esi
    cmp esi, 2
    jb .ref
    ; bars
    xor esi, esi
.bar:
    mov eax, [g_perf+576]
    add eax, esi
    and eax, 127
    lea rcx, [g_perf+64]
    movss xmm5, [rcx+rax*4]             ; ms
    mov r8d, C_GOOD
    comiss xmm5, [f_warn_ms]
    jb .bcol
    mov r8d, C_WARN
    comiss xmm5, [f_bad_ms]
    jb .bcol
    mov r8d, C_BAD
.bcol:
    movss xmm3, xmm5
    mulss xmm3, [f_three]
    minss xmm3, [f_graphh]
    LDF xmm4, 1.0
    maxss xmm3, xmm4                    ; height
    movss xmm1, [py0]
    LDF xmm4, 360.0
    addss xmm1, xmm4
    subss xmm1, xmm3                    ; top
    cvtsi2ss xmm0, esi
    LDF xmm4, 4.0
    mulss xmm0, xmm4
    addss xmm0, [px0]
    LDF xmm4, 20.0
    addss xmm0, xmm4
    LDF xmm2, 3.0
    call ui_rect
    inc esi
    cmp esi, 128
    jb .bar
.out:
    EPILOGUE

; ================================================================ console
con_toggle:
    xor dword [g_con_open], 1
    mov dword [con_skip], 1
    ret

; con_char(ecx = character from WM_CHAR). Leaf: no Win32 calls.
con_char:
    cmp dword [g_con_open], 0
    je .out
    cmp dword [con_skip], 0
    je .take
    mov dword [con_skip], 0
    cmp ecx, '`'                        ; the toggle key's own character
    je .out
.take:
    cmp ecx, 8                          ; backspace
    jne .not_bs
    cmp dword [con_ilen], 0
    je .out
    dec dword [con_ilen]
    jmp .term
.not_bs:
    cmp ecx, 13                         ; enter: queue the line for con_update
    jne .not_cr
    cmp dword [con_req], 0
    jne .out
    push rsi                            ; callee-saved: we run inside wndproc
    push rdi
    lea rsi, [con_input]
    lea rdi, [con_cmd]
    mov ecx, CON_INPUT+1
    rep movsb
    pop rdi
    pop rsi
    mov dword [con_ilen], 0
    mov byte [con_input], 0
    mov dword [con_req], 1
    ret
.not_cr:
    cmp ecx, '`'
    je .out
    cmp ecx, 32
    jb .out
    cmp ecx, 126
    ja .out
    mov eax, [con_ilen]
    cmp eax, CON_INPUT
    jae .out
    lea rdx, [con_input]
    mov [rdx+rax], cl
    inc dword [con_ilen]
.term:
    mov eax, [con_ilen]
    lea rdx, [con_input]
    mov byte [rdx+rax], 0
.out:
    ret

; con_print(rcx = string): add a line to the scrollback (also used by log_line)
con_print:
    push rsi
    push rdi
    mov rsi, rcx
    mov eax, [con_head]
    imul eax, eax, CON_COLS
    lea rdi, [con_text]
    add rdi, rax
    mov ecx, CON_COLS-1
.c:
    mov al, [rsi]
    test al, al
    jz .z
    mov [rdi], al
    inc rsi
    inc rdi
    dec ecx
    jnz .c
.z:
    mov byte [rdi], 0
    mov eax, [con_head]
    inc eax
    cmp eax, CON_LINES
    jb .h
    xor eax, eax
.h:
    mov [con_head], eax
    mov eax, [con_count]
    cmp eax, CON_LINES
    jae .done
    inc dword [con_count]
.done:
    pop rdi
    pop rsi
    ret

; is the first word at rsi equal to the command rdi? -> eax 1/0, rsi past the word
word_is:
    mov r8, rsi
.l:
    mov al, [rdi]
    mov dl, [r8]
    test al, al
    jz .end
    cmp dl, 'A'
    jb .cmp
    cmp dl, 'Z'
    ja .cmp
    add dl, 32                          ; case-insensitive
.cmp:
    cmp al, dl
    jne .no
    inc rdi
    inc r8
    jmp .l
.end:
    cmp dl, 0
    je .yes
    cmp dl, ' '
    jne .no
.yes:
    mov rsi, r8
.sp:
    cmp byte [rsi], ' '
    jne .ret1
    inc rsi
    jmp .sp
.ret1:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

; parse a non-negative decimal like 0.25 at rsi -> xmm0, eax 1 if any digit
parse_num:
    xorps xmm0, xmm0
    xor edx, edx                        ; digits seen
    LDF xmm2, 10.0
.int:
    movzx ecx, byte [rsi]
    sub ecx, '0'
    cmp ecx, 9
    ja .dot
    mulss xmm0, xmm2
    cvtsi2ss xmm1, ecx
    addss xmm0, xmm1
    inc edx
    inc rsi
    jmp .int
.dot:
    cmp byte [rsi], '.'
    jne .done
    inc rsi
    LDF xmm3, 0.1
.frac:
    movzx ecx, byte [rsi]
    sub ecx, '0'
    cmp ecx, 9
    ja .done
    cvtsi2ss xmm1, ecx
    mulss xmm1, xmm3
    addss xmm0, xmm1
    LDF xmm1, 0.1
    mulss xmm3, xmm1
    inc edx
    inc rsi
    jmp .frac
.done:
    xor eax, eax
    test edx, edx
    setnz al
    ret

%macro CMD 2                            ; if the word is %1, jump to %2
    lea rsi, [con_cmd]
    lea rdi, [%1]
    call word_is
    test eax, eax
    jnz %2
%endmacro

%macro SAY 1
    lea rcx, [%1]
    call con_print
%endmacro

; run a queued console line (called once per frame from the main loop)
con_update:
    PROLOGUE
    cmp dword [con_said], 0
    jne .greeted
    mov dword [con_said], 1
    SAY r_hello
.greeted:
    cmp dword [con_req], 0
    je .script
    mov dword [con_req], 0
    call con_exec
.script:
    call script_tick
    EPILOGUE

; run the line in con_cmd
con_exec:
    PROLOGUE
    lea rsi, [con_cmd]
.skip:
    cmp byte [rsi], ' '
    jne .trimmed
    inc rsi
    jmp .skip
.trimmed:
    cmp byte [rsi], 0
    je .out
    ; echo
    call sb_reset
    lea rcx, [s_prompt]
    call sb_str
    lea rcx, [con_cmd]
    call sb_str
    SAY sb_buf
    ; strip leading spaces in place so word_is starts at the command
    lea rdi, [con_cmd]
.mv:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    test al, al
    jnz .mv

    CMD c_help, .help
    CMD c_clear, .clear
    CMD c_fps, .fps
    CMD c_perf, .fps
    CMD c_ss, .ss
    CMD c_god, .god
    CMD c_nocd, .nocd
    CMD c_heal, .heal
    CMD c_kill, .kill
    CMD c_speed, .speed
    CMD c_quit, .quit
    CMD c_shot, .shot
    CMD c_menu, .menu
    CMD c_rclick, .rclick
    CMD c_mouse, .mouse
    CMD c_key, .key
    call sb_reset
    lea rcx, [r_unknown]
    call sb_str
    lea rcx, [con_cmd]
    call sb_str
    lea rcx, [r_typehelp]
    call sb_str
    SAY sb_buf
    jmp .out

.help:
    lea rbx, [help_lines]
.hl:
    mov rcx, [rbx]
    test rcx, rcx
    jz .out
    call con_print
    add rbx, 8
    jmp .hl
.clear:
    mov dword [con_count], 0
    jmp .out
.fps:
    xor dword [g_perf_on], 1
    lea rcx, [r_perf_on]
    cmp dword [g_perf_on], 0
    jne .say
    lea rcx, [r_perf_off]
    jmp .say
.ss:
    mov r12, rsi                        ; argument
    mov rsi, r12
    lea rdi, [a_auto]
    call word_is
    test eax, eax
    jz .ss_num
    mov dword [g_ss_lock], 0
    lea rcx, [r_ss_auto]
    jmp .say
.ss_num:
    movzx eax, byte [r12]
    cmp eax, '1'
    je .ss_set
    cmp eax, '2'
    je .ss_set
    lea rcx, [r_ss_bad]
    jmp .say
.ss_set:
    sub eax, '0'
    mov [g_ss], eax
    mov dword [g_ss_lock], 1
    call sb_reset
    lea rcx, [r_ss]
    call sb_str
    mov ecx, [g_ss]
    call sb_int
    mov cl, 'x'
    call sb_chr
    lea rcx, [sb_buf]
    jmp .say
.god:
    xor dword [g_god], 1
    lea rcx, [r_god_on]
    cmp dword [g_god], 0
    jne .say
    lea rcx, [r_god_off]
    jmp .say
.nocd:
    xor dword [g_nocd], 1
    lea rcx, [r_cd_on]
    cmp dword [g_nocd], 0
    jne .say
    lea rcx, [r_cd_off]
    jmp .say
.heal:
    lea rbx, [g_ships]
    lea rcx, [r_dead]
    cmp dword [rbx+SH_ALIVE], 0
    je .say
    mov eax, [rbx+SH_MAXHP]
    mov [rbx+SH_HP], eax
    lea rcx, [r_heal]
    jmp .say
.kill:
    lea rbx, [g_ships]
    lea rcx, [r_dead]
    cmp dword [rbx+SH_ALIVE+144], 0
    je .say
    call game_debug_kill
    lea rcx, [r_kill]
    jmp .say
.speed:
    call parse_num
    test eax, eax
    jz .spd_bad
    LDF xmm1, 0.1
    comiss xmm0, xmm1
    jb .spd_bad
    LDF xmm1, 5.0
    comiss xmm0, xmm1
    ja .spd_bad
    movss [g_timescale], xmm0
    call sb_reset
    lea rcx, [r_speed]
    call sb_str
    movss xmm0, [g_timescale]
    call sb_fix2
    lea rcx, [sb_buf]
    jmp .say
.spd_bad:
    lea rcx, [r_spd_bad]
    jmp .say
.menu:
    call menu_toggle
    jmp .out
.shot:
    mov rcx, rsi                        ; optional path
    call shot_request
    jmp .out
.rclick:
    call parse_xy
    test eax, eax
    jz .xy_bad
    mov [g_mouse_x], ecx
    mov [g_click_x], ecx
    mov [g_mouse_y], edx
    mov [g_click_y], edx
    mov dword [g_rclick], 1
    jmp .out
.mouse:
    call parse_xy
    test eax, eax
    jz .xy_bad
    mov [g_mouse_x], ecx
    mov [g_mouse_y], edx
    jmp .out
.xy_bad:
    lea rcx, [r_xy_bad]
    jmp .say
.key:
    movzx eax, byte [rsi]
    or eax, 32                          ; lower case
    mov ecx, 1
    cmp eax, 'q'
    je .key_set
    mov ecx, 2
    cmp eax, 'w'
    je .key_set
    mov ecx, 4
    cmp eax, 'e'
    je .key_set
    mov ecx, 8
    cmp eax, 'r'
    je .key_set
    lea rcx, [r_key_bad]
    jmp .say
.key_set:
    or [g_keys], ecx
    jmp .out
.quit:
    mov rcx, [g_hwnd]
    call DestroyWindow
    jmp .out
.say:
    call con_print
.out:
    EPILOGUE

; draw the console across the top of the screen
con_draw:
    PROLOGUE
    cmp dword [g_con_open], 0
    je .out
    ; panel
    xorps xmm0, xmm0
    xorps xmm1, xmm1
    cvtsi2ss xmm2, dword [g_width]
    LDF xmm3, 420.0
    mov r8d, C_PANEL
    call ui_rect
    xorps xmm0, xmm0
    LDF xmm1, 420.0
    cvtsi2ss xmm2, dword [g_width]
    LDF xmm3, 3.0
    mov r8d, C_AMBER
    call ui_rect
    LDF xmm0, 20.0
    LDF xmm1, 12.0
    LDF xmm2, 16.0
    lea rcx, [s_contitle]
    mov r8d, C_HULL2
    xor edx, edx
    call ui_text
    ; scrollback, oldest first
    mov esi, [con_count]
    mov edi, [con_head]
    sub edi, esi
    jns .first_ok
    add edi, CON_LINES
.first_ok:
    xor ebx, ebx                        ; row
.row:
    cmp ebx, esi
    jae .input
    mov eax, edi
    add eax, ebx
    cmp eax, CON_LINES
    jb .slot
    sub eax, CON_LINES
.slot:
    imul eax, eax, CON_COLS
    lea rcx, [con_text]
    add rcx, rax
    mov r8d, C_HULLL
    cmp byte [rcx], '>'
    jne .col
    mov r8d, C_AMBER                    ; your own commands stand out
.col:
    LDF xmm0, 20.0
    cvtsi2ss xmm1, ebx
    LDF xmm4, 24.0
    mulss xmm1, xmm4
    LDF xmm4, 40.0
    addss xmm1, xmm4
    LDF xmm2, 18.0
    xor edx, edx
    call ui_text
    inc ebx
    jmp .row
.input:
    call sb_reset
    lea rcx, [s_prompt]
    call sb_str
    lea rcx, [con_input]
    call sb_str
    ; blinking cursor, 2 Hz
    movss xmm0, [g_time]
    LDF xmm4, 2.0
    mulss xmm0, xmm4
    cvttss2si eax, xmm0
    test eax, 1
    jnz .nocur
    lea rcx, [s_cursor]
    call sb_str
.nocur:
    LDF xmm0, 20.0
    LDF xmm1, 386.0
    LDF xmm2, 20.0
    lea rcx, [sb_buf]
    mov r8d, C_WHITE
    xor edx, edx
    call ui_text
.out:
    EPILOGUE

; parse "x y" at rsi -> ecx, edx, eax 1 if both present
parse_xy:
    call parse_num
    test eax, eax
    jz .no
    cvttss2si r10d, xmm0
.sp:
    cmp byte [rsi], ' '
    jne .y
    inc rsi
    jmp .sp
.y:
    call parse_num
    test eax, eax
    jz .no
    cvttss2si edx, xmm0
    mov ecx, r10d
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

; ================================================================ screenshots
; shot_request(rcx = path or empty/null): main.asm saves it after this frame renders
shot_request:
    PROLOGUE
    lea rdi, [g_shot_path]
    test rcx, rcx
    jz .auto
    cmp byte [rcx], 0
    je .auto
    mov rsi, rcx
    mov ecx, 260
.cp:
    mov al, [rsi]
    cmp al, 13
    je .cpd
    cmp al, 10
    je .cpd
    test al, al
    jz .cpd
    mov [rdi], al
    inc rsi
    inc rdi
    dec ecx
    jnz .cp
.cpd:
    mov byte [rdi], 0
    jmp .set
.auto:
    ; screenshots\kincore_YYYYMMDD_HHMMSS_N.png
    lea rcx, [s_shotdir]
    xor edx, edx
    call CreateDirectoryA
    lea rcx, [systime]
    call GetLocalTime
    call sb_reset
    lea rcx, [s_shotpre]
    call sb_str
    movzx ecx, word [systime]
    call sb_int
    movzx eax, word [systime+2]
    call .two
    movzx eax, word [systime+6]
    call .two
    mov cl, '_'
    call sb_chr
    movzx eax, word [systime+8]
    call .two
    movzx eax, word [systime+10]
    call .two
    movzx eax, word [systime+12]
    call .two
    mov cl, '_'
    call sb_chr
    inc dword [shot_seq]
    mov ecx, [shot_seq]
    call sb_int
    mov cl, '.'
    call sb_chr
    mov cl, 'p'
    call sb_chr
    mov cl, 'n'
    call sb_chr
    mov cl, 'g'
    call sb_chr
    lea rsi, [sb_buf]
    lea rdi, [g_shot_path]
    mov ecx, 256
    rep movsb
.set:
    mov dword [g_shot_req], 1
    EPILOGUE
.two:                                   ; append eax as two digits
    xor edx, edx
    mov ecx, 10
    div ecx
    push rdx
    lea ecx, [eax+'0']
    call sb_chr
    pop rcx
    add ecx, '0'
    jmp sb_chr

; ================================================================ scripts
; A script is a text file of "<frame> <console command>" lines, for example
;   30 rclick 1200 400
;   90 key q
;   120 screenshot out.png
;   121 quit
; Lines starting with # are comments. Frames count from 0 at startup.

; script_load(rcx = path) -> eax 1 ok
script_load:
    PROLOGUE
    mov r12, rcx
    mov edx, 0x80000000                 ; GENERIC_READ
    mov r8d, 1                          ; share read
    xor r9d, r9d
    mov qword [rsp+32], 3               ; OPEN_EXISTING
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call CreateFileA
    cmp rax, -1
    je .fail
    mov rbx, rax
    mov rcx, rax
    lea rdx, [script_buf]
    mov r8d, 65535
    lea r9, [script_tmp]
    mov qword [rsp+32], 0
    call ReadFile
    mov rcx, rbx
    call CloseHandle
    lea rax, [script_buf]
    mov [script_pos], rax
    mov ecx, [script_tmp]
    add rax, rcx
    mov byte [rax], 0
    mov [script_end], rax
    call sb_reset
    lea rcx, [r_script]
    call sb_str
    mov rcx, r12
    call sb_str
    lea rcx, [sb_buf]
    call con_print
    mov eax, 1
    jmp .out
.fail:
    call sb_reset
    lea rcx, [r_noscript]
    call sb_str
    mov rcx, r12
    call sb_str
    lea rcx, [sb_buf]
    call con_print
    xor eax, eax
.out:
    EPILOGUE

; run every script line whose frame has come
script_tick:
    PROLOGUE
.next:
    mov rsi, [script_pos]
    test rsi, rsi
    jz .out
    cmp rsi, [script_end]
    jae .done
    ; skip blank lines and leading spaces
    movzx eax, byte [rsi]
    cmp al, 10
    je .adv1
    cmp al, 13
    je .adv1
    cmp al, ' '
    je .adv1
    cmp al, 9
    je .adv1
    cmp al, '#'
    je .skipline
    call parse_num
    test eax, eax
    jz .skipline                        ; no frame number: ignore the line
    cvttss2si eax, xmm0
    cmp eax, [g_frame]
    jg .out                             ; not yet
    ; copy the rest of the line into con_cmd and run it
.sp:
    cmp byte [rsi], ' '
    jne .cp0
    inc rsi
    jmp .sp
.cp0:
    lea rdi, [con_cmd]
    mov ecx, CON_INPUT
.cp:
    mov al, [rsi]
    cmp al, 10
    je .cpd
    cmp al, 13
    je .cpd
    test al, al
    jz .cpd
    mov [rdi], al
    inc rsi
    inc rdi
    dec ecx
    jnz .cp
.cpd:
    mov byte [rdi], 0
    mov [script_pos], rsi
    call con_exec
    jmp .next
.adv1:
    inc rsi
    mov [script_pos], rsi
    jmp .next
.skipline:
    mov al, [rsi]
    test al, al
    jz .done
    cmp al, 10
    je .adv1
    inc rsi
    jmp .skipline
.done:
    mov qword [script_pos], 0
.out:
    EPILOGUE

; con_run(rcx = command line): run one console command now (used by main.asm)
con_run:
    PROLOGUE
    mov rsi, rcx
    lea rdi, [con_cmd]
    mov ecx, CON_INPUT
.c:
    mov al, [rsi]
    mov [rdi], al
    test al, al
    jz .go
    inc rsi
    inc rdi
    dec ecx
    jnz .c
    mov byte [rdi], 0
.go:
    call con_exec
    EPILOGUE
