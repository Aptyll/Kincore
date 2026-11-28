; KINCORE shared macros and constants (x64 NASM, Win64 ABI)
default rel
bits 64

; Standard frame: saves rbx, rsi, rdi, r12 and reserves 32 bytes of shadow
; space plus room for up to 16 stack arguments. rsp stays 16-byte aligned.
%macro PROLOGUE 0
    push rbp
    mov rbp, rsp
    push rbx
    push rsi
    push rdi
    push r12
    sub rsp, 160
%endmacro

%macro EPILOGUE 0
    lea rsp, [rbp-32]
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
%endmacro

; COM virtual call: rcx = this, %1 = vtable slot index
%macro VCALL 1
    mov rax, [rcx]
    call [rax + (%1)*8]
%endmacro

; Abort with a message if the HRESULT in eax is a failure
%macro CHECK 1
    test eax, eax
    jns %%ok
    mov edx, eax
    lea rcx, [%1]
    call fatal_hr
%%ok:
%endmacro

; Runtime instance record (48 bytes), identical to the baked layout
INST_MESH   equ 0
INST_TEAM   equ 4
INST_FLAGS  equ 8
INST_X      equ 12
INST_Y      equ 16
INST_Z      equ 20
INST_YAW    equ 24
INST_SCALE  equ 28
INST_BASEY  equ 32
INST_PHASE  equ 36
INST_BOB    equ 40
INST_SIZE   equ 48
MAX_INST    equ 1024

FLAG_NORIM    equ 1
FLAG_NOSHADOW equ 4
FLAG_HIDDEN   equ 8

; asset blob header
KM_MESHES   equ 4
KM_INSTS    equ 8
KM_VERTS    equ 12
KM_PLAYER   equ 16
KM_MARKER   equ 20
KM_MESHOFF  equ 24
KM_INSTOFF  equ 28
KM_VERTOFF  equ 32
KM_SELRING  equ 36
KM_ENEMY       equ 40
KM_BOLTFIRST   equ 44
KM_BOLTCOUNT   equ 48
KM_SPARKFIRST  equ 52
KM_SPARKCOUNT  equ 56
KM_DEBRISFIRST equ 60
KM_DEBRISCOUNT equ 64
KM_BEAM        equ 68
KM_ENEMYRING   equ 72

; load a float literal into an xmm register (clobbers eax)
%macro LDF 2
    mov eax, __float32__(%2)
    movd %1, eax
%endmacro
