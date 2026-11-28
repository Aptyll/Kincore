; KINCORE game state: 1v1 combat prototype.
;   ship 0 = player Lancer (blue), ship 1 = AI Razor (red)
; Right-click ground: move. Right-click the enemy: attack (auto-fire bolts).
; Q Rail Shot (line), W Phase Fold (blink), E Sensor Spike (slow + damage),
; R Overcharge (double fire rate, faster hull). Ships use inertia steering.
%include "macros.inc"

extern g_width, g_height, g_hwnd
extern g_rclick, g_click_x, g_click_y, g_camlock_toggle, g_keys, g_mouse_x, g_mouse_y
extern GetAsyncKeyState, GetForegroundWindow
extern asset_blob
extern g_con_open, g_god, g_nocd

global game_init, game_update, game_debug_kill, g_rng
global g_inst, g_ninst, g_cam, g_time, g_so
global g_ships, g_hover, g_ftexts, g_cur_gx, g_cur_gz, g_kill_t, g_kill_team

; ---- ship record
SH_INST   equ 0       ; q  instance
SH_RING   equ 8       ; q  ground ring instance (or 0)
SH_TEAM   equ 16
SH_ALIVE  equ 20
SH_HP     equ 24
SH_MAXHP  equ 28
SH_VX     equ 32
SH_VZ     equ 36
SH_TX     equ 40
SH_TZ     equ 44
SH_MOVING equ 48
SH_ATK    equ 52      ; attack target ship index, -1 none
SH_ATKT   equ 56
SH_CDQ    equ 60
SH_CDW    equ 64
SH_CDE    equ 68
SH_CDR    equ 72
SH_SLOW   equ 76
SH_OVER   equ 80
SH_RESP   equ 84
SH_SPEED  equ 88
SH_TURN   equ 92
SH_RANGE  equ 96
SH_DMG    equ 100
SH_PERIOD equ 104
SH_SPX    equ 108
SH_SPZ    equ 112
SH_SPYAW  equ 116
SH_FLASH  equ 120
SH_SCORE  equ 124
SH_ACCEL  equ 128
SH_SIZE   equ 144

; bolt record
BO_INST   equ 0
BO_ACTIVE equ 8
BO_TARGET equ 12
BO_DMG    equ 16
BO_OWNER  equ 20
BO_SIZE   equ 32
; spark record
SP_INST   equ 0
SP_T      equ 8
SP_SIZE_F equ 12
SP_SIZE   equ 16
; debris record
DB_INST   equ 0
DB_VX     equ 8
DB_VY     equ 12
DB_VZ     equ 16
DB_SPIN   equ 20
DB_T      equ 24
DB_SIZE   equ 32
; floating combat text
FT_X      equ 0
FT_Y      equ 4
FT_Z      equ 8
FT_VAL    equ 12
FT_T      equ 16
FT_COL    equ 20
FT_SIZE   equ 32
MAX_FT    equ 32

MAX_BOLTS  equ 48
MAX_SPARKS equ 16
MAX_DEBRIS equ 24

section .data
align 16
f_zero      dd 0.0
f_half      dd 0.5
f_one       dd 1.0
f_two       dd 2.0
f_pi        dd 3.14159265
f_halfpi    dd 1.57079633
f_2pi       dd 6.28318531
f_design_w  dd 1920.0
f_view_ppu  dd 30.0
f_sinp      dd 0.81915204
f_map_lim   dd 76.0
f_cam_lim   dd 70.0
f_pan_speed dd 36.0
f_cam_follow dd 5.0
f_bob_rate  dd 1.6
f_marker_t  dd 0.7
f_marker_k  dd 0.6
f_decel     dd 7.0
f_arrive    dd 0.6
f_min_align dd 0.15
f_slow_mul  dd 0.55
f_over_mul  dd 1.35
f_hover_r2  dd 9.0          ; 3^2: click / hover radius around a ship
f_range_k   dd 0.95
f_bolt_speed dd 42.0
f_bolt_hit  dd 0.9
f_nose      dd 1.6
f_resp_time dd 6.0
f_flash     dd 0.15
f_ft_time   dd 1.1
f_ft_rise   dd 2.2
f_gravity   dd 22.0
f_floor     dd 0.25
f_ground_damp dd 0.85
f_debris_t  dd 2.5
f_spark_t   dd 0.3
f_spark_k   dd 3.0
f_spark_big dd 2.2
f_spark_med dd 1.3
f_spark_sml dd 0.8
f_beam_t    dd 0.18
f_rand_scale dd 2.3283064e-10   ; 1/2^32
f_debris_v  dd 9.0
f_debris_up dd 6.0
f_spin      dd 9.0
f_hover_y   dd 1.5
; abilities
f_q_cd      dd 6.0
f_q_len     dd 26.0
f_q_width   dd 1.6
f_q_dmg     dd 240.0
f_q_recoil  dd 5.0
f_w_cd      dd 9.0
f_w_range   dd 9.0
f_e_cd      dd 11.0
f_e_pick2   dd 16.0         ; 4^2
f_e_range2  dd 400.0        ; 20^2
f_e_dmg     dd 80.0
f_e_slow    dd 3.0
f_r_cd      dd 28.0
f_r_time    dd 6.0
; AI
f_ai_dash_min2 dd 100.0     ; 10^2
f_ai_dash_max2 dd 400.0     ; 20^2
f_ai_dash   dd 7.0
f_ai_dash_cd dd 7.0
; ship stats: speed, turn, accel_k, range, dmg, period, hp
lancer_stats dd 9.0, 1.9, 1.4, 14.0, 60.0, 0.9, 1680.0
razor_stats  dd 10.5, 2.6, 1.8, 8.0, 70.0, 0.8, 1400.0
g_rng   dd 0x9E3779B9
col_white   dd 0xFFFAF5F2
col_red     dd 0xFF455AFF

section .bss
alignb 16
g_inst      resb INST_SIZE*MAX_INST
g_ninst     resd 1
g_cam       resd 4
g_time      resd 1
g_so        resd 1
g_ships     resb SH_SIZE*2
g_hover     resd 1
g_cur_gx    resd 1
g_cur_gz    resd 1
g_kill_t    resd 1
g_kill_team resd 1
g_ftexts    resb FT_SIZE*MAX_FT
bolts       resb BO_SIZE*MAX_BOLTS
sparks      resb SP_SIZE*MAX_SPARKS
debris      resb DB_SIZE*MAX_DEBRIS
marker_ptr  resq 1
beam_ptr    resq 1
beam_t      resd 1
frame_dt    resd 1
marker_t    resd 1
camlock     resd 1
next_spark  resd 1
next_debris resd 1
next_ft     resd 1
tmp         resd 16

section .text

; ================================================================ math helpers
f_sin:                                  ; xmm0 -> sin
    sub rsp, 24
    movss [rsp], xmm0
    fld dword [rsp]
    fsin
    fstp dword [rsp]
    movss xmm0, [rsp]
    add rsp, 24
    ret
f_cos:
    addss xmm0, [f_halfpi]
    jmp f_sin
f_atan2:                                ; atan2(y = xmm0, x = xmm1)
    sub rsp, 24
    movss [rsp], xmm0
    movss [rsp+4], xmm1
    fld dword [rsp]
    fld dword [rsp+4]
    fpatan
    fstp dword [rsp]
    movss xmm0, [rsp]
    add rsp, 24
    ret
f_wrap:                                 ; xmm0 into [-pi, pi]
.hi:
    comiss xmm0, [f_pi]
    jbe .lo
    subss xmm0, [f_2pi]
    jmp .hi
.lo:
    movss xmm1, [f_pi]
    xorps xmm2, xmm2
    subss xmm2, xmm1
    comiss xmm0, xmm2
    jae .done
    addss xmm0, [f_2pi]
    jmp .lo
.done:
    ret
f_clampsym:                             ; clamp xmm0 to [-xmm1, xmm1]
    minss xmm0, xmm1
    xorps xmm2, xmm2
    subss xmm2, xmm1
    maxss xmm0, xmm2
    ret
; random float in [0,1) -> xmm0
f_rand:
    mov eax, [g_rng]
    mov ecx, eax
    shl ecx, 13
    xor eax, ecx
    mov ecx, eax
    shr ecx, 17
    xor eax, ecx
    mov ecx, eax
    shl ecx, 5
    xor eax, ecx
    mov [g_rng], eax
    cvtsi2ss xmm0, rax                  ; zero-extended 32-bit value
    mulss xmm0, [f_rand_scale]
    ret
; rax = &g_inst[ecx]
inst_ptr:
    imul eax, ecx, INST_SIZE
    lea rdx, [g_inst]
    add rax, rdx
    ret
; screen (ecx, edx) -> ground xmm0 = x, xmm1 = z
screen_to_ground:
    cvtsi2ss xmm0, ecx
    addss xmm0, [f_half]
    cvtsi2ss xmm2, dword [g_width]
    mulss xmm2, [f_half]
    subss xmm0, xmm2
    divss xmm0, [g_so]
    addss xmm0, [g_cam]
    cvtsi2ss xmm1, edx
    addss xmm1, [f_half]
    cvtsi2ss xmm2, dword [g_height]
    mulss xmm2, [f_half]
    subss xmm1, xmm2
    movss xmm2, [g_so]
    mulss xmm2, [f_sinp]
    divss xmm1, xmm2
    addss xmm1, [g_cam+8]
    ret

; ================================================================ init
; init_ship(rbx = ship, ecx = instance index, rdx = stats, r8 = ring instance ptr or 0)
init_ship:
    PROLOGUE
    mov rsi, rdx
    mov [rbx+SH_RING], r8
    call inst_ptr
    mov [rbx+SH_INST], rax
    mov ecx, [rax+INST_TEAM]
    mov [rbx+SH_TEAM], ecx
    mov dword [rbx+SH_ALIVE], 1
    mov dword [rbx+SH_ATK], -1
    mov ecx, [rsi]
    mov [rbx+SH_SPEED], ecx
    mov ecx, [rsi+4]
    mov [rbx+SH_TURN], ecx
    mov ecx, [rsi+8]
    mov [rbx+SH_ACCEL], ecx
    mov ecx, [rsi+12]
    mov [rbx+SH_RANGE], ecx
    mov ecx, [rsi+16]
    mov [rbx+SH_DMG], ecx
    mov ecx, [rsi+20]
    mov [rbx+SH_PERIOD], ecx
    mov ecx, [rsi+24]
    mov [rbx+SH_HP], ecx
    mov [rbx+SH_MAXHP], ecx
    mov ecx, [rax+INST_X]
    mov [rbx+SH_SPX], ecx
    mov [rbx+SH_TX], ecx
    mov ecx, [rax+INST_Z]
    mov [rbx+SH_SPZ], ecx
    mov [rbx+SH_TZ], ecx
    mov ecx, [rax+INST_YAW]
    mov [rbx+SH_SPYAW], ecx
    EPILOGUE

game_init:
    PROLOGUE
    lea rbx, [asset_blob]
    mov ecx, [rbx+KM_INSTS]
    mov [g_ninst], ecx
    mov eax, [rbx+KM_INSTOFF]
    lea rsi, [rbx+rax]
    lea rdi, [g_inst]
    imul ecx, ecx, INST_SIZE
    rep movsb

    mov ecx, [rbx+KM_MARKER]
    call inst_ptr
    mov [marker_ptr], rax
    mov ecx, [rbx+KM_BEAM]
    call inst_ptr
    mov [beam_ptr], rax

    ; ships
    mov ecx, [rbx+KM_SELRING]
    call inst_ptr
    mov r8, rax
    mov ecx, [rbx+KM_PLAYER]
    lea rdx, [lancer_stats]
    push rbx
    lea rbx, [g_ships]
    sub rsp, 8
    call init_ship
    add rsp, 8
    pop rbx
    mov ecx, [rbx+KM_ENEMYRING]
    call inst_ptr
    mov r8, rax
    mov ecx, [rbx+KM_ENEMY]
    lea rdx, [razor_stats]
    push rbx
    lea rbx, [g_ships+SH_SIZE]
    sub rsp, 8
    call init_ship
    add rsp, 8
    pop rbx
    ; the enemy ring only shows while the player targets it
    mov qword [g_ships+SH_SIZE+SH_RING], 0

    ; effect pools
    mov r12d, [rbx+KM_BOLTFIRST]
    lea rdi, [bolts]
    mov esi, MAX_BOLTS
.bolts:
    mov ecx, r12d
    call inst_ptr
    mov [rdi+BO_INST], rax
    add rdi, BO_SIZE
    inc r12d
    dec esi
    jnz .bolts
    mov r12d, [rbx+KM_SPARKFIRST]
    lea rdi, [sparks]
    mov esi, MAX_SPARKS
.sparks:
    mov ecx, r12d
    call inst_ptr
    mov [rdi+SP_INST], rax
    add rdi, SP_SIZE
    inc r12d
    dec esi
    jnz .sparks
    mov r12d, [rbx+KM_DEBRISFIRST]
    lea rdi, [debris]
    mov esi, MAX_DEBRIS
.debris:
    mov ecx, r12d
    call inst_ptr
    mov [rdi+DB_INST], rax
    add rdi, DB_SIZE
    inc r12d
    dec esi
    jnz .debris

    ; px per world unit, scaled so any resolution shows the same framing as 1920
    cvtsi2ss xmm0, dword [g_width]
    mulss xmm0, [f_view_ppu]
    divss xmm0, [f_design_w]
    movss [g_so], xmm0

    ; camera starts on the player and follows it (Y toggles)
    mov rax, [g_ships+SH_INST]
    mov ecx, [rax+INST_X]
    mov [g_cam], ecx
    mov dword [g_cam+4], 0
    mov ecx, [rax+INST_Z]
    mov [g_cam+8], ecx
    mov dword [g_hover], 0
    EPILOGUE

; ================================================================ effects
; spawn_spark(xmm0 x, xmm1 y, xmm2 z, ecx team, xmm3 size)
spawn_spark:
    mov eax, [next_spark]
    lea edx, [eax+1]
    cmp edx, MAX_SPARKS
    jb .ok
    xor edx, edx
.ok:
    mov [next_spark], edx
    imul eax, eax, SP_SIZE
    lea rdx, [sparks]
    add rdx, rax
    mov rax, [rdx+SP_INST]
    movss [rax+INST_X], xmm0
    movss [rax+INST_Y], xmm1
    movss [rax+INST_BASEY], xmm1
    movss [rax+INST_Z], xmm2
    mov [rax+INST_TEAM], ecx
    and dword [rax+INST_FLAGS], ~FLAG_HIDDEN
    mov ecx, [f_spark_t]
    mov [rdx+SP_T], ecx
    movss [rdx+SP_SIZE_F], xmm3
    movss xmm0, [f_zero]
    movss [rax+INST_SCALE], xmm3
    ret

; add_ftext(xmm0 x, xmm1 y, xmm2 z, ecx value, edx colour)
add_ftext:
    mov eax, [next_ft]
    lea r8d, [eax+1]
    cmp r8d, MAX_FT
    jb .ok
    xor r8d, r8d
.ok:
    mov [next_ft], r8d
    imul eax, eax, FT_SIZE
    lea r8, [g_ftexts]
    add r8, rax
    movss [r8+FT_X], xmm0
    movss [r8+FT_Y], xmm1
    movss [r8+FT_Z], xmm2
    mov [r8+FT_VAL], ecx
    mov [r8+FT_COL], edx
    mov eax, [f_ft_time]
    mov [r8+FT_T], eax
    ret

; explode(rbx = ship): hide the hull, fling debris, big flash
explode:
    PROLOGUE
    mov r12, [rbx+SH_INST]
    mov esi, 10                         ; pieces
.piece:
    mov eax, [next_debris]
    lea edx, [eax+1]
    cmp edx, MAX_DEBRIS
    jb .ok
    xor edx, edx
.ok:
    mov [next_debris], edx
    imul eax, eax, DB_SIZE
    lea rdi, [debris]
    add rdi, rax
    mov rax, [rdi+DB_INST]
    mov ecx, [r12+INST_X]
    mov [rax+INST_X], ecx
    mov ecx, [r12+INST_Y]
    mov [rax+INST_Y], ecx
    mov ecx, [r12+INST_Z]
    mov [rax+INST_Z], ecx
    mov ecx, [rbx+SH_TEAM]
    mov [rax+INST_TEAM], ecx
    mov dword [rax+INST_BOB], 0
    and dword [rax+INST_FLAGS], ~FLAG_HIDDEN
    call f_rand
    subss xmm0, [f_half]
    mulss xmm0, [f_debris_v]
    mulss xmm0, [f_two]
    movss [rdi+DB_VX], xmm0
    call f_rand
    subss xmm0, [f_half]
    mulss xmm0, [f_debris_v]
    mulss xmm0, [f_two]
    movss [rdi+DB_VZ], xmm0
    call f_rand
    addss xmm0, [f_half]
    mulss xmm0, [f_debris_up]
    movss [rdi+DB_VY], xmm0
    call f_rand
    subss xmm0, [f_half]
    mulss xmm0, [f_spin]
    mulss xmm0, [f_two]
    movss [rdi+DB_SPIN], xmm0
    mov eax, [f_debris_t]
    mov [rdi+DB_T], eax
    dec esi
    jnz .piece
    movss xmm0, [r12+INST_X]
    movss xmm1, [r12+INST_Y]
    movss xmm2, [r12+INST_Z]
    mov ecx, [rbx+SH_TEAM]
    movss xmm3, [f_spark_big]
    call spawn_spark
    or dword [r12+INST_FLAGS], FLAG_HIDDEN
    mov rax, [rbx+SH_RING]
    test rax, rax
    jz .out
    or dword [rax+INST_FLAGS], FLAG_HIDDEN
.out:
    EPILOGUE

; damage(ecx = target ship index, edx = attacker index, xmm0 = amount)
damage:
    PROLOGUE
    movss [tmp+32], xmm0
    mov esi, edx
    imul eax, ecx, SH_SIZE
    lea rbx, [g_ships]
    add rbx, rax
    mov r12d, ecx
    cmp dword [rbx+SH_ALIVE], 0
    je .out
    test r12d, r12d                     ; console 'god': the player takes no damage
    jnz .vuln
    cmp dword [g_god], 0
    jne .out
.vuln:
    movss xmm1, [rbx+SH_HP]
    subss xmm1, xmm0
    movss [rbx+SH_HP], xmm1
    mov eax, [f_flash]
    mov [rbx+SH_FLASH], eax
    ; floating number above the target
    mov rax, [rbx+SH_INST]
    movss xmm0, [rax+INST_X]
    movss xmm1, [rax+INST_Y]
    addss xmm1, [f_two]
    movss xmm2, [rax+INST_Z]
    cvttss2si ecx, [tmp+32]
    mov edx, [col_white]
    test r12d, r12d
    jnz .col
    mov edx, [col_red]                  ; damage taken by the player reads red
.col:
    call add_ftext
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_HP]
    jb .out
    ; destroyed
    mov dword [rbx+SH_HP], 0
    mov dword [rbx+SH_ALIVE], 0
    mov eax, [f_resp_time]
    mov [rbx+SH_RESP], eax
    mov dword [rbx+SH_ATK], -1
    mov dword [rbx+SH_MOVING], 0
    mov dword [rbx+SH_VX], 0
    mov dword [rbx+SH_VZ], 0
    call explode
    imul eax, esi, SH_SIZE
    lea rdx, [g_ships]
    add rdx, rax
    inc dword [rdx+SH_SCORE]
    mov dword [rdx+SH_ATK], -1
    mov dword [g_kill_t], 0x40200000    ; kill banner: 2.5 s
    mov eax, [rbx+SH_TEAM]
    mov [g_kill_team], eax
.out:
    EPILOGUE

; fire_bolt(rbx = shooter ship, ecx = target index, edx = shooter index)
fire_bolt:
    PROLOGUE
    mov r12d, ecx
    mov esi, edx
    lea rdi, [bolts]
    mov ecx, MAX_BOLTS
.find:
    cmp dword [rdi+BO_ACTIVE], 0
    je .got
    add rdi, BO_SIZE
    dec ecx
    jnz .find
    jmp .out
.got:
    mov dword [rdi+BO_ACTIVE], 1
    mov [rdi+BO_TARGET], r12d
    mov [rdi+BO_OWNER], esi
    mov eax, [rbx+SH_DMG]
    mov [rdi+BO_DMG], eax
    mov rax, [rdi+BO_INST]
    mov rdx, [rbx+SH_INST]
    ; spawn at the nose: pos + (-sin yaw, -cos yaw) * nose
    movss xmm0, [rdx+INST_YAW]
    mov [tmp+40], rax
    mov [tmp+48], rdx
    call f_sin
    movss [tmp], xmm0
    mov rdx, [tmp+48]
    movss xmm0, [rdx+INST_YAW]
    call f_cos
    mov rax, [tmp+40]
    mov rdx, [tmp+48]
    mulss xmm0, [f_nose]
    movss xmm1, [rdx+INST_Z]
    subss xmm1, xmm0
    movss [rax+INST_Z], xmm1
    movss xmm0, [tmp]
    mulss xmm0, [f_nose]
    movss xmm1, [rdx+INST_X]
    subss xmm1, xmm0
    movss [rax+INST_X], xmm1
    mov ecx, [rdx+INST_Y]
    mov [rax+INST_Y], ecx
    mov ecx, [rdx+INST_YAW]
    mov [rax+INST_YAW], ecx
    mov ecx, [rbx+SH_TEAM]
    mov [rax+INST_TEAM], ecx
    mov dword [rax+INST_BOB], 0
    and dword [rax+INST_FLAGS], ~FLAG_HIDDEN
.out:
    EPILOGUE

; ================================================================ steering
; turn_toward(rbx = ship, xmm0 = dx, xmm1 = dz) -> xmm0 heading error after turn
turn_toward:
    PROLOGUE
    xorps xmm2, xmm2
    subss xmm2, xmm0
    xorps xmm3, xmm3
    subss xmm3, xmm1
    movss xmm0, xmm2
    movss xmm1, xmm3
    call f_atan2
    mov rsi, [rbx+SH_INST]
    subss xmm0, [rsi+INST_YAW]
    call f_wrap
    movss [tmp+36], xmm0
    movss xmm1, [rbx+SH_TURN]
    mulss xmm1, [frame_dt]
    call f_clampsym
    addss xmm0, [rsi+INST_YAW]
    call f_wrap
    movss [rsi+INST_YAW], xmm0
    movss xmm0, [tmp+36]
    EPILOGUE

; steer(rbx = ship): inertia movement toward SH_TX/TZ while SH_MOVING
steer:
    PROLOGUE
    mov rsi, [rbx+SH_INST]
    xorps xmm5, xmm5
    movss [tmp+4], xmm5                 ; desired speed
    cmp dword [rbx+SH_MOVING], 0
    je .apply
    movss xmm0, [rbx+SH_TX]
    subss xmm0, [rsi+INST_X]
    movss xmm1, [rbx+SH_TZ]
    subss xmm1, [rsi+INST_Z]
    movss [tmp+8], xmm0
    movss [tmp+12], xmm1
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    sqrtss xmm0, xmm0
    movss [tmp+16], xmm0                ; distance
    comiss xmm0, [f_arrive]
    ja .go
    mov dword [rbx+SH_MOVING], 0
    jmp .apply
.go:
    movss xmm0, [tmp+8]
    movss xmm1, [tmp+12]
    call turn_toward                    ; xmm0 = heading error
    call f_cos
    maxss xmm0, [f_min_align]
    movss xmm5, [tmp+16]
    mulss xmm5, [f_decel]
    mulss xmm5, [f_two]
    sqrtss xmm5, xmm5
    minss xmm5, [rbx+SH_SPEED]
    mulss xmm5, xmm0
    movss [tmp+4], xmm5
.apply:
    ; speed modifiers
    movss xmm5, [tmp+4]
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_SLOW]
    jae .no_slow
    mulss xmm5, [f_slow_mul]
.no_slow:
    comiss xmm0, [rbx+SH_OVER]
    jae .no_over
    mulss xmm5, [f_over_mul]
.no_over:
    movss [tmp+4], xmm5
    movss xmm0, [rsi+INST_YAW]
    call f_sin
    movss [tmp+8], xmm0
    movss xmm0, [rsi+INST_YAW]
    call f_cos
    movss [tmp+12], xmm0
    movss xmm5, [tmp+4]
    movss xmm2, [rbx+SH_ACCEL]
    mulss xmm2, [frame_dt]
    minss xmm2, [f_one]
    xorps xmm0, xmm0
    subss xmm0, [tmp+8]
    mulss xmm0, xmm5
    subss xmm0, [rbx+SH_VX]
    mulss xmm0, xmm2
    addss xmm0, [rbx+SH_VX]
    movss [rbx+SH_VX], xmm0
    xorps xmm0, xmm0
    subss xmm0, [tmp+12]
    mulss xmm0, xmm5
    subss xmm0, [rbx+SH_VZ]
    mulss xmm0, xmm2
    addss xmm0, [rbx+SH_VZ]
    movss [rbx+SH_VZ], xmm0
    movss xmm0, [rbx+SH_VX]
    mulss xmm0, [frame_dt]
    addss xmm0, [rsi+INST_X]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [rsi+INST_X], xmm0
    movss xmm0, [rbx+SH_VZ]
    mulss xmm0, [frame_dt]
    addss xmm0, [rsi+INST_Z]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [rsi+INST_Z], xmm0
    mov rax, [rbx+SH_RING]
    test rax, rax
    jz .out
    mov ecx, [rsi+INST_X]
    mov [rax+INST_X], ecx
    mov ecx, [rsi+INST_Z]
    mov [rax+INST_Z], ecx
.out:
    EPILOGUE

; tick a cooldown/timer field: [rbx+%1] = max(0, value - dt)
%macro TICK 1
    movss xmm0, [rbx+%1]
    subss xmm0, [frame_dt]
    maxss xmm0, [f_zero]
    movss [rbx+%1], xmm0
%endmacro

; ship_update(rbx = ship, r12d = its index)
ship_update:
    PROLOGUE
    mov r12d, ecx
    TICK SH_CDQ
    TICK SH_CDW
    TICK SH_CDE
    TICK SH_CDR
    TICK SH_SLOW
    TICK SH_OVER
    TICK SH_FLASH
    cmp dword [rbx+SH_ALIVE], 0
    jne .alive
    ; waiting to rebuild at the spawn point
    movss xmm0, [rbx+SH_RESP]
    subss xmm0, [frame_dt]
    movss [rbx+SH_RESP], xmm0
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    ja .out
    mov dword [rbx+SH_ALIVE], 1
    mov eax, [rbx+SH_MAXHP]
    mov [rbx+SH_HP], eax
    mov rsi, [rbx+SH_INST]
    mov eax, [rbx+SH_SPX]
    mov [rsi+INST_X], eax
    mov [rbx+SH_TX], eax
    mov eax, [rbx+SH_SPZ]
    mov [rsi+INST_Z], eax
    mov [rbx+SH_TZ], eax
    mov eax, [rbx+SH_SPYAW]
    mov [rsi+INST_YAW], eax
    and dword [rsi+INST_FLAGS], ~FLAG_HIDDEN
    mov rax, [rbx+SH_RING]
    test rax, rax
    jz .respawn_fx
    and dword [rax+INST_FLAGS], ~FLAG_HIDDEN
.respawn_fx:
    movss xmm0, [rsi+INST_X]
    movss xmm1, [rsi+INST_Y]
    movss xmm2, [rsi+INST_Z]
    mov ecx, [rbx+SH_TEAM]
    movss xmm3, [f_spark_big]
    call spawn_spark
    jmp .out

.alive:
    mov ecx, [rbx+SH_ATK]
    test ecx, ecx
    js .steer
    imul eax, ecx, SH_SIZE
    lea rdi, [g_ships]
    add rdi, rax
    cmp dword [rdi+SH_ALIVE], 0
    jne .chase
    mov dword [rbx+SH_ATK], -1
    jmp .steer
.chase:
    mov rsi, [rbx+SH_INST]
    mov rdx, [rdi+SH_INST]
    movss xmm0, [rdx+INST_X]
    subss xmm0, [rsi+INST_X]
    movss xmm1, [rdx+INST_Z]
    subss xmm1, [rsi+INST_Z]
    movss [tmp+20], xmm0
    movss [tmp+24], xmm1
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    sqrtss xmm0, xmm0
    movss xmm1, [rbx+SH_RANGE]
    mulss xmm1, [f_range_k]
    comiss xmm0, xmm1
    jbe .in_range
    ; close the distance
    mov eax, [rdx+INST_X]
    mov [rbx+SH_TX], eax
    mov eax, [rdx+INST_Z]
    mov [rbx+SH_TZ], eax
    mov dword [rbx+SH_MOVING], 1
    jmp .steer
.in_range:
    mov dword [rbx+SH_MOVING], 0
    movss xmm0, [tmp+20]
    movss xmm1, [tmp+24]
    call turn_toward
    ; fire on the attack timer (Overcharge doubles the rate)
    movss xmm1, [frame_dt]
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_OVER]
    jae .rate
    addss xmm1, xmm1
.rate:
    movss xmm0, [rbx+SH_ATKT]
    subss xmm0, xmm1
    movss [rbx+SH_ATKT], xmm0
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    ja .steer
    mov eax, [rbx+SH_PERIOD]
    mov [rbx+SH_ATKT], eax
    mov ecx, [rbx+SH_ATK]
    mov edx, r12d
    call fire_bolt
.steer:
    call steer
.out:
    EPILOGUE

; blink(rbx = ship, xmm0 = dx, xmm1 = dz (already length-limited))
blink:
    PROLOGUE
    mov rsi, [rbx+SH_INST]
    movss [tmp+44], xmm0
    movss [tmp+48], xmm1
    movss xmm0, [rsi+INST_X]
    movss xmm1, [rsi+INST_Y]
    movss xmm2, [rsi+INST_Z]
    mov ecx, [rbx+SH_TEAM]
    movss xmm3, [f_spark_med]
    call spawn_spark
    movss xmm0, [rsi+INST_X]
    addss xmm0, [tmp+44]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [rsi+INST_X], xmm0
    movss xmm0, [rsi+INST_Z]
    addss xmm0, [tmp+48]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [rsi+INST_Z], xmm0
    movss xmm0, [rbx+SH_VX]
    mulss xmm0, [f_half]
    movss [rbx+SH_VX], xmm0
    movss xmm0, [rbx+SH_VZ]
    mulss xmm0, [f_half]
    movss [rbx+SH_VZ], xmm0
    movss xmm0, [rsi+INST_X]
    movss xmm1, [rsi+INST_Y]
    movss xmm2, [rsi+INST_Z]
    mov ecx, [rbx+SH_TEAM]
    movss xmm3, [f_spark_med]
    call spawn_spark
    mov rax, [rbx+SH_RING]
    test rax, rax
    jz .out
    mov ecx, [rsi+INST_X]
    mov [rax+INST_X], ecx
    mov ecx, [rsi+INST_Z]
    mov [rax+INST_Z], ecx
.out:
    EPILOGUE

; ================================================================ player abilities
; aim vector from the player to the cursor -> tmp+52 dx, tmp+56 dz, tmp+60 len
aim:
    mov rax, [g_ships+SH_INST]
    movss xmm0, [g_cur_gx]
    subss xmm0, [rax+INST_X]
    movss xmm1, [g_cur_gz]
    subss xmm1, [rax+INST_Z]
    movss [tmp+52], xmm0
    movss [tmp+56], xmm1
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    sqrtss xmm0, xmm0
    maxss xmm0, [f_half]
    movss [tmp+60], xmm0
    ret

player_abilities:
    PROLOGUE
    lea rbx, [g_ships]
    lea rdi, [g_ships+SH_SIZE]
    mov r12d, [g_keys]
    mov dword [g_keys], 0
    cmp dword [rbx+SH_ALIVE], 0
    je .out
    call aim

    ; ---- Q: Rail Shot, a hitscan line toward the cursor
    test r12d, 1
    jz .w
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_CDQ]
    jb .w
    mov eax, [f_q_cd]
    mov [rbx+SH_CDQ], eax
    mov rsi, [rbx+SH_INST]
    ; unit direction
    movss xmm0, [tmp+52]
    divss xmm0, [tmp+60]
    movss [tmp+52], xmm0
    movss xmm1, [tmp+56]
    divss xmm1, [tmp+60]
    movss [tmp+56], xmm1
    ; beam
    mov rax, [beam_ptr]
    mov ecx, [rsi+INST_X]
    mov [rax+INST_X], ecx
    mov ecx, [rsi+INST_Y]
    mov [rax+INST_Y], ecx
    mov ecx, [rsi+INST_Z]
    mov [rax+INST_Z], ecx
    mov ecx, [rbx+SH_TEAM]
    mov [rax+INST_TEAM], ecx
    mov dword [rax+INST_BOB], 0
    mov dword [rax+INST_SCALE], 0x3f800000
    and dword [rax+INST_FLAGS], ~FLAG_HIDDEN
    xorps xmm0, xmm0
    subss xmm0, [tmp+52]
    xorps xmm1, xmm1
    subss xmm1, [tmp+56]
    call f_atan2
    mov rax, [beam_ptr]
    movss [rax+INST_YAW], xmm0
    movss [rsi+INST_YAW], xmm0          ; the hull snaps to the shot
    mov eax, [f_beam_t]
    mov [beam_t], eax
    ; recoil
    movss xmm0, [tmp+52]
    mulss xmm0, [f_q_recoil]
    movss xmm1, [rbx+SH_VX]
    subss xmm1, xmm0
    movss [rbx+SH_VX], xmm1
    movss xmm0, [tmp+56]
    mulss xmm0, [f_q_recoil]
    movss xmm1, [rbx+SH_VZ]
    subss xmm1, xmm0
    movss [rbx+SH_VZ], xmm1
    ; hit test against the enemy: 0 <= along <= len and |perp| < width
    cmp dword [rdi+SH_ALIVE], 0
    je .w
    mov rdx, [rdi+SH_INST]
    movss xmm0, [rdx+INST_X]
    subss xmm0, [rsi+INST_X]
    movss xmm1, [rdx+INST_Z]
    subss xmm1, [rsi+INST_Z]
    movss xmm2, xmm0
    mulss xmm2, [tmp+52]
    movss xmm3, xmm1
    mulss xmm3, [tmp+56]
    addss xmm2, xmm3                    ; along
    xorps xmm3, xmm3
    comiss xmm2, xmm3
    jb .w
    comiss xmm2, [f_q_len]
    ja .w
    mulss xmm0, [tmp+56]
    mulss xmm1, [tmp+52]
    subss xmm0, xmm1                    ; perp (signed)
    andps xmm0, [abs_mask]
    comiss xmm0, [f_q_width]
    ja .w
    mov ecx, 1
    xor edx, edx
    movss xmm0, [f_q_dmg]
    call damage
    mov rdx, [rdi+SH_INST]
    movss xmm0, [rdx+INST_X]
    movss xmm1, [rdx+INST_Y]
    movss xmm2, [rdx+INST_Z]
    mov ecx, [rbx+SH_TEAM]
    movss xmm3, [f_spark_med]
    call spawn_spark

    ; ---- W: Phase Fold, blink toward the cursor
.w:
    test r12d, 2
    jz .e
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_CDW]
    jb .e
    mov eax, [f_w_cd]
    mov [rbx+SH_CDW], eax
    call aim
    movss xmm2, [tmp+60]
    minss xmm2, [f_w_range]
    divss xmm2, [tmp+60]
    movss xmm0, [tmp+52]
    mulss xmm0, xmm2
    movss xmm1, [tmp+56]
    mulss xmm1, xmm2
    call blink
    mov dword [rbx+SH_MOVING], 0

    ; ---- E: Sensor Spike, slow + damage the enemy under the cursor
.e:
    test r12d, 4
    jz .r
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_CDE]
    jb .r
    cmp dword [rdi+SH_ALIVE], 0
    je .r
    cmp dword [g_hover], 0
    je .r
    mov rdx, [rdi+SH_INST]
    mov rsi, [rbx+SH_INST]
    movss xmm0, [rdx+INST_X]
    subss xmm0, [rsi+INST_X]
    movss xmm1, [rdx+INST_Z]
    subss xmm1, [rsi+INST_Z]
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    comiss xmm0, [f_e_range2]
    ja .r
    mov eax, [f_e_cd]
    mov [rbx+SH_CDE], eax
    mov eax, [f_e_slow]
    mov [rdi+SH_SLOW], eax
    mov ecx, 1
    xor edx, edx
    movss xmm0, [f_e_dmg]
    call damage
    mov rdx, [rdi+SH_INST]
    movss xmm0, [rdx+INST_X]
    movss xmm1, [rdx+INST_Y]
    movss xmm2, [rdx+INST_Z]
    xor ecx, ecx                        ; amber: neutral/utility effect
    movss xmm3, [f_spark_med]
    call spawn_spark

    ; ---- R: Overcharge
.r:
    test r12d, 8
    jz .out
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_CDR]
    jb .out
    mov eax, [f_r_cd]
    mov [rbx+SH_CDR], eax
    mov eax, [f_r_time]
    mov [rbx+SH_OVER], eax
    mov rsi, [rbx+SH_INST]
    movss xmm0, [rsi+INST_X]
    movss xmm1, [rsi+INST_Y]
    movss xmm2, [rsi+INST_Z]
    mov ecx, [rbx+SH_TEAM]
    movss xmm3, [f_spark_med]
    call spawn_spark
.out:
    EPILOGUE

; idle player ship fires back at the enemy once it is in weapon range
auto_acquire:
    lea rax, [g_ships]
    cmp dword [rax+SH_ALIVE], 0
    je .out
    cmp dword [rax+SH_ATK], -1
    jne .out
    cmp dword [rax+SH_MOVING], 0
    jne .out
    cmp dword [g_ships+SH_SIZE+SH_ALIVE], 0
    je .out
    mov rcx, [rax+SH_INST]
    mov rdx, [g_ships+SH_SIZE+SH_INST]
    movss xmm0, [rdx+INST_X]
    subss xmm0, [rcx+INST_X]
    movss xmm1, [rdx+INST_Z]
    subss xmm1, [rcx+INST_Z]
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    movss xmm1, [rax+SH_RANGE]
    mulss xmm1, xmm1
    comiss xmm0, xmm1
    ja .out
    mov dword [rax+SH_ATK], 1
.out:
    ret

; ================================================================ AI (Razor)
; Always hunts the player: closes to its short range, circles while firing,
; and dashes in when the player keeps distance. Retreats home while you rebuild.
ai_update:
    PROLOGUE
    lea rbx, [g_ships+SH_SIZE]
    lea rdi, [g_ships]
    cmp dword [rbx+SH_ALIVE], 0
    je .out
    cmp dword [rdi+SH_ALIVE], 0
    jne .hunt
    mov dword [rbx+SH_ATK], -1
    mov eax, [rbx+SH_SPX]
    mov [rbx+SH_TX], eax
    mov eax, [rbx+SH_SPZ]
    mov [rbx+SH_TZ], eax
    mov dword [rbx+SH_MOVING], 1
    jmp .out
.hunt:
    mov dword [rbx+SH_ATK], 0
    xorps xmm0, xmm0
    comiss xmm0, [rbx+SH_CDW]
    jb .out
    mov rsi, [rbx+SH_INST]
    mov rdx, [rdi+SH_INST]
    movss xmm0, [rdx+INST_X]
    subss xmm0, [rsi+INST_X]
    movss xmm1, [rdx+INST_Z]
    subss xmm1, [rsi+INST_Z]
    movss [tmp+20], xmm0
    movss [tmp+24], xmm1
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    comiss xmm0, [f_ai_dash_min2]
    jb .out
    comiss xmm0, [f_ai_dash_max2]
    ja .out
    sqrtss xmm0, xmm0
    movss xmm2, [f_ai_dash]
    divss xmm2, xmm0
    movss xmm0, [tmp+20]
    mulss xmm0, xmm2
    movss xmm1, [tmp+24]
    mulss xmm1, xmm2
    call blink
    mov eax, [f_ai_dash_cd]
    mov [rbx+SH_CDW], eax
.out:
    EPILOGUE

; ================================================================ per-frame pools
update_bolts:
    PROLOGUE
    lea rdi, [bolts]
    mov r12d, MAX_BOLTS
.loop:
    cmp dword [rdi+BO_ACTIVE], 0
    je .next
    mov rsi, [rdi+BO_INST]
    mov ecx, [rdi+BO_TARGET]
    imul eax, ecx, SH_SIZE
    lea rbx, [g_ships]
    add rbx, rax
    cmp dword [rbx+SH_ALIVE], 0
    je .kill
    mov rdx, [rbx+SH_INST]
    movss xmm0, [rdx+INST_X]
    subss xmm0, [rsi+INST_X]
    movss xmm1, [rdx+INST_Y]
    subss xmm1, [rsi+INST_Y]
    movss xmm2, [rdx+INST_Z]
    subss xmm2, [rsi+INST_Z]
    movss [tmp], xmm0
    movss [tmp+4], xmm1
    movss [tmp+8], xmm2
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    mulss xmm2, xmm2
    addss xmm0, xmm1
    addss xmm0, xmm2
    sqrtss xmm0, xmm0
    movss [tmp+12], xmm0
    comiss xmm0, [f_bolt_hit]
    ja .fly
    ; impact
    movss xmm0, [rsi+INST_X]
    movss xmm1, [rsi+INST_Y]
    movss xmm2, [rsi+INST_Z]
    mov ecx, [rsi+INST_TEAM]
    movss xmm3, [f_spark_sml]
    call spawn_spark
    mov ecx, [rdi+BO_TARGET]
    mov edx, [rdi+BO_OWNER]
    movss xmm0, [rdi+BO_DMG]
    call damage
    jmp .kill
.fly:
    movss xmm3, [f_bolt_speed]
    mulss xmm3, [frame_dt]
    minss xmm3, [tmp+12]
    divss xmm3, [tmp+12]
    movss xmm0, [tmp]
    mulss xmm0, xmm3
    addss xmm0, [rsi+INST_X]
    movss [rsi+INST_X], xmm0
    movss xmm0, [tmp+4]
    mulss xmm0, xmm3
    addss xmm0, [rsi+INST_Y]
    movss [rsi+INST_Y], xmm0
    movss xmm0, [tmp+8]
    mulss xmm0, xmm3
    addss xmm0, [rsi+INST_Z]
    movss [rsi+INST_Z], xmm0
    xorps xmm0, xmm0
    subss xmm0, [tmp]
    xorps xmm1, xmm1
    subss xmm1, [tmp+8]
    call f_atan2
    movss [rsi+INST_YAW], xmm0
    jmp .next
.kill:
    mov dword [rdi+BO_ACTIVE], 0
    or dword [rsi+INST_FLAGS], FLAG_HIDDEN
.next:
    add rdi, BO_SIZE
    dec r12d
    jnz .loop
    EPILOGUE

update_fx:
    PROLOGUE
    ; sparks: grow and spin, then vanish
    lea rdi, [sparks]
    mov r12d, MAX_SPARKS
.sp:
    mov rsi, [rdi+SP_INST]
    test dword [rsi+INST_FLAGS], FLAG_HIDDEN
    jnz .sp_next
    movss xmm0, [rdi+SP_T]
    subss xmm0, [frame_dt]
    movss [rdi+SP_T], xmm0
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    ja .sp_live
    or dword [rsi+INST_FLAGS], FLAG_HIDDEN
    jmp .sp_next
.sp_live:
    ; scale = size * (1 - t/T * 0.6)... grows as it fades out
    movss xmm1, [f_spark_t]
    subss xmm1, xmm0
    mulss xmm1, [f_spark_k]
    addss xmm1, [f_half]
    mulss xmm1, [rdi+SP_SIZE_F]
    movss [rsi+INST_SCALE], xmm1
    movss xmm0, [frame_dt]
    mulss xmm0, [f_spin]
    addss xmm0, [rsi+INST_YAW]
    movss [rsi+INST_YAW], xmm0
.sp_next:
    add rdi, SP_SIZE
    dec r12d
    jnz .sp

    ; debris: ballistic blocks that skid to a stop on the deck
    lea rdi, [debris]
    mov r12d, MAX_DEBRIS
.db:
    mov rsi, [rdi+DB_INST]
    test dword [rsi+INST_FLAGS], FLAG_HIDDEN
    jnz .db_next
    movss xmm0, [rdi+DB_T]
    subss xmm0, [frame_dt]
    movss [rdi+DB_T], xmm0
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    ja .db_live
    or dword [rsi+INST_FLAGS], FLAG_HIDDEN
    jmp .db_next
.db_live:
    movss xmm0, [rdi+DB_VY]
    movss xmm1, [f_gravity]
    mulss xmm1, [frame_dt]
    subss xmm0, xmm1
    movss [rdi+DB_VY], xmm0
    mulss xmm0, [frame_dt]
    addss xmm0, [rsi+INST_Y]
    comiss xmm0, [f_floor]
    jae .db_air
    movss xmm0, [f_floor]
    mov dword [rdi+DB_VY], 0
    movss xmm1, [rdi+DB_VX]
    mulss xmm1, [f_ground_damp]
    movss [rdi+DB_VX], xmm1
    movss xmm1, [rdi+DB_VZ]
    mulss xmm1, [f_ground_damp]
    movss [rdi+DB_VZ], xmm1
    movss xmm1, [rdi+DB_SPIN]
    mulss xmm1, [f_ground_damp]
    movss [rdi+DB_SPIN], xmm1
.db_air:
    movss [rsi+INST_Y], xmm0
    movss xmm0, [rdi+DB_VX]
    mulss xmm0, [frame_dt]
    addss xmm0, [rsi+INST_X]
    movss [rsi+INST_X], xmm0
    movss xmm0, [rdi+DB_VZ]
    mulss xmm0, [frame_dt]
    addss xmm0, [rsi+INST_Z]
    movss [rsi+INST_Z], xmm0
    movss xmm0, [rdi+DB_SPIN]
    mulss xmm0, [frame_dt]
    addss xmm0, [rsi+INST_YAW]
    movss [rsi+INST_YAW], xmm0
.db_next:
    add rdi, DB_SIZE
    dec r12d
    jnz .db

    ; rail beam
    mov rax, [beam_ptr]
    movss xmm0, [beam_t]
    subss xmm0, [frame_dt]
    movss [beam_t], xmm0
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    ja .beam_on
    or dword [rax+INST_FLAGS], FLAG_HIDDEN
.beam_on:

    ; floating combat text drifts up
    lea rdi, [g_ftexts]
    mov r12d, MAX_FT
.ft:
    movss xmm0, [rdi+FT_T]
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    jbe .ft_next
    subss xmm0, [frame_dt]
    movss [rdi+FT_T], xmm0
    movss xmm0, [f_ft_rise]
    mulss xmm0, [frame_dt]
    addss xmm0, [rdi+FT_Y]
    movss [rdi+FT_Y], xmm0
.ft_next:
    add rdi, FT_SIZE
    dec r12d
    jnz .ft

    movss xmm0, [g_kill_t]
    subss xmm0, [frame_dt]
    maxss xmm0, [f_zero]
    movss [g_kill_t], xmm0
    EPILOGUE

; ================================================================ update
; void game_update(float dt)
; console 'kill': destroy the enemy ship as if the player had killed it
game_debug_kill:
    PROLOGUE
    LDF xmm0, 100000.0
    mov ecx, 1
    xor edx, edx
    call damage
    EPILOGUE

game_update:
    PROLOGUE
    movss [frame_dt], xmm0
    cmp dword [g_nocd], 0               ; console 'nocd': abilities always ready
    je .cds_ok
    xor eax, eax
    mov [g_ships+SH_CDQ], eax
    mov [g_ships+SH_CDW], eax
    mov [g_ships+SH_CDE], eax
    mov [g_ships+SH_CDR], eax
.cds_ok:
    movss xmm1, [g_time]
    addss xmm1, xmm0
    movss [g_time], xmm1

    ; ---- cursor on the ground, and is it over the enemy?
    mov ecx, [g_mouse_x]
    mov edx, [g_mouse_y]
    call screen_to_ground
    movss [g_cur_gx], xmm0
    movss [g_cur_gz], xmm1
    mov dword [g_hover], 0
    cmp dword [g_ships+SH_SIZE+SH_ALIVE], 0
    je .hover_done
    mov rax, [g_ships+SH_SIZE+SH_INST]
    subss xmm0, [rax+INST_X]
    subss xmm1, [rax+INST_Z]
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    comiss xmm0, [f_hover_r2]
    ja .hover_done
    mov dword [g_hover], 1
.hover_done:

    ; ---- right-click: attack the enemy under the cursor, or move
    cmp dword [g_rclick], 0
    je .no_click
    mov dword [g_rclick], 0
    lea rbx, [g_ships]
    cmp dword [rbx+SH_ALIVE], 0
    je .no_click
    mov ecx, [g_click_x]
    mov edx, [g_click_y]
    call screen_to_ground
    movss [tmp], xmm0
    movss [tmp+4], xmm1
    cmp dword [g_ships+SH_SIZE+SH_ALIVE], 0
    je .move_click
    mov rax, [g_ships+SH_SIZE+SH_INST]
    subss xmm0, [rax+INST_X]
    subss xmm1, [rax+INST_Z]
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    comiss xmm0, [f_hover_r2]
    ja .move_click
    mov dword [rbx+SH_ATK], 1
    jmp .no_click
.move_click:
    mov dword [rbx+SH_ATK], -1
    movss xmm0, [tmp]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [rbx+SH_TX], xmm0
    movss xmm0, [tmp+4]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [rbx+SH_TZ], xmm0
    mov dword [rbx+SH_MOVING], 1
    mov rax, [marker_ptr]
    mov ecx, [rbx+SH_TX]
    mov [rax+INST_X], ecx
    mov ecx, [rbx+SH_TZ]
    mov [rax+INST_Z], ecx
    and dword [rax+INST_FLAGS], ~FLAG_HIDDEN
    mov eax, [f_marker_t]
    mov [marker_t], eax
.no_click:

    call player_abilities
    call auto_acquire
    call ai_update
    lea rbx, [g_ships]
    xor ecx, ecx
    call ship_update
    lea rbx, [g_ships+SH_SIZE]
    mov ecx, 1
    call ship_update
    call update_bolts
    call update_fx

    ; enemy target ring under the Razor while you are attacking it
    lea rcx, [asset_blob]
    mov ecx, [rcx+KM_ENEMYRING]
    call inst_ptr
    or dword [rax+INST_FLAGS], FLAG_HIDDEN
    cmp dword [g_ships+SH_ATK], 1
    jne .ring_done
    cmp dword [g_ships+SH_SIZE+SH_ALIVE], 0
    je .ring_done
    and dword [rax+INST_FLAGS], ~FLAG_HIDDEN
    mov rdx, [g_ships+SH_SIZE+SH_INST]
    mov ecx, [rdx+INST_X]
    mov [rax+INST_X], ecx
    mov ecx, [rdx+INST_Z]
    mov [rax+INST_Z], ecx
.ring_done:

    ; ---- hover bob for everything that floats (ships keep their own base height)
    lea rsi, [g_inst]
    mov edi, [g_ninst]
.bob:
    test edi, edi
    jz .bob_done
    movss xmm0, [rsi+INST_BOB]
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    je .bob_next
    movss xmm0, [g_time]
    mulss xmm0, [f_bob_rate]
    addss xmm0, [rsi+INST_PHASE]
    call f_sin
    mulss xmm0, [rsi+INST_BOB]
    addss xmm0, [rsi+INST_BASEY]
    movss [rsi+INST_Y], xmm0
.bob_next:
    add rsi, INST_SIZE
    dec edi
    jmp .bob
.bob_done:

    ; ---- move marker: shrinks onto the click point, then hides
    mov rax, [marker_ptr]
    movss xmm0, [marker_t]
    subss xmm0, [frame_dt]
    movss [marker_t], xmm0
    xorps xmm1, xmm1
    comiss xmm0, xmm1
    ja .marker_on
    or dword [rax+INST_FLAGS], FLAG_HIDDEN
    jmp .marker_done
.marker_on:
    mulss xmm0, [f_marker_k]
    addss xmm0, [f_one]
    movss [rax+INST_SCALE], xmm0
.marker_done:

    ; ---- camera: follows the player unless panned (Y re-locks)
    mov eax, [g_camlock_toggle]
    xor eax, 1
    mov [camlock], eax
    cmp dword [g_con_open], 0           ; typing in the console: no camera keys
    jne .cam_follow
    call GetForegroundWindow
    cmp rax, [g_hwnd]
    jne .cam_follow
%macro PAN 3
    mov ecx, %1
    call GetAsyncKeyState
    test ax, 0x8000
    jz %%skip
    movss xmm3, [f_pan_speed]
    mulss xmm3, [frame_dt]
    movss xmm0, [g_cam+%2]
    %3 xmm0, xmm3
    movss [g_cam+%2], xmm0
    mov dword [g_camlock_toggle], 1
    mov dword [camlock], 0
%%skip:
%endmacro
    PAN 0x25, 0, subss                  ; left
    PAN 0x27, 0, addss                  ; right
    PAN 0x26, 8, subss                  ; up
    PAN 0x28, 8, addss                  ; down
    mov ecx, 0x20
    call GetAsyncKeyState
    test ax, 0x8000
    jz .cam_follow
    mov dword [camlock], 1
.cam_follow:
    cmp dword [camlock], 0
    je .cam_clamp
    mov rbx, [g_ships+SH_INST]
    movss xmm2, [f_cam_follow]
    mulss xmm2, [frame_dt]
    minss xmm2, [f_one]
    movss xmm0, [rbx+INST_X]
    subss xmm0, [g_cam]
    mulss xmm0, xmm2
    addss xmm0, [g_cam]
    movss [g_cam], xmm0
    movss xmm0, [rbx+INST_Z]
    subss xmm0, [g_cam+8]
    mulss xmm0, xmm2
    addss xmm0, [g_cam+8]
    movss [g_cam+8], xmm0
.cam_clamp:
    movss xmm0, [g_cam]
    movss xmm1, [f_cam_lim]
    call f_clampsym
    movss [g_cam], xmm0
    movss xmm0, [g_cam+8]
    movss xmm1, [f_cam_lim]
    call f_clampsym
    movss [g_cam+8], xmm0
    EPILOGUE

section .data
align 16
abs_mask dd 0x7fffffff, 0x7fffffff, 0x7fffffff, 0x7fffffff
