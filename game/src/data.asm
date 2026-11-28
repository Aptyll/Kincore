; KINCORE embedded data: baked meshes/scene and shader source.
%include "macros.inc"
global asset_blob, hlsl_src, hlsl_len, font_blob

section .rdata align=16
asset_blob:
    incbin "assets/kincore.kmsh"
align 16
font_blob:
    incbin "assets/kincore.kfnt"
align 16
hlsl_src:
    incbin "src/kincore.hlsl"
hlsl_end:
align 8
hlsl_len dq hlsl_end - hlsl_src
