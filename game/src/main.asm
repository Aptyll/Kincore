; KINCORE entry point: window, input, main loop. No C runtime.
%include "macros.inc"

extern GetModuleHandleA, RegisterClassExA, CreateWindowExA, PeekMessageA
extern TranslateMessage, DispatchMessageA, DefWindowProcA, PostQuitMessage
extern ExitProcess, LoadCursorA, AdjustWindowRect, DestroyWindow
extern QueryPerformanceCounter, QueryPerformanceFrequency, SetProcessDPIAware
extern gfx_init, gfx_render, game_init, game_update

global start, wndproc
global g_hwnd, g_width, g_height
global g_mouse_x, g_mouse_y, g_rclick, g_click_x, g_click_y, g_camlock_toggle

WIN_W  equ 1600
WIN_H  equ 900
WSTYLE equ 0x10CA0000          ; WS_VISIBLE | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX
CW_USEDEFAULT equ 0x80000000

section .data
g_width   dd WIN_W
g_height  dd WIN_H
cls_name  db "KincoreWnd", 0
title     db "KINCORE  |  Right-click: move   Arrows: pan   Space: center   Y: lock camera   Esc: quit", 0
max_dt    dd 0.05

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
msg        resb 48
wc         resb 80
rect       resd 4

section .text
start:
    PROLOGUE
    call SetProcessDPIAware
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

    mov dword [rect], 0
    mov dword [rect+4], 0
    mov dword [rect+8], WIN_W
    mov dword [rect+12], WIN_H
    lea rcx, [rect]
    mov edx, WSTYLE
    xor r8d, r8d
    call AdjustWindowRect

    xor ecx, ecx
    lea rdx, [cls_name]
    lea r8, [title]
    mov r9d, WSTYLE
    mov dword [rsp+32], CW_USEDEFAULT
    mov dword [rsp+40], CW_USEDEFAULT
    mov eax, [rect+8]
    sub eax, [rect]
    mov [rsp+48], rax
    mov eax, [rect+12]
    sub eax, [rect+4]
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
    lea rcx, [qpc_prev]
    call QueryPerformanceCounter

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
    jmp .frame

.quit:
    xor ecx, ecx
    call ExitProcess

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
    movsx eax, r9w
    mov [g_mouse_x], eax
    mov rax, r9
    shr rax, 16
    movsx eax, ax
    mov [g_mouse_y], eax
    test r8d, 2                         ; MK_RBUTTON held: keep steering
    jz .ret0
    jmp .click
.rdown:
    movsx eax, r9w
    mov [g_mouse_x], eax
    mov rax, r9
    shr rax, 16
    movsx eax, ax
    mov [g_mouse_y], eax
.click:
    mov eax, [g_mouse_x]
    mov [g_click_x], eax
    mov eax, [g_mouse_y]
    mov [g_click_y], eax
    mov dword [g_rclick], 1
.ret0:
    xor eax, eax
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
