; KINCORE immediate-mode 2D batcher for the HUD.
; Every call appends quads (6 vertices: x, y, u, v, rgba) in output pixels;
; gfx.asm uploads ui_verts once per frame and draws them alpha-blended.
;
; Internal calling convention (not Win64 floats-by-position):
;   ui_rect   xmm0 x, xmm1 y, xmm2 w, xmm3 h, r8d colour (0xAABBGGRR)
;   ui_text   xmm0 x, xmm1 y(top), xmm2 size(px), rcx str, r8d colour, edx align 0 left/1 centre/2 right
;   ui_textw  rcx str, xmm2 size -> xmm0 width
;   fmt_int   ecx value, rdx buffer (zero-terminated decimal)
;   string builder into sb_buf (max 255 chars): sb_reset, sb_str rcx,
;   sb_int ecx, sb_fix2 xmm0 (non-negative, 2 decimals), sb_chr cl
%include "macros.inc"

extern font_blob
global ui_verts, ui_count, ui_begin, ui_rect, ui_text, ui_textw, fmt_int
global sb_buf, sb_reset, sb_str, sb_int, sb_fix2, sb_chr

UI_MAXV equ 24000
CELLW   equ 40
CELLH   equ 48
ATLASW  equ 640
ATLASH  equ 288

section .data
align 16
f_white_u   dd 0.96875              ; centre of the solid cell (char 127)
f_white_v   dd 0.91666667
f_inv_cellh dd 0.02083333           ; 1/48
f_cellw     dd 40.0
f_cellh     dd 48.0
f_du        dd 0.0625               ; 40/640
f_dv        dd 0.16666667           ; 48/288
f_half      dd 0.5
f_track     dd 0.03                 ; letter spacing, fraction of size
f_hundred   dd 100.0
f_rnd       dd 0.5

section .bss
alignb 16
ui_verts    resb 20*UI_MAXV
ui_count    resd 1
q_x0        resd 1
q_y0        resd 1
q_x1        resd 1
q_y1        resd 1
q_u0        resd 1
q_v0        resd 1
q_u1        resd 1
q_v1        resd 1
q_col       resd 1
t_x         resd 1
t_y         resd 1
t_scale     resd 1
t_track     resd 1
digits      resb 16
sb_buf      resb 256
sb_len      resd 1
sb_tmp      resb 16

section .text
ui_begin:
    mov dword [ui_count], 0
    ret

; append the quad described by q_*
emit_quad:
    mov eax, [ui_count]
    cmp eax, UI_MAXV-6
    ja .full
    imul r10d, eax, 20
    lea r11, [ui_verts]
    add r11, r10
    add eax, 6
    mov [ui_count], eax
    mov r9d, [q_col]
%macro VTX 4
    mov eax, [%1]
    mov [r11], eax
    mov eax, [%2]
    mov [r11+4], eax
    mov eax, [%3]
    mov [r11+8], eax
    mov eax, [%4]
    mov [r11+12], eax
    mov [r11+16], r9d
    add r11, 20
%endmacro
    VTX q_x0, q_y0, q_u0, q_v0
    VTX q_x1, q_y0, q_u1, q_v0
    VTX q_x1, q_y1, q_u1, q_v1
    VTX q_x0, q_y0, q_u0, q_v0
    VTX q_x1, q_y1, q_u1, q_v1
    VTX q_x0, q_y1, q_u0, q_v1
.full:
    ret

ui_rect:
    movss [q_x0], xmm0
    movss [q_y0], xmm1
    addss xmm0, xmm2
    addss xmm1, xmm3
    movss [q_x1], xmm0
    movss [q_y1], xmm1
    mov eax, [f_white_u]
    mov [q_u0], eax
    mov [q_u1], eax
    mov eax, [f_white_v]
    mov [q_v0], eax
    mov [q_v1], eax
    mov [q_col], r8d
    jmp emit_quad

; width of a string at a given size
ui_textw:
    movss xmm3, xmm2
    mulss xmm3, [f_inv_cellh]           ; scale
    movss xmm4, xmm2
    mulss xmm4, [f_track]
    xorps xmm0, xmm0
    lea r10, [font_blob+16]
.next:
    movzx eax, byte [rcx]
    test eax, eax
    jz .done
    inc rcx
    sub eax, 32
    jb .next
    cmp eax, 94
    ja .next
    movzx eax, byte [r10+rax]
    cvtsi2ss xmm1, eax
    mulss xmm1, xmm3
    addss xmm0, xmm1
    addss xmm0, xmm4
    jmp .next
.done:
    subss xmm0, xmm4
    ret

ui_text:
    push rbx
    push rsi
    mov rbx, rcx
    mov [q_col], r8d
    movss [t_y], xmm1
    movss xmm3, xmm2
    mulss xmm3, [f_inv_cellh]
    movss [t_scale], xmm3
    movss xmm4, xmm2
    mulss xmm4, [f_track]
    movss [t_track], xmm4
    test edx, edx
    jz .placed
    movss [t_x], xmm0
    mov esi, edx
    mov rcx, rbx
    call ui_textw
    cmp esi, 1
    jne .right
    mulss xmm0, [f_half]
.right:
    movss xmm1, [t_x]
    subss xmm1, xmm0
    movss xmm0, xmm1
.placed:
    movss [t_x], xmm0
    ; glyph quads are a full cell tall, positioned from the top
    movss xmm0, [t_y]
    movss [q_y0], xmm0
    movss xmm1, [f_cellh]
    mulss xmm1, [t_scale]
    addss xmm0, xmm1
    movss [q_y1], xmm0
.loop:
    movzx eax, byte [rbx]
    test eax, eax
    jz .done
    inc rbx
    sub eax, 32
    jb .loop
    cmp eax, 94
    ja .loop
    mov esi, eax
    test eax, eax
    jz .advance                         ; space: no quad
    ; uv of cell (col = i & 15, row = i >> 4)
    mov ecx, eax
    and ecx, 15
    cvtsi2ss xmm0, ecx
    mulss xmm0, [f_du]
    movss [q_u0], xmm0
    addss xmm0, [f_du]
    movss [q_u1], xmm0
    mov ecx, eax
    shr ecx, 4
    cvtsi2ss xmm0, ecx
    mulss xmm0, [f_dv]
    movss [q_v0], xmm0
    addss xmm0, [f_dv]
    movss [q_v1], xmm0
    movss xmm0, [t_x]
    movss [q_x0], xmm0
    movss xmm1, [f_cellw]
    mulss xmm1, [t_scale]
    addss xmm0, xmm1
    movss [q_x1], xmm0
    call emit_quad
.advance:
    lea r10, [font_blob+16]
    movzx eax, byte [r10+rsi]
    cvtsi2ss xmm0, eax
    mulss xmm0, [t_scale]
    addss xmm0, [t_x]
    addss xmm0, [t_track]
    movss [t_x], xmm0
    jmp .loop
.done:
    pop rsi
    pop rbx
    ret

; fmt_int(ecx value, rdx buffer)
fmt_int:
    mov r8, rdx
    mov eax, ecx
    test eax, eax
    jns .pos
    mov byte [r8], '-'
    inc r8
    neg eax
.pos:
    lea r9, [digits]
    mov r10, r9
    mov ecx, 10
.d:
    xor edx, edx
    div ecx
    add dl, '0'
    mov [r9], dl
    inc r9
    test eax, eax
    jnz .d
.c:
    dec r9
    mov al, [r9]
    mov [r8], al
    inc r8
    cmp r9, r10
    jne .c
    mov byte [r8], 0
    ret

; ---------------------------------------------------------------- string builder
sb_reset:
    mov dword [sb_len], 0
    mov byte [sb_buf], 0
    ret

; append one character (cl)
sb_chr:
    mov eax, [sb_len]
    cmp eax, 254
    jae .out
    lea rdx, [sb_buf]
    mov [rdx+rax], cl
    mov byte [rdx+rax+1], 0
    inc eax
    mov [sb_len], eax
.out:
    ret

; append a zero-terminated string (rcx)
sb_str:
    mov r8, rcx
.l:
    movzx ecx, byte [r8]
    test ecx, ecx
    jz .out
    call sb_chr
    inc r8
    jmp .l
.out:
    ret

; append a signed decimal (ecx)
sb_int:
    lea rdx, [sb_tmp]
    call fmt_int
    lea rcx, [sb_tmp]
    jmp sb_str

; append xmm0 with two decimals (negative values clamp to 0)
sb_fix2:
    xorps xmm1, xmm1
    maxss xmm0, xmm1
    mulss xmm0, [f_hundred]
    addss xmm0, [f_rnd]
    cvttss2si eax, xmm0
    xor edx, edx
    mov ecx, 100
    div ecx
    push rdx
    mov ecx, eax
    call sb_int
    mov cl, '.'
    call sb_chr
    pop rax
    xor edx, edx
    mov ecx, 10
    div ecx
    push rdx
    lea ecx, [eax+'0']
    call sb_chr
    pop rcx
    add ecx, '0'
    jmp sb_chr
