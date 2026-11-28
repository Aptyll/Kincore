; KINCORE screenshots: copy the back buffer to a staging texture and write a PNG.
; Called between gfx_render and gfx_present, while the back buffer still holds
; the finished frame (HUD included). The PNG is uncompressed (stored deflate
; blocks), about 6 MB at 1080p: simple, exact, readable by every tool.
;
;   shot_save(rcx = zero-terminated path) -> eax 1 ok / 0 failed
%include "macros.inc"

extern pDev, pCtx, pBBTex, g_width, g_height, log_line
extern CreateFileA, WriteFile, CloseHandle
global shot_save

DEV_CreateTexture2D equ 5
CTX_Map             equ 14
CTX_Unmap           equ 15
CTX_CopyResource    equ 47

MAXW      equ 3840
MAXH      equ 2160
RAW_MAX   equ (MAXW*3+1)*MAXH
Z_MAX     equ RAW_MAX + (RAW_MAX/65535+1)*5 + 16

section .data
png_sig   db 0x89, "PNG", 13, 10, 26, 10
s_saved   db "screenshot saved: ", 0
s_failed  db "screenshot failed: ", 0

section .bss
alignb 16
staging   resq 1
mapped    resq 2                        ; pData, RowPitch/DepthPitch
tdesc     resd 11
crc_tab   resd 256
crc_ready resd 1
ihdr      resb 16
chunk_hdr resb 8
crc_out   resb 4
written   resd 2
hfile     resq 1
z_len     resq 1
raw_len   resq 1
sh_w      resd 1
sh_h      resd 1
logmsg    resb 300
shot_raw  resb RAW_MAX
shot_z    resb Z_MAX

section .text

; build the CRC-32 table (polynomial 0xEDB88320)
crc_init:
    lea r8, [crc_tab]
    xor ecx, ecx
.n:
    mov eax, ecx
    mov edx, 8
.k:
    shr eax, 1
    jnc .nx
    xor eax, 0xEDB88320
.nx:
    dec edx
    jnz .k
    mov [r8+rcx*4], eax
    inc ecx
    cmp ecx, 256
    jb .n
    mov dword [crc_ready], 1
    ret

; crc_update(eax = running crc, rcx = data, rdx = length) -> eax
crc_update:
    lea r8, [crc_tab]
    test rdx, rdx
    jz .done
.l:
    movzx r9d, byte [rcx]
    xor r9d, eax
    and r9d, 0xFF
    shr eax, 8
    xor eax, [r8+r9*4]
    inc rcx
    dec rdx
    jnz .l
.done:
    ret

; write_raw(rcx = data, edx = length) to hfile
write_raw:
    sub rsp, 56
    mov r8d, edx
    mov rdx, rcx
    mov rcx, [hfile]
    lea r9, [written]
    mov qword [rsp+32], 0
    call WriteFile
    add rsp, 56
    ret

; write_chunk(ecx = type fourcc as bytes in memory order, rdx = data, r8 = length)
write_chunk:
    PROLOGUE
    mov rsi, rdx
    mov rdi, r8
    mov [chunk_hdr+4], ecx
    mov eax, edi
    bswap eax
    mov [chunk_hdr], eax
    lea rcx, [chunk_hdr]
    mov edx, 8
    call write_raw
    test rdi, rdi
    jz .crc
    mov rcx, rsi
    mov edx, edi
    call write_raw
.crc:
    mov eax, 0xFFFFFFFF
    lea rcx, [chunk_hdr+4]
    mov edx, 4
    call crc_update
    mov rcx, rsi
    mov rdx, rdi
    call crc_update
    not eax
    bswap eax
    mov [crc_out], eax
    lea rcx, [crc_out]
    mov edx, 4
    call write_raw
    EPILOGUE

; append "prefix path" to the log and console
say:                                    ; rcx = prefix, rdx = path
    PROLOGUE
    lea rdi, [logmsg]
    mov rsi, rcx
    mov ecx, 40
.a:
    mov al, [rsi]
    test al, al
    jz .b
    mov [rdi], al
    inc rsi
    inc rdi
    dec ecx
    jnz .a
.b:
    mov rsi, rdx
    mov ecx, 250
.c:
    mov al, [rsi]
    mov [rdi], al
    test al, al
    jz .d
    inc rsi
    inc rdi
    dec ecx
    jnz .c
    mov byte [rdi], 0
.d:
    lea rcx, [logmsg]
    call log_line
    EPILOGUE

shot_save:
    PROLOGUE
    mov r12, rcx                        ; path
    cmp dword [crc_ready], 0
    jne .crc_ok
    call crc_init
.crc_ok:
    mov ebx, [g_width]
    mov esi, [g_height]
    cmp ebx, MAXW
    ja .fail
    cmp esi, MAXH
    ja .fail
    mov [sh_w], ebx
    mov [sh_h], esi

    ; staging copy of the back buffer (created on first use)
    cmp qword [staging], 0
    jne .have_staging
    lea rdi, [tdesc]
    mov [rdi], ebx
    mov [rdi+4], esi
    mov dword [rdi+8], 1                ; MipLevels
    mov dword [rdi+12], 1               ; ArraySize
    mov dword [rdi+16], 28              ; R8G8B8A8_UNORM
    mov dword [rdi+20], 1               ; SampleDesc.Count
    mov dword [rdi+24], 0
    mov dword [rdi+28], 3               ; USAGE_STAGING
    mov dword [rdi+32], 0               ; no bind flags
    mov dword [rdi+36], 0x20000         ; CPU_ACCESS_READ
    mov dword [rdi+40], 0
    mov rcx, [pDev]
    mov rdx, rdi
    xor r8d, r8d
    lea r9, [staging]
    VCALL DEV_CreateTexture2D
    test eax, eax
    js .fail
.have_staging:
    mov rcx, [pCtx]
    mov rdx, [staging]
    mov r8, [pBBTex]
    VCALL CTX_CopyResource
    mov rcx, [pCtx]
    mov rdx, [staging]
    xor r8d, r8d
    mov r9d, 1                          ; MAP_READ
    mov qword [rsp+32], 0
    lea rax, [mapped]
    mov [rsp+40], rax
    VCALL CTX_Map
    test eax, eax
    js .fail

    ; raw scanlines: filter byte 0, then RGB
    lea rdi, [shot_raw]
    xor r10d, r10d                      ; y
.row:
    mov byte [rdi], 0
    inc rdi
    mov rax, [mapped]
    mov ecx, [mapped+8]                 ; RowPitch
    imul rcx, r10
    add rax, rcx
    mov ecx, ebx
.px:
    mov edx, [rax]
    mov [rdi], dx
    shr edx, 16
    mov [rdi+2], dl
    add rax, 4
    add rdi, 3
    dec ecx
    jnz .px
    inc r10d
    cmp r10d, esi
    jb .row
    lea rax, [shot_raw]
    sub rdi, rax
    mov [raw_len], rdi

    mov rcx, [pCtx]
    mov rdx, [staging]
    xor r8d, r8d
    VCALL CTX_Unmap

    ; zlib stream of stored blocks + adler32
    lea rdi, [shot_z]
    mov word [rdi], 0x0178              ; 78 01
    add rdi, 2
    lea rsi, [shot_raw]
    mov r9, [raw_len]                   ; remaining
.blk:
    mov ecx, 65535
    cmp r9, rcx
    ja .big
    mov ecx, r9d
.big:
    xor eax, eax
    cmp r9, rcx
    jne .nf
    mov eax, 1                          ; final block
.nf:
    mov [rdi], al
    mov [rdi+1], cx
    mov edx, ecx
    not edx
    mov [rdi+3], dx
    add rdi, 5
    sub r9, rcx
    rep movsb
    test r9, r9
    jnz .blk
    ; adler32 of the raw data
    lea rcx, [shot_raw]
    mov r8, [raw_len]
    mov eax, 1                          ; a
    xor edx, edx                        ; b
.ad:
    mov r10d, 5552                      ; largest run without overflow
    cmp r8, r10
    jae .run
    mov r10, r8
.run:
    sub r8, r10
.ad_in:
    test r10, r10
    jz .ad_mod
    movzx r9d, byte [rcx]
    add eax, r9d
    add edx, eax
    inc rcx
    dec r10
    jmp .ad_in
.ad_mod:
    push rdx
    xor edx, edx
    mov r9d, 65521
    div r9d
    mov eax, edx                        ; a %= 65521
    pop rdx
    push rax
    mov eax, edx
    xor edx, edx
    div r9d
    pop rax                             ; b %= 65521 is in edx
    test r8, r8
    jnz .ad
    shl edx, 16
    or eax, edx
    bswap eax
    mov [rdi], eax
    add rdi, 4
    lea rax, [shot_z]
    sub rdi, rax
    mov [z_len], rdi

    ; file
    mov rcx, r12
    mov edx, 0x40000000                 ; GENERIC_WRITE
    xor r8d, r8d
    xor r9d, r9d
    mov qword [rsp+32], 2               ; CREATE_ALWAYS
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call CreateFileA
    cmp rax, -1
    je .fail
    mov [hfile], rax
    lea rcx, [png_sig]
    mov edx, 8
    call write_raw
    mov eax, [sh_w]
    bswap eax
    mov [ihdr], eax
    mov eax, [sh_h]
    bswap eax
    mov [ihdr+4], eax
    mov byte [ihdr+8], 8                ; bit depth
    mov byte [ihdr+9], 2                ; truecolour RGB
    mov byte [ihdr+10], 0
    mov byte [ihdr+11], 0
    mov byte [ihdr+12], 0
    mov ecx, 'IHDR'
    lea rdx, [ihdr]
    mov r8d, 13
    call write_chunk
    mov ecx, 'IDAT'
    lea rdx, [shot_z]
    mov r8, [z_len]
    call write_chunk
    mov ecx, 'IEND'
    xor edx, edx
    xor r8d, r8d
    call write_chunk
    mov rcx, [hfile]
    call CloseHandle
    lea rcx, [s_saved]
    mov rdx, r12
    call say
    mov eax, 1
    jmp .out
.fail:
    lea rcx, [s_failed]
    mov rdx, r12
    call say
    xor eax, eax
.out:
    EPILOGUE
