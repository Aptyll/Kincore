; KINCORE renderer backend: Direct3D 11.
;
; The rest of the game only calls gfx_init(hwnd, w, h) and gfx_render(), and
; hands over the instance table (g_inst) plus the camera (g_cam). Swapping the
; graphics API means replacing this file and kincore.hlsl, nothing else.
%include "macros.inc"

extern D3D11CreateDeviceAndSwapChain, D3DCompile
extern GetModuleHandleA, GetProcAddress
extern MessageBoxA, ExitProcess, CreateFileA, WriteFile, CloseHandle, lstrlenA
extern asset_blob, hlsl_src, hlsl_len
extern g_inst, g_ninst, g_cam, g_time, g_so
extern ui_verts, ui_count, font_blob, g_perf, con_print

global gfx_init, gfx_render, gfx_present, fatal_hr, log_line, g_ss, g_adapter
global pDev, pCtx, pBBTex

SSF equ 2                               ; supersample factor (hard-wired in the passes below)

; ID3D11Device vtable
DEV_CreateBuffer            equ 3
DEV_CreateTexture2D         equ 5
DEV_CreateShaderResourceView equ 7
DEV_CreateRenderTargetView  equ 9
DEV_CreateDepthStencilView  equ 10
DEV_CreateInputLayout       equ 11
DEV_CreateVertexShader      equ 12
DEV_CreatePixelShader       equ 15
DEV_CreateBlendState        equ 20
DEV_CreateRasterizerState   equ 22
DEV_CreateSamplerState      equ 23
DEV_CreateQuery             equ 24
; ID3D11DeviceContext vtable
CTX_VSSetConstantBuffers    equ 7
CTX_PSSetShaderResources    equ 8
CTX_PSSetShader             equ 9
CTX_PSSetSamplers           equ 10
CTX_VSSetShader             equ 11
CTX_Draw                    equ 13
CTX_Map                     equ 14
CTX_Unmap                   equ 15
CTX_PSSetConstantBuffers    equ 16
CTX_IASetInputLayout        equ 17
CTX_IASetVertexBuffers      equ 18
CTX_IASetPrimitiveTopology  equ 24
CTX_OMSetRenderTargets      equ 33
CTX_OMSetBlendState         equ 35
CTX_Begin                   equ 27
CTX_End                     equ 28
CTX_GetData                 equ 29
CTX_RSSetState              equ 43
CTX_RSSetViewports          equ 44
CTX_ClearRenderTargetView   equ 50
CTX_ClearDepthStencilView   equ 53
; IDXGISwapChain / ID3DBlob / IUnknown
SC_Present                  equ 8
SC_GetBuffer                equ 9
BLOB_GetBufferPointer       equ 3
BLOB_GetBufferSize          equ 4
UNK_Release                 equ 2

FMT_RGBA32F equ 2
FMT_RGBA8   equ 28
FMT_D32F    equ 40
FMT_R8      equ 61
UI_VSIZE    equ 20
UI_MAXV     equ 24000

section .data
align 16
IID_IDXGIDevice dd 0x54ec77fa
                dw 0x1377, 0x44e6
                db 0x8c, 0x32, 0x88, 0xfd, 0x5f, 0x44, 0xc8, 0x4c
IID_ID3D11Texture2D dd 0x6f15aaf2
                    dw 0xd208, 0x4e89
                    db 0x9a, 0xb4, 0x48, 0x95, 0x35, 0xd3, 0x4f, 0x9c
clear_zero  dd 0.0, 0.0, 0.0, 0.0
f_one       dd 1.0
f_two       dd 2.0
f_design_w  dd 1920.0
f_thousand  dd 1000.0
s_ntdll     db "ntdll.dll", 0
s_winever   db "wine_get_version", 0
s_viawine   db "  (WINE ", 0
f_sinp      dd 0.81915204
f_cosp      dd 0.57357644
vb_stride   dd 32
vb_offset   dd 0
g_ss        dd 2                    ; supersample factor: 2, or 1 on slow GPUs (set by main.asm)

sem_pos     db "POSITION", 0
sem_nrm     db "NORMAL", 0
sem_mat     db "MAT", 0
sem_face    db "FACE", 0
sem_uv      db "TEXCOORD", 0
sem_col     db "COLOR", 0
ui_stride   dd UI_VSIZE
align 8
layout_desc:
    dq sem_pos
    dd 0, 6, 0, 0, 0, 0                 ; R32G32B32_FLOAT @0
    dq sem_nrm
    dd 0, 6, 0, 12, 0, 0
    dq sem_mat
    dd 0, 42, 0, 24, 0, 0               ; R32_UINT
    dq sem_face
    dd 0, 42, 0, 28, 0, 0
ui_layout_desc:
    dq sem_pos
    dd 0, 16, 0, 0, 0, 0                ; R32G32_FLOAT
    dq sem_uv
    dd 0, 16, 0, 8, 0, 0
    dq sem_col
    dd 0, 28, 0, 16, 0, 0               ; R8G8B8A8_UNORM

src_name    db "kincore.hlsl", 0
t_vs        db "vs_5_0", 0
t_ps        db "ps_5_0", 0
e_vs_scene  db "vs_scene", 0
e_ps_scene  db "ps_scene", 0
e_vs_shadow db "vs_shadow", 0
e_ps_shadow db "ps_shadow", 0
e_vs_full   db "vs_full", 0
e_ps_comp   db "ps_comp", 0
e_ps_down   db "ps_down", 0
e_vs_ui     db "vs_ui", 0
e_ps_ui     db "ps_ui", 0

log_name    db "kincore_log.txt", 0
m_title     db "KINCORE", 0
m_device    db "D3D11CreateDeviceAndSwapChain failed", 0
m_backbuf   db "GetBuffer / back buffer RTV failed", 0
m_texture   db "CreateTexture2D failed", 0
m_view      db "Create view failed", 0
m_buffer    db "CreateBuffer failed", 0
m_shader    db "Shader compile failed", 0
m_create_sh db "CreateShader failed", 0
m_layout    db "CreateInputLayout failed", 0
m_raster    db "CreateRasterizerState failed", 0
m_map       db "Map failed", 0
m_ok        db "renderer ready", 0
hexdigits   db "0123456789ABCDEF"

section .bss
alignb 8
hwnd        resq 1
pDev        resq 1
pCtx        resq 1
pSwap       resq 1
rtvBB       resq 1
pBBTex      resq 1                  ; back buffer texture (kept for screenshots)
; [tex, rtv, srv] triples
tgtColor    resq 3
tgtId       resq 3
tgtShadow   resq 3
tgtComp     resq 3
texDepth    resq 1
dsv         resq 1
rtvPair     resq 2                      ; color, id (MRT)
srvTriple   resq 3                      ; color, id, shadow
nullSrv     resq 3
vb          resq 1
layout      resq 1
cbs         resq 2                      ; frame, object
vsScene     resq 1
psScene     resq 1
vsShadow    resq 1
psShadow    resq 1
vsFull      resq 1
psComp      resq 1
psDown      resq 1
rsState     resq 1
uiVB        resq 1
uiLayout    resq 1
vsUI        resq 1
psUI        resq 1
fontTex     resq 1
fontSrv     resq 1
sampler     resq 1
blendAlpha  resq 1
sampdesc    resb 56
QSLOTS      equ 4
NTS         equ 6
q_dj        resq QSLOTS
q_ts        resq QSLOTS*NTS
qdesc       resd 2
qframe      resd 1
dj_data     resq 2
ts_data     resq NTS
g_adapter   resb 132
adesc       resb 320
draws       resd 1
tris        resd 1
blenddesc   resb 264
blob        resq 1
errblob     resq 1
mapped      resq 2
tmpq        resq 2
meshTab     resq 1
W           resd 1
H           resd 1
tdesc       resb 48
bdesc       resb 24
initdata    resb 16
scd         resb 72
rdesc       resb 40
vpSS        resd 6
vpOut       resd 6
logbuf      resb 64

section .text

; ---------------------------------------------------------------- logging
; log_line(rcx = zero-terminated text): append a line to kincore_log.txt
log_line:
    PROLOGUE
    mov rbx, rcx
    call con_print                      ; mirror into the in-game console
    lea rcx, [log_name]
    mov edx, 4                          ; FILE_APPEND_DATA
    mov r8d, 3                          ; share read|write
    xor r9d, r9d
    mov qword [rsp+32], 4               ; OPEN_ALWAYS
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call CreateFileA
    cmp rax, -1
    je .out
    mov rsi, rax
    mov rcx, rbx
    call lstrlenA
    mov rcx, rsi
    mov rdx, rbx
    mov r8d, eax
    lea r9, [tmpq]
    mov qword [rsp+32], 0
    call WriteFile
    mov byte [logbuf], 13
    mov byte [logbuf+1], 10
    mov rcx, rsi
    lea rdx, [logbuf]
    mov r8d, 2
    lea r9, [tmpq]
    mov qword [rsp+32], 0
    call WriteFile
    mov rcx, rsi
    call CloseHandle
.out:
    EPILOGUE

; fatal_hr(rcx = message, edx = HRESULT): log, show, exit
fatal_hr:
    PROLOGUE
    mov rbx, rcx
    mov esi, edx
    call log_line
    ; format "hr=0xXXXXXXXX"
    lea rdi, [logbuf]
    mov dword [rdi], '  hr'
    mov word [rdi+4], '=0'
    mov byte [rdi+6], 'x'
    mov ecx, 8
    lea r8, [hexdigits]
.hex:
    rol esi, 4
    mov eax, esi
    and eax, 15
    mov al, [r8+rax]
    mov [rdi+7], al
    inc rdi
    dec ecx
    jnz .hex
    mov byte [rdi+7], 0
    lea rcx, [logbuf]
    call log_line
    mov rcx, [hwnd]
    mov rdx, rbx
    lea r8, [m_title]
    mov r9d, 0x10                       ; MB_ICONERROR
    call MessageBoxA
    mov ecx, 1
    call ExitProcess

; ---------------------------------------------------------------- helpers
; make_target(ecx = w, edx = h, r8d = format, r9 = &triple[tex, rtv, srv])
make_target:
    PROLOGUE
    mov r12, r9
    lea rdi, [tdesc]
    mov [rdi], ecx
    mov [rdi+4], edx
    mov dword [rdi+8], 1
    mov dword [rdi+12], 1
    mov [rdi+16], r8d
    mov dword [rdi+20], 1
    mov dword [rdi+24], 0
    mov dword [rdi+28], 0               ; D3D11_USAGE_DEFAULT
    mov dword [rdi+32], 0x28            ; RENDER_TARGET | SHADER_RESOURCE
    mov dword [rdi+36], 0
    mov dword [rdi+40], 0
    mov rcx, [pDev]
    mov rdx, rdi
    xor r8d, r8d
    mov r9, r12
    VCALL DEV_CreateTexture2D
    CHECK m_texture
    mov rcx, [pDev]
    mov rdx, [r12]
    xor r8d, r8d
    lea r9, [r12+8]
    VCALL DEV_CreateRenderTargetView
    CHECK m_view
    mov rcx, [pDev]
    mov rdx, [r12]
    xor r8d, r8d
    lea r9, [r12+16]
    VCALL DEV_CreateShaderResourceView
    CHECK m_view
    EPILOGUE

; compile(rcx = entry, rdx = target) -> rax = ID3DBlob*
compile:
    PROLOGUE
    mov rbx, rcx
    mov rsi, rdx
    mov qword [errblob], 0
    lea rcx, [hlsl_src]
    mov rdx, [hlsl_len]
    lea r8, [src_name]
    xor r9d, r9d
    mov qword [rsp+32], 0
    mov [rsp+40], rbx
    mov [rsp+48], rsi
    mov qword [rsp+56], 0x8000          ; D3DCOMPILE_OPTIMIZATION_LEVEL3
    mov qword [rsp+64], 0
    lea rax, [blob]
    mov [rsp+72], rax
    lea rax, [errblob]
    mov [rsp+80], rax
    call D3DCompile
    test eax, eax
    jns .ok
    mov edi, eax
    mov rcx, rbx
    call log_line
    mov rcx, [errblob]
    test rcx, rcx
    jz .fail
    VCALL BLOB_GetBufferPointer
    mov rcx, rax
    call log_line
.fail:
    mov edx, edi
    lea rcx, [m_shader]
    call fatal_hr
.ok:
    mov rax, [blob]
    EPILOGUE

; blob_ptr_size(rcx = blob) -> rax = ptr, rdx = size
blob_ptr_size:
    PROLOGUE
    mov rbx, rcx
    VCALL BLOB_GetBufferPointer
    mov rsi, rax
    mov rcx, rbx
    VCALL BLOB_GetBufferSize
    mov rdx, rax
    mov rax, rsi
    EPILOGUE

; make_vs(rcx = entry, rdx = &out) -> rax = blob (caller releases)
make_vs:
    PROLOGUE
    mov r12, rdx
    lea rdx, [t_vs]
    call compile
    mov rbx, rax
    mov rcx, rax
    call blob_ptr_size
    mov rcx, [pDev]
    mov r8, rdx
    mov rdx, rax
    xor r9d, r9d
    mov [rsp+32], r12
    VCALL DEV_CreateVertexShader
    CHECK m_create_sh
    mov rax, rbx
    EPILOGUE

; make_ps(rcx = entry, rdx = &out)
make_ps:
    PROLOGUE
    mov r12, rdx
    lea rdx, [t_ps]
    call compile
    mov rbx, rax
    mov rcx, rax
    call blob_ptr_size
    mov rcx, [pDev]
    mov r8, rdx
    mov rdx, rax
    xor r9d, r9d
    mov [rsp+32], r12
    VCALL DEV_CreatePixelShader
    CHECK m_create_sh
    mov rcx, rbx
    VCALL UNK_Release
    EPILOGUE

; make_cb(rcx = &out): 64-byte dynamic constant buffer
make_cb:
    PROLOGUE
    mov rbx, rcx
    lea rdi, [bdesc]
    mov dword [rdi], 64
    mov dword [rdi+4], 2                ; DYNAMIC
    mov dword [rdi+8], 4                ; CONSTANT_BUFFER
    mov dword [rdi+12], 0x10000         ; CPU_ACCESS_WRITE
    mov dword [rdi+16], 0
    mov dword [rdi+20], 0
    mov rcx, [pDev]
    mov rdx, rdi
    xor r8d, r8d
    mov r9, rbx
    VCALL DEV_CreateBuffer
    CHECK m_buffer
    EPILOGUE

; set_viewport(rcx = &vp[6], edx = w, r8d = h)
set_viewport:
    xorps xmm0, xmm0
    movss [rcx], xmm0
    movss [rcx+4], xmm0
    cvtsi2ss xmm0, edx
    movss [rcx+8], xmm0
    cvtsi2ss xmm0, r8d
    movss [rcx+12], xmm0
    xorps xmm0, xmm0
    movss [rcx+16], xmm0
    movss xmm0, [f_one]
    movss [rcx+20], xmm0
    ret

; ---------------------------------------------------------------- init
; gfx_init(rcx = hwnd, edx = width, r8d = height)
gfx_init:
    PROLOGUE
    mov [hwnd], rcx
    mov [W], edx
    mov [H], r8d

    lea rdi, [scd]
    mov eax, [W]
    mov [rdi], eax
    mov eax, [H]
    mov [rdi+4], eax
    mov dword [rdi+8], 60
    mov dword [rdi+12], 1
    mov dword [rdi+16], FMT_RGBA8
    mov dword [rdi+28], 1               ; SampleDesc.Count
    mov dword [rdi+36], 0x20            ; RENDER_TARGET_OUTPUT
    mov dword [rdi+40], 1
    mov rax, [hwnd]
    mov [rdi+48], rax
    mov dword [rdi+56], 1               ; windowed
    mov dword [rdi+60], 0               ; DXGI_SWAP_EFFECT_DISCARD

    mov ebx, 1                          ; D3D_DRIVER_TYPE_HARDWARE, then WARP
.try:
    xor ecx, ecx
    mov edx, ebx
    xor r8d, r8d
    xor r9d, r9d
    mov qword [rsp+32], 0
    mov qword [rsp+40], 0
    mov qword [rsp+48], 7               ; D3D11_SDK_VERSION
    lea rax, [scd]
    mov [rsp+56], rax
    lea rax, [pSwap]
    mov [rsp+64], rax
    lea rax, [pDev]
    mov [rsp+72], rax
    mov qword [rsp+80], 0
    lea rax, [pCtx]
    mov [rsp+88], rax
    call D3D11CreateDeviceAndSwapChain
    test eax, eax
    jns .have_device
    cmp ebx, 5
    je .no_device
    mov ebx, 5                          ; D3D_DRIVER_TYPE_WARP
    jmp .try
.no_device:
    CHECK m_device
.have_device:

    ; back buffer
    mov rcx, [pSwap]
    xor edx, edx
    lea r8, [IID_ID3D11Texture2D]
    lea r9, [tmpq]
    VCALL SC_GetBuffer
    CHECK m_backbuf
    mov rcx, [pDev]
    mov rdx, [tmpq]
    xor r8d, r8d
    lea r9, [rtvBB]
    VCALL DEV_CreateRenderTargetView
    CHECK m_backbuf
    mov rax, [tmpq]
    mov [pBBTex], rax

    ; supersampled targets
    mov esi, [W]
    shl esi, 1
    mov edi, [H]
    shl edi, 1
    mov ecx, esi
    mov edx, edi
    mov r8d, FMT_RGBA8
    lea r9, [tgtColor]
    call make_target
    mov ecx, esi
    mov edx, edi
    mov r8d, FMT_RGBA32F
    lea r9, [tgtId]
    call make_target
    mov ecx, esi
    mov edx, edi
    mov r8d, FMT_R8
    lea r9, [tgtShadow]
    call make_target
    mov ecx, esi
    mov edx, edi
    mov r8d, FMT_RGBA8
    lea r9, [tgtComp]
    call make_target

    mov rax, [tgtColor+8]
    mov [rtvPair], rax
    mov rax, [tgtId+8]
    mov [rtvPair+8], rax
    mov rax, [tgtColor+16]
    mov [srvTriple], rax
    mov rax, [tgtId+16]
    mov [srvTriple+8], rax
    mov rax, [tgtShadow+16]
    mov [srvTriple+16], rax

    ; depth buffer
    lea rbx, [tdesc]
    mov [rbx], esi
    mov [rbx+4], edi
    mov dword [rbx+16], FMT_D32F
    mov dword [rbx+32], 0x40            ; DEPTH_STENCIL
    mov rcx, [pDev]
    mov rdx, rbx
    xor r8d, r8d
    lea r9, [texDepth]
    VCALL DEV_CreateTexture2D
    CHECK m_texture
    mov rcx, [pDev]
    mov rdx, [texDepth]
    xor r8d, r8d
    lea r9, [dsv]
    VCALL DEV_CreateDepthStencilView
    CHECK m_view

    lea rcx, [vpSS]
    mov edx, esi
    mov r8d, edi
    call set_viewport
    lea rcx, [vpOut]
    mov edx, [W]
    mov r8d, [H]
    call set_viewport

    ; mesh vertex buffer (immutable, straight from the baked blob)
    lea rbx, [asset_blob]
    mov eax, [rbx+KM_MESHOFF]
    lea rax, [rbx+rax]
    mov [meshTab], rax
    lea rdi, [bdesc]
    mov eax, [rbx+KM_VERTS]
    shl eax, 5
    mov [rdi], eax
    mov dword [rdi+4], 1                ; IMMUTABLE
    mov dword [rdi+8], 1                ; VERTEX_BUFFER
    mov dword [rdi+12], 0
    mov dword [rdi+16], 0
    mov dword [rdi+20], 0
    mov eax, [rbx+KM_VERTOFF]
    lea rax, [rbx+rax]
    mov [initdata], rax
    mov qword [initdata+8], 0
    mov rcx, [pDev]
    mov rdx, rdi
    lea r8, [initdata]
    lea r9, [vb]
    VCALL DEV_CreateBuffer
    CHECK m_buffer

    lea rcx, [cbs]
    call make_cb
    lea rcx, [cbs+8]
    call make_cb

    ; shaders
    lea rcx, [e_vs_scene]
    lea rdx, [vsScene]
    call make_vs
    mov rbx, rax                        ; keep scene VS bytecode for the input layout
    mov rcx, rax
    call blob_ptr_size
    mov rcx, [pDev]
    lea r8, [layout]
    mov [rsp+40], r8
    mov [rsp+32], rdx
    mov r9, rax
    lea rdx, [layout_desc]
    mov r8d, 4
    VCALL DEV_CreateInputLayout
    CHECK m_layout
    mov rcx, rbx
    VCALL UNK_Release

    lea rcx, [e_vs_shadow]
    lea rdx, [vsShadow]
    call make_vs
    mov rcx, rax
    VCALL UNK_Release
    lea rcx, [e_vs_full]
    lea rdx, [vsFull]
    call make_vs
    mov rcx, rax
    VCALL UNK_Release
    lea rcx, [e_ps_scene]
    lea rdx, [psScene]
    call make_ps
    lea rcx, [e_ps_shadow]
    lea rdx, [psShadow]
    call make_ps
    lea rcx, [e_ps_comp]
    lea rdx, [psComp]
    call make_ps
    lea rcx, [e_ps_down]
    lea rdx, [psDown]
    call make_ps

    ; rasterizer: solid, no culling (faces are drawn from both sides like the spec)
    lea rdi, [rdesc]
    mov dword [rdi], 3                  ; FILL_SOLID
    mov dword [rdi+4], 1                ; CULL_NONE
    mov dword [rdi+24], 0               ; DepthClipEnable off: ortho range is generous
    mov rcx, [pDev]
    mov rdx, rdi
    lea r8, [rsState]
    VCALL DEV_CreateRasterizerState
    CHECK m_raster

    call init_ui
    call init_perf
    lea rcx, [m_ok]
    call log_line
    EPILOGUE

; ---------------------------------------------------------------- HUD resources
init_ui:
    PROLOGUE
    ; dynamic vertex buffer
    lea rdi, [bdesc]
    mov dword [rdi], UI_VSIZE*UI_MAXV
    mov dword [rdi+4], 2                ; DYNAMIC
    mov dword [rdi+8], 1                ; VERTEX_BUFFER
    mov dword [rdi+12], 0x10000
    mov dword [rdi+16], 0
    mov dword [rdi+20], 0
    mov rcx, [pDev]
    mov rdx, rdi
    xor r8d, r8d
    lea r9, [uiVB]
    VCALL DEV_CreateBuffer
    CHECK m_buffer

    ; shaders + layout
    lea rcx, [e_vs_ui]
    lea rdx, [vsUI]
    call make_vs
    mov rbx, rax
    mov rcx, rax
    call blob_ptr_size
    mov rcx, [pDev]
    lea r8, [uiLayout]
    mov [rsp+40], r8
    mov [rsp+32], rdx
    mov r9, rax
    lea rdx, [ui_layout_desc]
    mov r8d, 3
    VCALL DEV_CreateInputLayout
    CHECK m_layout
    mov rcx, rbx
    VCALL UNK_Release
    lea rcx, [e_ps_ui]
    lea rdx, [psUI]
    call make_ps

    ; font atlas texture (R8, immutable, straight from the baked blob)
    lea rbx, [font_blob]
    lea rdi, [tdesc]
    movzx eax, word [rbx+4]             ; cellW
    movzx ecx, word [rbx+8]             ; cols
    imul eax, ecx
    mov [rdi], eax
    mov esi, eax                        ; row pitch
    movzx eax, word [rbx+6]             ; cellH
    movzx ecx, word [rbx+10]            ; rows
    imul eax, ecx
    mov [rdi+4], eax
    mov dword [rdi+8], 1
    mov dword [rdi+12], 1
    mov dword [rdi+16], FMT_R8
    mov dword [rdi+20], 1
    mov dword [rdi+24], 0
    mov dword [rdi+28], 1               ; IMMUTABLE
    mov dword [rdi+32], 0x8             ; SHADER_RESOURCE
    mov dword [rdi+36], 0
    mov dword [rdi+40], 0
    lea rax, [rbx+112]
    mov [initdata], rax
    mov [initdata+8], esi
    mov dword [initdata+12], 0
    mov rcx, [pDev]
    mov rdx, rdi
    lea r8, [initdata]
    lea r9, [fontTex]
    VCALL DEV_CreateTexture2D
    CHECK m_texture
    mov rcx, [pDev]
    mov rdx, [fontTex]
    xor r8d, r8d
    lea r9, [fontSrv]
    VCALL DEV_CreateShaderResourceView
    CHECK m_view

    ; linear clamp sampler
    lea rdi, [sampdesc]
    mov dword [rdi], 0x15               ; MIN_MAG_MIP_LINEAR
    mov dword [rdi+4], 3                ; CLAMP
    mov dword [rdi+8], 3
    mov dword [rdi+12], 3
    mov dword [rdi+16], 0
    mov dword [rdi+20], 1               ; MaxAnisotropy
    mov dword [rdi+24], 1               ; NEVER
    mov dword [rdi+44], 0               ; MinLOD
    mov dword [rdi+48], 0x7f7fffff      ; MaxLOD = FLT_MAX
    mov rcx, [pDev]
    mov rdx, rdi
    lea r8, [sampler]
    VCALL DEV_CreateSamplerState
    CHECK m_raster

    ; straight alpha blending for the HUD
    lea rdi, [blenddesc]
    mov dword [rdi+8], 1                ; BlendEnable
    mov dword [rdi+12], 5               ; SRC_ALPHA
    mov dword [rdi+16], 6               ; INV_SRC_ALPHA
    mov dword [rdi+20], 1               ; ADD
    mov dword [rdi+24], 2               ; ONE
    mov dword [rdi+28], 6               ; INV_SRC_ALPHA
    mov dword [rdi+32], 1               ; ADD
    mov byte [rdi+36], 0x0f
    lea rsi, [rdi+8]                    ; replicate RT0 into RT1..7 so every entry is valid
    lea rdi, [rdi+40]
    mov ecx, 32*7
    rep movsb
    lea rdi, [blenddesc]
    mov rcx, [pDev]
    mov rdx, rdi
    lea r8, [blendAlpha]
    VCALL DEV_CreateBlendState
    CHECK m_raster
    EPILOGUE

; GPU timestamp queries (ring of QSLOTS frames) + the adapter's name
init_perf:
    PROLOGUE
    xor esi, esi
.q:
    mov dword [qdesc], 1                ; TIMESTAMP_DISJOINT
    mov dword [qdesc+4], 0
    mov rcx, [pDev]
    lea rdx, [qdesc]
    lea r8, [q_dj]
    lea r8, [r8+rsi*8]
    VCALL DEV_CreateQuery
    CHECK m_raster
    xor edi, edi
.t:
    mov dword [qdesc], 0                ; TIMESTAMP
    imul eax, esi, NTS
    add eax, edi
    lea r8, [q_ts]
    lea r8, [r8+rax*8]
    mov rcx, [pDev]
    lea rdx, [qdesc]
    VCALL DEV_CreateQuery
    CHECK m_raster
    inc edi
    cmp edi, NTS
    jb .t
    inc esi
    cmp esi, QSLOTS
    jb .q
    ; adapter description (UTF-16 -> ASCII)
    mov rcx, [pDev]
    lea rdx, [IID_IDXGIDevice]
    lea r8, [tmpq]
    VCALL 0                             ; QueryInterface
    test eax, eax
    js .out
    mov rcx, [tmpq]
    lea rdx, [tmpq+8]
    VCALL 7                             ; IDXGIDevice::GetAdapter
    mov rbx, rax
    mov rcx, [tmpq]
    VCALL UNK_Release
    test ebx, ebx
    js .out
    mov rcx, [tmpq+8]
    lea rdx, [adesc]
    VCALL 8                             ; IDXGIAdapter::GetDesc
    mov rcx, [tmpq+8]
    VCALL UNK_Release
    lea rsi, [adesc]
    lea rdi, [g_adapter]
    mov ecx, 80
.c:
    movzx eax, word [rsi]
    test eax, eax
    jz .end
    cmp eax, 127
    jb .ok
    mov eax, '?'
.ok:
    mov [rdi], al
    inc rdi
    add rsi, 2
    dec ecx
    jnz .c
.end:
    mov byte [rdi], 0
    ; under Wine the adapter name is Wine's guess, so say we are on Wine
    mov rbx, rdi
    lea rcx, [s_ntdll]
    call GetModuleHandleA
    test rax, rax
    jz .named
    mov rcx, rax
    lea rdx, [s_winever]
    call GetProcAddress
    test rax, rax
    jz .named
    call rax                            ; -> version string
    mov rsi, rax
    mov rdi, rbx
    lea rdx, [s_viawine]
.w1:
    mov al, [rdx]
    test al, al
    jz .w2
    mov [rdi], al
    inc rdi
    inc rdx
    jmp .w1
.w2:
    mov ecx, 24
.w3:
    mov al, [rsi]
    test al, al
    jz .w4
    mov [rdi], al
    inc rdi
    inc rsi
    dec ecx
    jnz .w3
.w4:
    mov word [rdi], ')'
.named:
    lea rcx, [g_adapter]
    call log_line
.out:
    EPILOGUE

; ts_mark(ecx = index): end-timestamp query edi of the current slot
ts_mark:
    PROLOGUE
    mov eax, [qframe]
    and eax, QSLOTS-1
    imul eax, eax, NTS
    add eax, ecx
    lea rdx, [q_ts]
    mov rdx, [rdx+rax*8]
    mov rcx, [pCtx]
    VCALL CTX_End
    EPILOGUE

; read back the oldest slot: writes GPU ms per pass into g_perf+28.. (if ready)
ts_read:
    PROLOGUE
    mov esi, [qframe]
    sub esi, QSLOTS-1
    js .out
    and esi, QSLOTS-1
    mov rcx, [pCtx]
    lea rdx, [q_dj]
    mov rdx, [rdx+rsi*8]
    lea r8, [dj_data]
    mov r9d, 16
    mov qword [rsp+32], 0
    VCALL CTX_GetData
    test eax, eax
    jnz .out                            ; S_FALSE: not ready yet
    cmp dword [dj_data+8], 0
    jne .out                            ; disjoint: timings unreliable
    xor edi, edi
.r:
    imul eax, esi, NTS
    add eax, edi
    lea rdx, [q_ts]
    mov rdx, [rdx+rax*8]
    lea r8, [ts_data]
    lea r8, [r8+rdi*8]
    mov rcx, [pCtx]
    mov r9d, 8
    mov qword [rsp+32], 0
    VCALL CTX_GetData
    test eax, eax
    jnz .out
    inc edi
    cmp edi, NTS
    jb .r
    ; ms = delta / freq * 1000, five passes + total
    cvtsi2sd xmm2, qword [dj_data]
    lea rbx, [g_perf]
    xor edi, edi
.p:
    lea rcx, [ts_data]
    mov rax, [rcx+rdi*8+8]
    sub rax, [rcx+rdi*8]
    cvtsi2sd xmm0, rax
    divsd xmm0, xmm2
    cvtsd2ss xmm0, xmm0
    mulss xmm0, [f_thousand]
    movss [rbx+28+rdi*4], xmm0
    inc edi
    cmp edi, NTS-1
    jb .p
    mov rax, [ts_data+(NTS-1)*8]
    sub rax, [ts_data]
    cvtsi2sd xmm0, rax
    divsd xmm0, xmm2
    cvtsd2ss xmm0, xmm0
    mulss xmm0, [f_thousand]
    movss [rbx+48], xmm0
.out:
    EPILOGUE

; draw_ui: upload this frame's HUD quads and draw them over the back buffer
draw_ui:
    PROLOGUE
    mov ebx, [ui_count]
    test ebx, ebx
    jz .out
    cmp ebx, UI_MAXV
    jbe .n_ok
    mov ebx, UI_MAXV
.n_ok:
    mov rcx, [uiVB]
    call map_cb
    mov rdi, rax
    lea rsi, [ui_verts]
    imul ecx, ebx, UI_VSIZE
    rep movsb
    mov rcx, [uiVB]
    call unmap_cb

    mov rcx, [pCtx]
    mov rdx, [uiLayout]
    VCALL CTX_IASetInputLayout
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 1
    lea r9, [uiVB]
    lea rax, [ui_stride]
    mov [rsp+32], rax
    lea rax, [vb_offset]
    mov [rsp+40], rax
    VCALL CTX_IASetVertexBuffers
    mov rcx, [pCtx]
    mov rdx, [vsUI]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_VSSetShader
    mov rcx, [pCtx]
    mov rdx, [psUI]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_PSSetShader
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 1
    lea r9, [fontSrv]
    VCALL CTX_PSSetShaderResources
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 1
    lea r9, [sampler]
    VCALL CTX_PSSetSamplers
    mov rcx, [pCtx]
    mov rdx, [blendAlpha]
    xor r8d, r8d
    mov r9d, 0xffffffff
    VCALL CTX_OMSetBlendState
    mov rcx, [pCtx]
    mov edx, ebx
    xor r8d, r8d
    VCALL CTX_Draw
    mov rcx, [pCtx]
    xor edx, edx
    xor r8d, r8d
    mov r9d, 0xffffffff
    VCALL CTX_OMSetBlendState
.out:
    EPILOGUE

; ---------------------------------------------------------------- frame
; map_cb(rcx = buffer) -> rax = pData
map_cb:
    PROLOGUE
    mov rbx, rcx
    mov rcx, [pCtx]
    mov rdx, rbx
    xor r8d, r8d
    mov r9d, 4                          ; WRITE_DISCARD
    mov qword [rsp+32], 0
    lea rax, [mapped]
    mov [rsp+40], rax
    VCALL CTX_Map
    CHECK m_map
    mov rax, [mapped]
    EPILOGUE

unmap_cb:
    PROLOGUE
    mov rdx, rcx
    mov rcx, [pCtx]
    xor r8d, r8d
    VCALL CTX_Unmap
    EPILOGUE

; draw_instances(ecx = 1 for the shadow pass)
draw_instances:
    PROLOGUE
    mov r12d, ecx
    lea rbx, [g_inst]
    xor esi, esi
.loop:
    cmp esi, [g_ninst]
    jge .done
    mov eax, [rbx+INST_FLAGS]
    test eax, FLAG_HIDDEN
    jnz .next
    test r12d, r12d
    jz .draw
    test eax, FLAG_NOSHADOW
    jnz .next
.draw:
    mov rcx, [cbs+8]
    call map_cb
    mov rdi, rax
    mov eax, [rbx+INST_X]
    mov [rdi], eax
    mov eax, [rbx+INST_Y]
    mov [rdi+4], eax
    mov eax, [rbx+INST_Z]
    mov [rdi+8], eax
    fld dword [rbx+INST_YAW]
    fsincos                             ; st0 = cos, st1 = sin
    fstp dword [rdi+12]
    fstp dword [rdi+16]
    mov eax, [rbx+INST_SCALE]
    mov [rdi+20], eax
    mov eax, [rbx+INST_TEAM]
    mov [rdi+24], eax
    lea eax, [esi+1]
    mov [rdi+28], eax                   ; object id (0 = ground)
    mov eax, [rbx+INST_FLAGS]
    mov [rdi+32], eax
    mov rcx, [cbs+8]
    call unmap_cb

    mov eax, [rbx+INST_MESH]
    mov rdx, [meshTab]
    lea rdx, [rdx+rax*8]
    mov r8d, [rdx]                      ; first vertex
    mov edx, [rdx+4]                    ; vertex count
    inc dword [draws]
    mov eax, edx
    xor edx, edx
    mov ecx, 3
    div ecx
    add [tris], eax
    mov rdx, [meshTab]
    mov eax, [rbx+INST_MESH]
    lea rdx, [rdx+rax*8]
    mov r8d, [rdx]
    mov edx, [rdx+4]
    mov rcx, [pCtx]
    VCALL CTX_Draw
.next:
    add rbx, INST_SIZE
    inc esi
    jmp .loop
.done:
    EPILOGUE

gfx_render:
    PROLOGUE
    mov dword [draws], 0
    mov dword [tris], 0
    mov eax, [qframe]
    and eax, QSLOTS-1
    lea rdx, [q_dj]
    mov rdx, [rdx+rax*8]
    mov rcx, [pCtx]
    VCALL CTX_Begin
    xor ecx, ecx
    call ts_mark
    ; ---- per-frame constants
    mov rcx, [cbs]
    call map_cb
    mov rdi, rax
    mov eax, [g_cam]
    mov [rdi], eax
    mov eax, [g_cam+4]
    mov [rdi+4], eax
    mov eax, [g_cam+8]
    mov [rdi+8], eax
    cvtsi2ss xmm5, dword [g_ss]
    movss xmm0, [g_so]
    mulss xmm0, [f_two]
    cvtsi2ss xmm1, dword [W]
    divss xmm0, xmm1
    movss [rdi+12], xmm0                ; sx
    movss xmm0, [g_so]
    mulss xmm0, [f_two]
    cvtsi2ss xmm1, dword [H]
    divss xmm0, xmm1
    movss [rdi+16], xmm0                ; sy
    mov eax, [f_sinp]
    mov [rdi+20], eax
    mov eax, [f_cosp]
    mov [rdi+24], eax
    cvtsi2ss xmm0, dword [W]
    mulss xmm0, xmm5
    divss xmm0, [f_design_w]
    movss [rdi+28], xmm0                ; unit
    mov eax, [W]
    imul eax, [g_ss]
    cvtsi2ss xmm0, eax
    movss [rdi+32], xmm0
    mov eax, [H]
    imul eax, [g_ss]
    cvtsi2ss xmm0, eax
    movss [rdi+36], xmm0                ; ssSize
    movss xmm0, [g_so]
    mulss xmm0, xmm5
    movss [rdi+40], xmm0                ; sc
    mov eax, [g_time]
    mov [rdi+44], eax
    cvtsi2ss xmm0, dword [W]
    movss [rdi+48], xmm0
    cvtsi2ss xmm0, dword [H]
    movss [rdi+52], xmm0                ; outSize
    movss [rdi+56], xmm5                ; ssf
    mov dword [rdi+60], 0
    mov rcx, [cbs]
    call unmap_cb
    lea rcx, [vpSS]
    mov edx, [W]
    imul edx, [g_ss]
    mov r8d, [H]
    imul r8d, [g_ss]
    call set_viewport

    ; ---- shared state
    mov rcx, [pCtx]
    mov rdx, [layout]
    VCALL CTX_IASetInputLayout
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 1
    lea r9, [vb]
    lea rax, [vb_stride]
    mov [rsp+32], rax
    lea rax, [vb_offset]
    mov [rsp+40], rax
    VCALL CTX_IASetVertexBuffers
    mov rcx, [pCtx]
    mov edx, 4                          ; TRIANGLELIST
    VCALL CTX_IASetPrimitiveTopology
    mov rcx, [pCtx]
    mov rdx, [rsState]
    VCALL CTX_RSSetState
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 2
    lea r9, [cbs]
    VCALL CTX_VSSetConstantBuffers
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 2
    lea r9, [cbs]
    VCALL CTX_PSSetConstantBuffers
    mov rcx, [pCtx]
    mov edx, 1
    lea r8, [vpSS]
    VCALL CTX_RSSetViewports

    ; ---- pass 1: hard shadows projected along the key light onto the deck
    mov rcx, [pCtx]
    mov edx, 1
    lea r8, [tgtShadow+8]
    xor r9d, r9d
    VCALL CTX_OMSetRenderTargets
    mov rcx, [pCtx]
    mov rdx, [tgtShadow+8]
    lea r8, [clear_zero]
    VCALL CTX_ClearRenderTargetView
    mov rcx, [pCtx]
    mov rdx, [vsShadow]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_VSSetShader
    mov rcx, [pCtx]
    mov rdx, [psShadow]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_PSSetShader
    mov ecx, 1
    call draw_instances
    mov ecx, 1
    call ts_mark

    ; ---- pass 2: flat-shaded geometry + ids
    mov rcx, [pCtx]
    mov edx, 2
    lea r8, [rtvPair]
    mov r9, [dsv]
    VCALL CTX_OMSetRenderTargets
    mov rcx, [pCtx]
    mov rdx, [rtvPair]
    lea r8, [clear_zero]
    VCALL CTX_ClearRenderTargetView
    mov rcx, [pCtx]
    mov rdx, [rtvPair+8]
    lea r8, [clear_zero]
    VCALL CTX_ClearRenderTargetView
    mov rcx, [pCtx]
    mov rdx, [dsv]
    mov r8d, 1                          ; CLEAR_DEPTH
    movss xmm3, [f_one]
    mov qword [rsp+32], 0
    VCALL CTX_ClearDepthStencilView
    mov rcx, [pCtx]
    mov rdx, [vsScene]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_VSSetShader
    mov rcx, [pCtx]
    mov rdx, [psScene]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_PSSetShader
    xor ecx, ecx
    call draw_instances
    mov ecx, 2
    call ts_mark

    ; ---- pass 3: ground + ink outline + rim light + creases
    mov rcx, [pCtx]
    mov edx, 1
    lea r8, [tgtComp+8]
    xor r9d, r9d
    VCALL CTX_OMSetRenderTargets
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 3
    lea r9, [srvTriple]
    VCALL CTX_PSSetShaderResources
    mov rcx, [pCtx]
    xor edx, edx
    VCALL CTX_IASetInputLayout
    mov rcx, [pCtx]
    mov rdx, [vsFull]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_VSSetShader
    mov rcx, [pCtx]
    mov rdx, [psComp]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_PSSetShader
    mov rcx, [pCtx]
    mov edx, 3
    xor r8d, r8d
    VCALL CTX_Draw
    mov ecx, 3
    call ts_mark

    ; ---- pass 4: 2x2 downsample to the back buffer
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 3
    lea r9, [nullSrv]
    VCALL CTX_PSSetShaderResources
    mov rcx, [pCtx]
    mov edx, 1
    lea r8, [rtvBB]
    xor r9d, r9d
    VCALL CTX_OMSetRenderTargets
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 1
    lea r9, [tgtComp+16]
    VCALL CTX_PSSetShaderResources
    mov rcx, [pCtx]
    mov edx, 1
    lea r8, [vpOut]
    VCALL CTX_RSSetViewports
    mov rcx, [pCtx]
    mov rdx, [psDown]
    xor r8d, r8d
    xor r9d, r9d
    VCALL CTX_PSSetShader
    mov rcx, [pCtx]
    mov edx, 3
    xor r8d, r8d
    VCALL CTX_Draw
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 3
    lea r9, [nullSrv]
    VCALL CTX_PSSetShaderResources

    mov ecx, 4
    call ts_mark
    ; ---- pass 5: HUD
    call draw_ui
    mov ecx, 5
    call ts_mark
    mov eax, [qframe]
    and eax, QSLOTS-1
    lea rdx, [q_dj]
    mov rdx, [rdx+rax*8]
    mov rcx, [pCtx]
    VCALL CTX_End
    call ts_read
    inc dword [qframe]
    mov eax, [draws]
    mov [g_perf+52], eax
    mov eax, [tris]
    mov [g_perf+56], eax
    mov eax, [ui_count]
    mov [g_perf+60], eax
    mov rcx, [pCtx]
    xor edx, edx
    mov r8d, 1
    lea r9, [nullSrv]
    VCALL CTX_PSSetShaderResources

    EPILOGUE

gfx_present:
    PROLOGUE
    mov rcx, [pSwap]
    xor edx, edx                        ; no vsync: main.asm paces frames to TARGET_FPS
    xor r8d, r8d
    VCALL SC_Present
    EPILOGUE
