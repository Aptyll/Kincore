; KINCORE entry point: window, input, main loop. No C runtime.
;
; Display baseline: the game renders at RENDER_W x RENDER_H (1080p) and is
; paced to TARGET_FPS (60). The window is borderless and covers the desktop;
; DXGI scales the 1080p back buffer to fit. Both numbers live here so higher
; resolutions / refresh rates can be unlocked later without touching the rest.
%include "macros.inc"

extern GetModuleHandleA, RegisterClassExA, CreateWindowExA, PeekMessageA
extern TranslateMessage, DispatchMessageA, DefWindowProcA, PostQuitMessage
extern ExitProcess, LoadCursorA, DestroyWindow, GetSystemMetrics, Sleep
extern QueryPerformanceCounter, QueryPerformanceFrequency, SetProcessDPIAware
extern timeBeginPeriod, EnumDisplayMonitors, SetWindowPos, CreateFileA, ReadFile, WriteFile, CloseHandle
extern GetCommandLineA
extern shot_save, shot_request, g_shot_req, g_shot_path, script_load, con_run, g_rng
extern con_update, con_toggle, con_char, g_con_open, g_timescale, g_ss_lock
extern gfx_init, gfx_render, gfx_present, game_init, game_update, log_line, hud_build, g_ss

global start, wndproc
global mon_count, mon_index, cycle_req, save_cfg
extern menu_toggle, menu_key, menu_click, menu_update, g_menu_open, apply_quality
extern g_vol_master, g_vol_music, g_vol_sfx, g_quality, g_show_fps
global g_hwnd, g_width, g_height
global g_mouse_x, g_mouse_y, g_rclick, g_click_x, g_click_y, g_camlock_toggle, g_keys, g_fps
global g_perf, g_perf_on, g_frame

RENDER_W   equ 1920
RENDER_H   equ 1080
TARGET_FPS equ 60
WSTYLE     equ 0x90000000          ; WS_POPUP | WS_VISIBLE (borderless)

section .data
g_width   dd RENDER_W               ; render resolution (what gfx/game see)
g_height  dd RENDER_H
win_w     dd RENDER_W               ; actual window size (for mouse scaling)
win_h     dd RENDER_H
cls_name  db "KincoreWnd", 0
title     db "KINCORE", 0
max_dt    dd 0.1
fixed_dt  dd 0.016666668
a_monitor db "--monitor", 0
a_windowed db "--windowed", 0
a_res     db "--res", 0
a_frames  db "--frames", 0
a_shot    db "--screenshot", 0
a_script  db "--script", 0
a_fixed   db "--fixed", 0
a_exec    db "--exec", 0
a_seed    db "--seed", 0
a_nolimit db "--nolimit", 0
bad_arg   db "unknown option: ", 0
f_ms      dd 1000.0
fps_text  db "fps ", 0
cfg_name  db "kincore.cfg", 0
low_text  db "low frame rate: supersampling off", 0

section .bss
g_hwnd     resq 1
g_hinst    resq 1
g_mouse_x  resd 1
g_mouse_y  resd 1
g_rclick   resd 1
g_click_x  resd 1
g_click_y  resd 1
g_camlock_toggle resd 1
qpf        resq 1
qpc_prev   resq 1
qpc_now    resq 1
frame_ticks resq 1
fps_t0     resq 1
fps_frames resq 1
msg        resb 48
wc         resb 80
numbuf     resb 32
g_keys     resd 1
g_fps      resd 1
fps_logs   resd 1
cycle_req  resd 1
low_secs   resd 1
mon_count  resd 1
mon_index  resd 1
mon_rects  resd 4*8
io_tmp     resq 2
cfg_buf    resb 16
g_frame    resd 1
quit_frame resd 1               ; --frames N: exit after frame N (0 = never)
opt_fixed  resd 1
opt_nolimit resd 1
opt_win    resd 1               ; window width (0 = cover the monitor)
opt_win_h  resd 1
opt_mon    resd 1
f12_req    resd 1
shot_exit  resb 272             ; --screenshot path, saved on the last frame
script_path resb 272
exec_n     resd 1
exec_cmds  resb 8*128
cmdp       resq 1
tok        resb 280
argmsg     resb 320
; performance stats (read by hud.asm). floats in ms unless noted:
;  0 frame  4 (unused)  8 update  12 hud  16 render submit  20 present  24 idle/wait
;  28..44 GPU shadow/scene/composite/downsample/hud  48 GPU total
;  52 draws (int)  56 triangles (int)  60 hud vertices (int)
;  64 frame-time history, 128 floats   576 history write position (int)
alignb 16
g_perf     resb 640
g_perf_on  resd 1
lap_prev   resq 1
lap_now    resq 1
lap_off    resd 1


section .text
start:
    PROLOGUE
    call SetProcessDPIAware
    mov ecx, 1
    call timeBeginPeriod                ; 1 ms Sleep granularity for the frame limiter
    xor ecx, ecx
    call GetModuleHandleA
    mov [g_hinst], rax

    lea rbx, [wc]
    mov dword [rbx], 80                 ; cbSize
    mov dword [rbx+4], 3                ; CS_HREDRAW | CS_VREDRAW
    lea rax, [wndproc]
    mov [rbx+8], rax
    mov rax, [g_hinst]
    mov [rbx+24], rax
    xor ecx, ecx
    mov edx, 32512                      ; IDC_ARROW
    call LoadCursorA
    mov [rbx+40], rax
    lea rax, [cls_name]
    mov [rbx+64], rax
    mov rcx, rbx
    call RegisterClassExA

    ; borderless window covering one monitor (F2 cycles, choice saved in kincore.cfg)
    xor ecx, ecx
    xor edx, edx
    lea r8, [enum_monitor]
    xor r9d, r9d
    call EnumDisplayMonitors
    call load_cfg
    call apply_quality
    call parse_args
    mov eax, [mon_index]
    cmp eax, [mon_count]
    jb .mon_ok
    mov dword [mon_index], 0
.mon_ok:
    cmp dword [mon_count], 0
    jne .have_mon
    ; fallback: primary screen size
    xor ecx, ecx                        ; SM_CXSCREEN
    call GetSystemMetrics
    mov [mon_rects+8], eax
    mov ecx, 1                          ; SM_CYSCREEN
    call GetSystemMetrics
    mov [mon_rects+12], eax
    mov dword [mon_count], 1
.have_mon:
    call mon_rect                       ; rax -> rect of mon_index
    mov ecx, [rax+8]
    sub ecx, [rax]
    mov [win_w], ecx
    mov ecx, [rax+12]
    sub ecx, [rax+4]
    mov [win_h], ecx
    cmp dword [opt_win], 0              ; --windowed / --res: smaller window
    je .full_size
    mov eax, [opt_win]
    mov [win_w], eax
    mov eax, [opt_win_h]
    mov [win_h], eax
.full_size:

    xor ecx, ecx
    lea rdx, [cls_name]
    lea r8, [title]
    mov r9d, WSTYLE
    call mon_rect
    movsxd r10, dword [rax]
    mov [rsp+32], r10
    movsxd r10, dword [rax+4]
    mov [rsp+40], r10
    lea rdx, [cls_name]
    xor ecx, ecx
    mov eax, [win_w]
    mov [rsp+48], rax
    mov eax, [win_h]
    mov [rsp+56], rax
    mov qword [rsp+64], 0
    mov qword [rsp+72], 0
    mov rax, [g_hinst]
    mov [rsp+80], rax
    mov qword [rsp+88], 0
    call CreateWindowExA
    mov [g_hwnd], rax

    mov rcx, rax
    mov edx, [g_width]
    mov r8d, [g_height]
    call gfx_init
    call game_init
    cmp byte [script_path], 0
    je .no_script
    lea rcx, [script_path]
    call script_load
.no_script:
    xor ebx, ebx
.exec:
    cmp ebx, [exec_n]
    jae .exec_done
    mov ecx, ebx
    shl ecx, 7
    lea rax, [exec_cmds]
    lea rcx, [rax+rcx]
    call con_run
    inc ebx
    jmp .exec
.exec_done:

    lea rcx, [qpf]
    call QueryPerformanceFrequency
    mov rax, [qpf]
    xor edx, edx
    mov ecx, TARGET_FPS
    div rcx
    mov [frame_ticks], rax
    lea rcx, [qpc_prev]
    call QueryPerformanceCounter
    mov rax, [qpc_prev]
    mov [fps_t0], rax

.frame:
.pump:
    lea rcx, [msg]
    xor edx, edx
    xor r8d, r8d
    xor r9d, r9d
    mov qword [rsp+32], 1               ; PM_REMOVE
    call PeekMessageA
    test eax, eax
    jz .tick
    cmp dword [msg+8], 0x12             ; WM_QUIT
    je .quit
    lea rcx, [msg]
    call TranslateMessage
    lea rcx, [msg]
    call DispatchMessageA
    jmp .pump

.tick:
    lea rcx, [qpc_now]
    call QueryPerformanceCounter
    mov rax, [qpc_now]
    sub rax, [qpc_prev]
    mov rcx, [qpc_now]
    mov [qpc_prev], rcx
    cvtsi2sd xmm0, rax
    cvtsi2sd xmm1, qword [qpf]
    divsd xmm0, xmm1
    cvtsd2ss xmm0, xmm0
    ; frame time history for the perf overlay
    movss xmm1, xmm0
    mulss xmm1, [f_ms]
    movss [g_perf], xmm1
    mov eax, [g_perf+576]
    lea rcx, [g_perf+64]
    movss [rcx+rax*4], xmm1
    inc eax
    and eax, 127
    mov [g_perf+576], eax
    mov rax, [qpc_now]
    mov [lap_prev], rax
    minss xmm0, [max_dt]
    cmp dword [opt_fixed], 0            ; --fixed: every frame is exactly 1/60 s
    je .var_dt
    movss xmm0, [fixed_dt]
.var_dt:
    mulss xmm0, [g_timescale]           ; console 'speed'
    movss [io_tmp], xmm0
    call con_update
    cmp dword [g_menu_open], 0          ; Esc menu: the match is paused
    je .play
    call menu_update
    jmp .played
.play:
    movss xmm0, [io_tmp]
    call game_update
.played:
    mov ecx, 8
    call perf_lap
    call hud_build
    mov ecx, 12
    call perf_lap
    call gfx_render
    ; screenshots: F12, the console/script 'screenshot', and --screenshot on the last frame
    cmp dword [f12_req], 0
    je .no_f12
    mov dword [f12_req], 0
    xor ecx, ecx
    call shot_request
.no_f12:
    cmp dword [g_shot_req], 0
    je .no_shot
    mov dword [g_shot_req], 0
    lea rcx, [g_shot_path]
    call shot_save
.no_shot:
    mov eax, [g_frame]
    cmp eax, [quit_frame]
    jne .no_exit_shot
    cmp byte [shot_exit], 0
    je .no_exit_shot
    lea rcx, [shot_exit]
    call shot_save
.no_exit_shot:
    mov ecx, 16
    call perf_lap
    call gfx_present
    mov ecx, 20
    call perf_lap
    mov eax, [g_frame]
    inc dword [g_frame]
    cmp dword [quit_frame], 0
    je .keep_running
    cmp eax, [quit_frame]
    jae .quit
.keep_running:
    cmp dword [cycle_req], 0
    je .wait
    mov dword [cycle_req], 0
    call cycle_monitor

    ; ---- frame limiter: hold each frame to 1/TARGET_FPS
.wait:
    cmp dword [opt_nolimit], 0
    jne .waited
    lea rcx, [qpc_now]
    call QueryPerformanceCounter
    mov rax, [qpc_prev]
    add rax, [frame_ticks]
    sub rax, [qpc_now]                  ; ticks left in this frame
    jle .waited
    imul rax, rax, 1000
    xor edx, edx
    div qword [qpf]                     ; ms left
    cmp eax, 2
    jb .wait                            ; last ~2 ms: spin for precision
    lea ecx, [eax-1]
    call Sleep
    jmp .wait
.waited:
    mov ecx, 24
    call perf_lap

    ; ---- every 5 s, log the measured frame rate
    inc qword [fps_frames]
    mov rax, [qpc_now]
    sub rax, [fps_t0]
    mov rcx, [qpf]
    cmp rax, rcx
    jb .frame
    mov rbx, rax                        ; elapsed ticks
    mov rax, [fps_frames]
    imul rax, [qpf]
    xor edx, edx
    div rbx                             ; frames per second
    mov [g_fps], eax
    ; adaptive quality: after 3 s below 40 fps, drop the 2x supersample
    cmp eax, 40
    jae .fps_ok
    inc dword [low_secs]
    cmp dword [low_secs], 3
    jb .fps_ok
    cmp dword [g_ss], 1
    je .fps_ok
    cmp dword [g_ss_lock], 0            ; console 'ss' pinned the setting
    jne .fps_ok
    mov dword [g_ss], 1
    lea rcx, [low_text]
    call log_line
    jmp .fps_ok2
.fps_ok:
    cmp eax, 40
    jb .fps_ok2
    mov dword [low_secs], 0
.fps_ok2:
    inc dword [fps_logs]
    cmp dword [fps_logs], 5
    jb .fps_reset
    mov dword [fps_logs], 0
    lea rcx, [numbuf]
    call fmt_fps
    lea rcx, [numbuf]
    call log_line
.fps_reset:
    mov rax, [qpc_now]
    mov [fps_t0], rax
    mov qword [fps_frames], 0
    jmp .frame

.quit:
    xor ecx, ecx
    call ExitProcess

; fmt_fps(rcx = buffer, rax = value): writes "fps <value>"
fmt_fps:
    mov dword [rcx], 'fps '
    lea r8, [rcx+4]
    lea r9, [rcx+31]
    mov byte [r9], 0
    mov r10d, 10
.digit:
    xor edx, edx
    div r10
    add dl, '0'
    dec r9
    mov [r9], dl
    test rax, rax
    jnz .digit
.copy:
    mov dl, [r9]
    mov [r8], dl
    inc r8
    inc r9
    test dl, dl
    jnz .copy
    ret

; eax = eax * render / window (mouse position in render pixels)
scale_x:
    imul eax, RENDER_W
    cdq
    idiv dword [win_w]
    ret
scale_y:
    imul eax, RENDER_H
    cdq
    idiv dword [win_h]
    ret

; ---------------------------------------------------------------- command line
; next_tok: copy the next argument (quotes allowed) from [cmdp] into tok -> eax 1/0
next_tok:
    mov rsi, [cmdp]
.sp:
    cmp byte [rsi], ' '
    je .adv
    cmp byte [rsi], 9
    jne .start
.adv:
    inc rsi
    jmp .sp
.start:
    lea rdi, [tok]
    xor eax, eax
    cmp byte [rsi], 0
    je .end
    xor edx, edx                        ; inside quotes
    mov ecx, 270
.c:
    mov al, [rsi]
    test al, al
    jz .fin
    cmp al, '"'
    jne .nq
    xor edx, 1
    inc rsi
    jmp .c
.nq:
    test edx, edx
    jnz .put
    cmp al, ' '
    je .fin
    cmp al, 9
    je .fin
.put:
    mov [rdi], al
    inc rdi
    inc rsi
    dec ecx
    jnz .c
.fin:
    mov eax, 1
.end:
    mov byte [rdi], 0
    mov [cmdp], rsi
    ret

; tok equals the string at rdx? -> eax 1/0
tok_is:
    lea rcx, [tok]
.l:
    mov al, [rcx]
    cmp al, [rdx]
    jne .no
    test al, al
    jz .yes
    inc rcx
    inc rdx
    jmp .l
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

; decimal at rcx -> eax, rcx past it
atoi:
    xor eax, eax
.d:
    movzx edx, byte [rcx]
    sub edx, '0'
    cmp edx, 9
    ja .done
    imul eax, eax, 10
    add eax, edx
    inc rcx
    jmp .d
.done:
    ret

; copy tok to rcx (max 260)
tok_copy:
    lea rdx, [tok]
    mov r8d, 260
.c:
    mov al, [rdx]
    mov [rcx], al
    test al, al
    jz .d
    inc rdx
    inc rcx
    dec r8d
    jnz .c
    mov byte [rcx], 0
.d:
    ret

%macro OPT 2
    lea rdx, [%1]
    call tok_is
    test eax, eax
    jnz %2
%endmacro

parse_args:
    PROLOGUE
    call GetCommandLineA
    mov [cmdp], rax
    call next_tok                       ; the program itself
.next:
    call next_tok
    test eax, eax
    jz .out
    OPT a_monitor, .monitor
    OPT a_windowed, .windowed
    OPT a_res, .res
    OPT a_frames, .frames
    OPT a_shot, .shot
    OPT a_script, .script
    OPT a_fixed, .fixed
    OPT a_exec, .exec
    OPT a_seed, .seed
    OPT a_nolimit, .nolimit
    ; unknown: note it in the log and carry on
    lea rdi, [argmsg]
    lea rsi, [bad_arg]
.m1:
    mov al, [rsi]
    test al, al
    jz .m2
    mov [rdi], al
    inc rsi
    inc rdi
    jmp .m1
.m2:
    lea rsi, [tok]
.m3:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    test al, al
    jnz .m3
    lea rcx, [argmsg]
    call log_line
    jmp .next
.monitor:
    call next_tok
    lea rcx, [tok]
    call atoi
    mov [mon_index], eax
    jmp .next
.windowed:
    cmp dword [opt_win], 0
    jne .next
    mov dword [opt_win], 1280
    mov dword [opt_win_h], 720
    jmp .next
.res:                                   ; --res 1280x720
    call next_tok
    lea rcx, [tok]
    call atoi
    test eax, eax
    jz .next
    mov ebx, eax
    inc rcx                             ; the 'x'
    call atoi
    test eax, eax
    jz .next
    mov [opt_win], ebx
    mov [opt_win_h], eax
    jmp .next
.frames:
    call next_tok
    lea rcx, [tok]
    call atoi
    mov [quit_frame], eax
    jmp .next
.shot:
    call next_tok
    lea rcx, [shot_exit]
    call tok_copy
    cmp dword [quit_frame], 0
    jne .next
    mov dword [quit_frame], 120         ; default: two seconds in
    jmp .next
.script:
    call next_tok
    lea rcx, [script_path]
    call tok_copy
    jmp .next
.fixed:
    mov dword [opt_fixed], 1
    jmp .next
.nolimit:
    mov dword [opt_nolimit], 1
    jmp .next
.seed:
    call next_tok
    lea rcx, [tok]
    call atoi
    test eax, eax
    jz .next                            ; xorshift needs a non-zero seed
    mov [g_rng], eax
    jmp .next
.exec:
    call next_tok
    mov eax, [exec_n]
    cmp eax, 8
    jae .next
    shl eax, 7
    lea rcx, [exec_cmds]
    add rcx, rax
    lea rdx, [tok]
    mov r8d, 126
.ec:
    mov al, [rdx]
    mov [rcx], al
    test al, al
    jz .ecd
    inc rdx
    inc rcx
    dec r8d
    jnz .ec
    mov byte [rcx], 0
.ecd:
    inc dword [exec_n]
    jmp .next
.out:
    EPILOGUE

; perf_lap(ecx = byte offset into g_perf): store ms since the previous lap
perf_lap:
    sub rsp, 40
    mov [lap_off], ecx
    lea rcx, [lap_now]
    call QueryPerformanceCounter
    mov rax, [lap_now]
    mov rcx, rax
    sub rax, [lap_prev]
    mov [lap_prev], rcx
    cvtsi2sd xmm0, rax
    cvtsi2sd xmm1, qword [qpf]
    divsd xmm0, xmm1
    cvtsd2ss xmm0, xmm0
    mulss xmm0, [f_ms]
    mov eax, [lap_off]
    lea rcx, [g_perf]
    movss [rcx+rax], xmm0
    add rsp, 40
    ret

; LRESULT wndproc(hwnd, msg, wparam, lparam)
wndproc:
    cmp edx, 2                          ; WM_DESTROY
    je .destroy
    cmp edx, 0x204                      ; WM_RBUTTONDOWN
    je .rdown
    cmp edx, 0x200                      ; WM_MOUSEMOVE
    je .move
    cmp edx, 0x100                      ; WM_KEYDOWN
    je .key
    cmp edx, 0x102                      ; WM_CHAR: console typing
    je .char
    cmp edx, 0x201                      ; WM_LBUTTONDOWN: menu clicks
    je .ldown
    jmp DefWindowProcA

.ldown:
    call .store_mouse
    cmp dword [g_menu_open], 0
    je .ret0
    call menu_click
    jmp .ret0

.char:
    mov ecx, r8d
    call con_char
    xor eax, eax
    ret

.destroy:
    sub rsp, 40
    xor ecx, ecx
    call PostQuitMessage
    add rsp, 40
    xor eax, eax
    ret

.move:
    call .store_mouse
    test r8d, 2                         ; MK_RBUTTON held: keep steering
    jz .ret0
    jmp .click
.rdown:
    call .store_mouse
.click:
    cmp dword [g_menu_open], 0          ; paused: no orders
    jne .ret0
    mov eax, [g_mouse_x]
    mov [g_click_x], eax
    mov eax, [g_mouse_y]
    mov [g_click_y], eax
    mov dword [g_rclick], 1
.ret0:
    xor eax, eax
    ret

.store_mouse:
    movsx eax, r9w
    call scale_x
    mov [g_mouse_x], eax
    mov rax, r9
    shr rax, 16
    movsx eax, ax
    call scale_y
    mov [g_mouse_y], eax
    ret

.key:
    cmp dword [g_con_open], 0
    je .key_game
    ; console open: Esc, ` and F1 close it, F2 still moves monitors,
    ; everything else is typing (arrives as WM_CHAR)
    cmp r8d, 0x1B
    je .con_t
    cmp r8d, 0xC0
    je .con_t
    cmp r8d, 0x70
    je .con_t
    cmp r8d, 0x71
    jne .ret0
    mov dword [cycle_req], 1
    jmp .ret0
.con_t:
    test r9d, 0x40000000
    jnz .ret0
    call con_toggle
    jmp .ret0
.key_game:
    cmp dword [g_menu_open], 0
    je .key_play
    ; menu open: Esc closes it, F12 still screenshots, the rest drives the menu
    cmp r8d, 0x1B
    je .menu_t
    cmp r8d, 0x7B
    je .k_f2b
    mov ecx, r8d
    call menu_key
    jmp .ret0
.menu_t:
    test r9d, 0x40000000
    jnz .ret0
    call menu_toggle
    jmp .ret0
.key_play:
    cmp r8d, 0x1B                       ; VK_ESCAPE: pause / settings menu
    je .menu_t
    test r9d, 0x40000000                ; ignore auto-repeat
    jnz .ret0
    cmp r8d, 0xC0                       ; ` : console
    je .con_t
    cmp r8d, 0x70                       ; F1: console
    je .con_t
    cmp r8d, 0x59                       ; 'Y': toggle camera lock
    jne .k_q
    xor dword [g_camlock_toggle], 1
    jmp .ret0
.k_q:
    cmp r8d, 0x51
    jne .k_w
    or dword [g_keys], 1
    jmp .ret0
.k_w:
    cmp r8d, 0x57
    jne .k_e
    or dword [g_keys], 2
    jmp .ret0
.k_e:
    cmp r8d, 0x45
    jne .k_r
    or dword [g_keys], 4
    jmp .ret0
.k_r:
    cmp r8d, 0x52
    jne .k_f2
    or dword [g_keys], 8
    jmp .ret0
.k_f2:
    cmp r8d, 0xBE                       ; '.': performance overlay
    jne .k_f2b
    xor dword [g_perf_on], 1
    jmp .ret0
.k_f2b:
    cmp r8d, 0x7B                       ; F12: screenshot
    jne .k_f2c
    mov dword [f12_req], 1
    jmp .ret0
.k_f2c:
    cmp r8d, 0x71                       ; F2: next monitor
    jne .ret0
    mov dword [cycle_req], 1
    jmp .ret0

; ---------------------------------------------------------------- monitors
; BOOL CALLBACK enum_monitor(HMONITOR, HDC, LPRECT, LPARAM): collect monitor rects
enum_monitor:
    mov eax, [mon_count]
    cmp eax, 8
    jae .done
    shl eax, 4
    lea rdx, [mon_rects]
    add rdx, rax
    mov rax, [r8]
    mov [rdx], rax
    mov rax, [r8+8]
    mov [rdx+8], rax
    inc dword [mon_count]
.done:
    mov eax, 1
    ret

; rax = &mon_rects[mon_index]
mon_rect:
    mov eax, [mon_index]
    shl eax, 4
    lea rdx, [mon_rects]
    add rax, rdx
    ret

; move the window to the next monitor and remember it
cycle_monitor:
    PROLOGUE
    mov eax, [mon_index]
    inc eax
    cmp eax, [mon_count]
    jb .set
    xor eax, eax
.set:
    mov [mon_index], eax
    call mon_rect
    mov rbx, rax
    mov ecx, [rbx+8]
    sub ecx, [rbx]
    mov [win_w], ecx
    mov ecx, [rbx+12]
    sub ecx, [rbx+4]
    mov [win_h], ecx
    mov rcx, [g_hwnd]
    xor edx, edx                        ; HWND_TOP
    mov r8d, [rbx]
    mov r9d, [rbx+4]
    mov eax, [win_w]
    mov [rsp+32], rax
    mov eax, [win_h]
    mov [rsp+40], rax
    mov qword [rsp+48], 0x40            ; SWP_SHOWWINDOW
    call SetWindowPos
    call save_cfg
    EPILOGUE

; kincore.cfg holds one digit: the monitor index
load_cfg:
    ; kincore.cfg: one character per setting, '0' + value:
    ;   monitor, master/10, music/10, effects/10, graphics (0 auto 1 fast 2 sharp), fps counter
    ; Older files with only the monitor byte still load.
    PROLOGUE
    lea rcx, [cfg_name]
    mov edx, 0x80000000                 ; GENERIC_READ
    mov r8d, 1
    xor r9d, r9d
    mov qword [rsp+32], 3               ; OPEN_EXISTING
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call CreateFileA
    cmp rax, -1
    je .out
    mov rbx, rax
    mov rcx, rax
    lea rdx, [cfg_buf]
    mov r8d, 16
    lea r9, [io_tmp+8]
    mov qword [rsp+32], 0
    call ReadFile
    mov rcx, rbx
    call CloseHandle
    mov esi, [io_tmp+8]                 ; bytes read
    lea rbx, [cfg_buf]
    cmp esi, 1
    jb .out
    movzx eax, byte [rbx]
    sub eax, '0'
    cmp eax, 8
    jae .vols
    mov [mon_index], eax
.vols:
    cmp esi, 6
    jb .out
    movzx eax, byte [rbx+1]
    sub eax, '0'
    cmp eax, 10
    ja .m1
    imul eax, eax, 10
    mov [g_vol_master], eax
.m1:
    movzx eax, byte [rbx+2]
    sub eax, '0'
    cmp eax, 10
    ja .m2
    imul eax, eax, 10
    mov [g_vol_music], eax
.m2:
    movzx eax, byte [rbx+3]
    sub eax, '0'
    cmp eax, 10
    ja .m3
    imul eax, eax, 10
    mov [g_vol_sfx], eax
.m3:
    movzx eax, byte [rbx+4]
    sub eax, '0'
    cmp eax, 2
    ja .m4
    mov [g_quality], eax
.m4:
    movzx eax, byte [rbx+5]
    sub eax, '0'
    cmp eax, 1
    ja .out
    mov [g_show_fps], eax
.out:
    EPILOGUE

save_cfg:
    PROLOGUE
    lea rbx, [cfg_buf]
    mov eax, [mon_index]
    add eax, '0'
    mov [rbx], al
    mov ecx, 10
    mov eax, [g_vol_master]
    xor edx, edx
    div ecx
    add eax, '0'
    mov [rbx+1], al
    mov eax, [g_vol_music]
    xor edx, edx
    div ecx
    add eax, '0'
    mov [rbx+2], al
    mov eax, [g_vol_sfx]
    xor edx, edx
    div ecx
    add eax, '0'
    mov [rbx+3], al
    mov eax, [g_quality]
    add eax, '0'
    mov [rbx+4], al
    mov eax, [g_show_fps]
    add eax, '0'
    mov [rbx+5], al
    lea rcx, [cfg_name]
    mov edx, 0x40000000                 ; GENERIC_WRITE
    xor r8d, r8d
    xor r9d, r9d
    mov qword [rsp+32], 2               ; CREATE_ALWAYS
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call CreateFileA
    cmp rax, -1
    je .out
    mov rbx, rax
    mov rcx, rax
    lea rdx, [cfg_buf]
    mov r8d, 6
    lea r9, [io_tmp+8]
    mov qword [rsp+32], 0
    call WriteFile
    mov rcx, rbx
    call CloseHandle
.out:
    EPILOGUE
