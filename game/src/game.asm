; KINCORE game state: scene instances, player ship movement, camera.
%include "macros.inc"

extern g_width, g_height, g_hwnd
extern g_rclick, g_click_x, g_click_y, g_camlock_toggle
extern GetAsyncKeyState, GetForegroundWindow
extern asset_blob

global game_init, game_update
global g_inst, g_ninst, g_cam, g_time, g_so

; ---- tuning (world units, seconds, radians)
section .data
align 16
f_zero      dd 0.0
f_half      dd 0.5
f_one       dd 1.0
f_two       dd 2.0
f_pi        dd 3.14159265
f_2pi       dd 6.28318531
f_design_w  dd 1920.0
f_view_ppu  dd 30.0         ; px per world unit at 1920 wide (matches the concept camera)
f_sinp      dd 0.81915204   ; sin 55
f_map_lim   dd 78.0
f_cam_lim   dd 70.0
f_pan_speed dd 36.0
f_cam_follow dd 6.0
f_bob_rate  dd 1.6
f_marker_t  dd 0.7
f_marker_k  dd 0.6
f_cam_x0    dd 1.5          ; first frame = the concept mock's framing
f_cam_z0    dd -2.5
; Warships-style inertia: the hull turns slowly and momentum carries it
f_max_speed dd 9.0
f_turn_rate dd 1.9          ; rad/s
f_accel_k   dd 1.4          ; how fast velocity bends toward the nose (drift)
f_decel     dd 7.0          ; braking, units/s^2 (sets the arrival slowdown)
f_arrive    dd 0.6
f_min_align dd 0.15
f_stop_v2   dd 0.04

section .bss
g_inst      resb INST_SIZE*MAX_INST
g_ninst     resd 1
g_cam       resd 4
g_time      resd 1
g_so        resd 1
player_ptr  resq 1
marker_ptr  resq 1
selring_ptr resq 1
frame_dt    resd 1
tgt_x       resd 1
tgt_z       resd 1
vel_x       resd 1
vel_z       resd 1
moving      resd 1
marker_t    resd 1
camlock     resd 1
tmp         resd 4

section .text

; ---------------------------------------------------------------- x87 helpers
; xmm0 -> sin(xmm0)
f_sin:
    sub rsp, 24
    movss [rsp], xmm0
    fld dword [rsp]
    fsin
    fstp dword [rsp]
    movss xmm0, [rsp]
    add rsp, 24
    ret
; atan2(y = xmm0, x = xmm1) -> xmm0
f_atan2:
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
; wrap xmm0 into [-pi, pi]
f_wrap:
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
; clamp xmm0 to [-xmm1, xmm1]
f_clampsym:
    minss xmm0, xmm1
    xorps xmm2, xmm2
    subss xmm2, xmm1
    maxss xmm0, xmm2
    ret

; ---------------------------------------------------------------- init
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

    lea rdi, [g_inst]
    mov eax, [rbx+KM_PLAYER]
    imul eax, eax, INST_SIZE
    lea rax, [rdi+rax]
    mov [player_ptr], rax
    mov eax, [rbx+KM_MARKER]
    imul eax, eax, INST_SIZE
    lea rax, [rdi+rax]
    mov [marker_ptr], rax
    mov eax, [rbx+KM_SELRING]
    imul eax, eax, INST_SIZE
    lea rax, [rdi+rax]
    mov [selring_ptr], rax

    movss xmm0, [f_cam_x0]
    movss [g_cam], xmm0
    xorps xmm0, xmm0
    movss [g_cam+4], xmm0
    movss xmm0, [f_cam_z0]
    movss [g_cam+8], xmm0

    ; px per world unit, scaled so any window shows the same framing as 1920
    cvtsi2ss xmm0, dword [g_width]
    mulss xmm0, [f_view_ppu]
    divss xmm0, [f_design_w]
    movss [g_so], xmm0

    mov rax, [player_ptr]
    movss xmm0, [rax+INST_X]
    movss [tgt_x], xmm0
    movss xmm0, [rax+INST_Z]
    movss [tgt_z], xmm0
    EPILOGUE

; ---------------------------------------------------------------- update
; void game_update(float dt)
game_update:
    PROLOGUE
    movss [frame_dt], xmm0
    movss xmm1, [g_time]
    addss xmm1, xmm0
    movss [g_time], xmm1

    ; ---- right-click: pick the ground point under the cursor
    cmp dword [g_rclick], 0
    je .no_click
    mov dword [g_rclick], 0
    ; gx = cam.x + (mx + 0.5 - W/2) / so
    cvtsi2ss xmm0, dword [g_click_x]
    addss xmm0, [f_half]
    cvtsi2ss xmm1, dword [g_width]
    mulss xmm1, [f_half]
    subss xmm0, xmm1
    divss xmm0, [g_so]
    addss xmm0, [g_cam]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [tgt_x], xmm0
    ; gz = cam.z + (my + 0.5 - H/2) / (so * sin55)
    cvtsi2ss xmm0, dword [g_click_y]
    addss xmm0, [f_half]
    cvtsi2ss xmm1, dword [g_height]
    mulss xmm1, [f_half]
    subss xmm0, xmm1
    movss xmm1, [g_so]
    mulss xmm1, [f_sinp]
    divss xmm0, xmm1
    addss xmm0, [g_cam+8]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [tgt_z], xmm0
    mov dword [moving], 1
    mov rax, [marker_ptr]
    movss xmm0, [tgt_x]
    movss [rax+INST_X], xmm0
    movss xmm0, [tgt_z]
    movss [rax+INST_Z], xmm0
    and dword [rax+INST_FLAGS], ~FLAG_HIDDEN
    movss xmm0, [f_marker_t]
    movss [marker_t], xmm0
.no_click:

    ; ---- player ship: inertia steering toward the target
    mov rbx, [player_ptr]
    xorps xmm5, xmm5                    ; desired speed (0 when idle -> coast to a stop)
    cmp dword [moving], 0
    je .apply_vel
    movss xmm0, [tgt_x]
    subss xmm0, [rbx+INST_X]
    movss [tmp], xmm0                   ; dx
    movss xmm1, [tgt_z]
    subss xmm1, [rbx+INST_Z]
    movss [tmp+4], xmm1                 ; dz
    mulss xmm0, xmm0
    mulss xmm1, xmm1
    addss xmm0, xmm1
    sqrtss xmm0, xmm0
    movss [tmp+8], xmm0                 ; dist
    comiss xmm0, [f_arrive]
    ja .steer
    mov dword [moving], 0
    jmp .apply_vel
.steer:
    ; desired yaw = atan2(-dx, -dz); turn toward it at a limited rate
    xorps xmm0, xmm0
    subss xmm0, [tmp]
    xorps xmm1, xmm1
    subss xmm1, [tmp+4]
    call f_atan2
    subss xmm0, [rbx+INST_YAW]
    call f_wrap
    movss [tmp+12], xmm0                ; heading error
    movss xmm1, [f_turn_rate]
    mulss xmm1, [frame_dt]
    call f_clampsym
    addss xmm0, [rbx+INST_YAW]
    call f_wrap
    movss [rbx+INST_YAW], xmm0
    ; desired speed = min(max, sqrt(2*decel*dist)) * max(cos(err), min_align)
    movss xmm5, [tmp+8]
    mulss xmm5, [f_decel]
    mulss xmm5, [f_two]
    sqrtss xmm5, xmm5
    minss xmm5, [f_max_speed]
    movss xmm0, [tmp+12]                ; cos(err) = sin(err + pi/2)
    movss xmm1, [f_pi]
    mulss xmm1, [f_half]
    addss xmm0, xmm1
    movss [tmp+12], xmm5
    call f_sin
    movss xmm5, [tmp+12]
    maxss xmm0, [f_min_align]
    mulss xmm5, xmm0

.apply_vel:
    ; nose direction = (-sin yaw, -cos yaw); velocity bends toward nose*speed
    movss [tmp+12], xmm5
    movss xmm0, [rbx+INST_YAW]
    call f_sin
    movss [tmp], xmm0                   ; sin
    movss xmm0, [rbx+INST_YAW]
    movss xmm1, [f_pi]
    mulss xmm1, [f_half]
    addss xmm0, xmm1
    call f_sin
    movss [tmp+4], xmm0                 ; cos
    movss xmm5, [tmp+12]
    movss xmm2, [f_accel_k]
    mulss xmm2, [frame_dt]
    minss xmm2, [f_one]                 ; blend factor
    ; vx += (-sin*speed - vx) * k
    xorps xmm0, xmm0
    subss xmm0, [tmp]
    mulss xmm0, xmm5
    subss xmm0, [vel_x]
    mulss xmm0, xmm2
    addss xmm0, [vel_x]
    movss [vel_x], xmm0
    xorps xmm0, xmm0
    subss xmm0, [tmp+4]
    mulss xmm0, xmm5
    subss xmm0, [vel_z]
    mulss xmm0, xmm2
    addss xmm0, [vel_z]
    movss [vel_z], xmm0
    ; pos += v * dt (kept inside the map)
    movss xmm0, [vel_x]
    mulss xmm0, [frame_dt]
    addss xmm0, [rbx+INST_X]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [rbx+INST_X], xmm0
    movss xmm0, [vel_z]
    mulss xmm0, [frame_dt]
    addss xmm0, [rbx+INST_Z]
    movss xmm1, [f_map_lim]
    call f_clampsym
    movss [rbx+INST_Z], xmm0

    ; selection ring follows the player on the ground
    mov rax, [selring_ptr]
    movss xmm0, [rbx+INST_X]
    movss [rax+INST_X], xmm0
    movss xmm0, [rbx+INST_Z]
    movss [rax+INST_Z], xmm0

    ; ---- hover bob for everything that floats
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

    ; ---- camera
    mov eax, [g_camlock_toggle]
    mov [camlock], eax
    call GetForegroundWindow
    cmp rax, [g_hwnd]
    jne .cam_follow
    movss xmm3, [f_pan_speed]
    mulss xmm3, [frame_dt]
    mov ecx, 0x25                       ; VK_LEFT
    call GetAsyncKeyState
    test ax, 0x8000
    jz .k_right
    movss xmm3, [f_pan_speed]
    mulss xmm3, [frame_dt]
    movss xmm0, [g_cam]
    subss xmm0, xmm3
    movss [g_cam], xmm0
    mov dword [g_camlock_toggle], 0
.k_right:
    mov ecx, 0x27
    call GetAsyncKeyState
    test ax, 0x8000
    jz .k_up
    movss xmm3, [f_pan_speed]
    mulss xmm3, [frame_dt]
    movss xmm0, [g_cam]
    addss xmm0, xmm3
    movss [g_cam], xmm0
    mov dword [g_camlock_toggle], 0
.k_up:
    mov ecx, 0x26
    call GetAsyncKeyState
    test ax, 0x8000
    jz .k_down
    movss xmm3, [f_pan_speed]
    mulss xmm3, [frame_dt]
    movss xmm0, [g_cam+8]
    subss xmm0, xmm3
    movss [g_cam+8], xmm0
    mov dword [g_camlock_toggle], 0
.k_down:
    mov ecx, 0x28
    call GetAsyncKeyState
    test ax, 0x8000
    jz .k_space
    movss xmm3, [f_pan_speed]
    mulss xmm3, [frame_dt]
    movss xmm0, [g_cam+8]
    addss xmm0, xmm3
    movss [g_cam+8], xmm0
    mov dword [g_camlock_toggle], 0
.k_space:
    mov ecx, 0x20
    call GetAsyncKeyState
    test ax, 0x8000
    jz .cam_follow
    mov dword [camlock], 1
.cam_follow:
    cmp dword [camlock], 0
    je .cam_clamp
    ; ease toward the player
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
