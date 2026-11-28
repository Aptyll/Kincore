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
extern timeBeginPeriod
extern gfx_init, gfx_render, game_init, game_update, log_line

global start, wndproc
global g_hwnd, g_width, g_height
global g_mouse_x, g_mouse_y, g_rclick, g_click_x, g_click_y, g_camlock_toggle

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
max_dt    dd 0.05
fps_text  db "fps ", 0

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

    ; borderless window over the whole primary display
    xor ecx, ecx                        ; SM_CXSCREEN
    call GetSystemMetrics
    mov [win_w], eax
    mov ecx, 1                          ; SM_CYSCREEN
    call GetSystemMetrics
    mov [win_h], eax

    xor ecx, ecx
    lea rdx, [cls_name]
    lea r8, [title]
    mov r9d, WSTYLE
    mov qword [rsp+32], 0
    mov qword [rsp+40], 0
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
    minss xmm0, [max_dt]
    call game_update
    call gfx_render

    ; ---- frame limiter: hold each frame to 1/TARGET_FPS
.wait:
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

    ; ---- every 5 s, log the measured frame rate
    inc qword [fps_frames]
    mov rax, [qpc_now]
    sub rax, [fps_t0]
    mov rcx, [qpf]
    imul rcx, rcx, 5
    cmp rax, rcx
    jb .frame
    mov rbx, rax                        ; elapsed ticks
    mov rax, [fps_frames]
    imul rax, [qpf]
    xor edx, edx
    div rbx                             ; frames per second
    lea rcx, [numbuf]
    call fmt_fps
    lea rcx, [numbuf]
    call log_line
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
    jmp DefWindowProcA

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
    cmp r8d, 0x1B                       ; VK_ESCAPE
    je .esc
    cmp r8d, 0x59                       ; 'Y': toggle camera lock (ignore auto-repeat)
    jne .ret0
    test r9d, 0x40000000
    jnz .ret0
    xor dword [g_camlock_toggle], 1
    jmp .ret0
.esc:
    sub rsp, 40
    call DestroyWindow
    add rsp, 40
    xor eax, eax
    ret
