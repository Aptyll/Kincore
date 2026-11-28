// KINCORE shaders (HLSL, compiled at startup by d3dcompiler_47.dll).
//
// This is a GPU port of concept-art/lowpoly-blockforge/src/engine.js (render)
// and world.js (makeGround). Keep the two in step: the concept renderer is the
// visual spec. Pipeline per frame, all at 2x supersample:
//   1. vs/ps_shadow  : project every caster along the key light onto y=0 -> mask
//   2. vs/ps_scene   : flat colour per face (4-band ramp) + object/face/depth ids
//   3. vs_full/ps_comp: ground shader where no object, ink outline, rim, crease
//   4. vs_full/ps_down: 2x2 box downsample into the back buffer

cbuffer Frame : register(b0)
{
    float3 camT;  float sx;     // camera target; clip x per world unit
    float  sy;    float sinP;   float cosP;  float unit;  // unit = SS px per 1920-design px
    float2 ssSize; float sc;    float time;  // supersampled size; SS px per world unit
    float2 outSize; float ssf;  float pad0;
};

cbuffer Obj : register(b1)
{
    float3 oPos;  float oC;
    float  oS;    float oScale; uint oTeam; uint oId;
    uint   oFlags; float3 pad1;
};

// ramps: deck terrain hull dark blue red amber violet; each shadow/side/face/top/LIGHT
#define RGB(h) float3(((h) >> 16 & 255) / 255.0, ((h) >> 8 & 255) / 255.0, ((h) & 255) / 255.0)
static const float3 PAL[40] = {
    RGB(0x151A26), RGB(0x1B212F), RGB(0x222938), RGB(0x2A3244), RGB(0x394258),
    RGB(0x1F2533), RGB(0x293142), RGB(0x343E52), RGB(0x434E67), RGB(0x5A6684),
    RGB(0x343B4B), RGB(0x4D566A), RGB(0x6F7A92), RGB(0x9CA8BF), RGB(0xD5DCEA),
    RGB(0x181C25), RGB(0x212632), RGB(0x2B3140), RGB(0x373E50), RGB(0x4A5266),
    RGB(0x0B2257), RGB(0x1546A8), RGB(0x2264DB), RGB(0x3B8BFF), RGB(0x8CCBFF),
    RGB(0x560D19), RGB(0xA11B29), RGB(0xD9302E), RGB(0xFF5A45), RGB(0xFFA48C),
    RGB(0x5E3C0E), RGB(0xA86812), RGB(0xE39420), RGB(0xFFBE3D), RGB(0xFFE08A),
    RGB(0x2E1D5C), RGB(0x5338B0), RGB(0x7B5CE6), RGB(0xA48BFF), RGB(0xD9CCFF)
};
static const float3 INK    = RGB(0x06080F);
static const float3 VOIDC  = RGB(0x090C17);
static const float3 NEBULA = RGB(0x1A1533);
static const float3 WHITE  = RGB(0xF2F5FA);
// key light from upper-left-front: normalize(-0.5, 0.85, 0.35)
static const float3 LIGHT = float3(-0.477818, 0.812291, 0.334473);

float3 pal(uint ramp, uint step) { return PAL[ramp * 5 + step]; }
uint teamRamp(uint team) { return team == 1 ? 4 : team == 2 ? 5 : team == 3 ? 7 : 6; }

float3 worldPos(float3 p)
{
    return oPos + float3(p.x * oC + p.z * oS, p.y, -p.x * oS + p.z * oC) * oScale;
}
float4 toClip(float3 w, out float d)
{
    float3 v = w - camT;
    float ux = v.x;
    float uy = v.y * cosP - v.z * sinP;
    d = -v.y * sinP - v.z * cosP;
    return float4(ux * sx, uy * sy, d * 0.0025 + 0.5, 1);
}

// ------------------------------------------------------------------ scene
struct VSIn  { float3 p : POSITION; float3 n : NORMAL; uint mat : MAT; uint face : FACE; };
struct VSOut { float4 pos : SV_Position; nointerpolation float3 col : COLOR; float depth : DEPTH; nointerpolation float face : FACEID; };

VSOut vs_scene(VSIn i)
{
    VSOut o;
    float3 w = worldPos(i.p);
    o.pos = toClip(w, o.depth);
    float3 n = float3(i.n.x * oC + i.n.z * oS, i.n.y, -i.n.x * oS + i.n.z * oC);
    float l = dot(n, LIGHT);
    uint band = l > 0.7 ? 3 : l > 0.42 ? 2 : l > 0.12 ? 1 : 0;
    uint m = i.mat;
    float3 c;
    if (m < 8)        c = pal(m, band);
    else if (m == 8)  c = pal(teamRamp(oTeam), band);
    else if (m == 16) c = pal(teamRamp(oTeam), 4);
    else if (m == 17) c = WHITE;
    else if (m == 18) c = pal(6, 4);
    else if (m == 19) c = pal(7, 4);
    else if (m == 20) c = pal(4, 4);
    else if (m == 21) c = pal(5, 4);
    else              c = INK;
    o.col = c;
    o.face = (float)i.face;
    return o;
}

struct SceneOut { float4 c : SV_Target0; float4 id : SV_Target1; };
SceneOut ps_scene(VSOut i)
{
    SceneOut o;
    o.c = float4(i.col, 1);
    o.id = float4((float)oId, i.face, i.depth, (float)(oFlags + oTeam * 16));
    return o;
}

// ------------------------------------------------------------------ shadow
float4 vs_shadow(VSIn i) : SV_Position
{
    float3 w = worldPos(i.p);
    float t = w.y / LIGHT.y;
    float3 g = float3(w.x - LIGHT.x * t, 0, w.z - LIGHT.z * t);
    float d;
    return toClip(g, d);
}
float4 ps_shadow() : SV_Target { return float4(1, 1, 1, 1); }

// ------------------------------------------------------------------ fullscreen
float4 vs_full(uint id : SV_VertexID) : SV_Position
{
    float2 uv = float2((id << 1) & 2, id & 2);
    return float4(uv * float2(2, -2) + float2(-1, 1), 0, 1);
}

// ------------------------------------------------------------------ world.js: deck shader
static const float2 LTOP[6] = { float2(-62, 50), float2(-66, 40), float2(-66, -56), float2(-56, -66), float2(40, -66), float2(50, -62) };
static const float2 LBOT[6] = { float2(-50, 62), float2(-40, 66), float2(56, 66), float2(66, 56), float2(66, -40), float2(62, -50) };
static const float2 LMID0 = float2(-52, 52);
static const float2 LMID1 = float2(52, -52);
static const float RIVER_JOG[8] = { 0, 1.5, -1, 0.5, -1.5, 1, -0.5, 1.5 };
#define LANE_HALF 5.0
#define RIVER_HALF 4.6
#define MAP_HALF 80.0

uint hashu(int x, int y)
{
    uint h = (uint)x * 374761393u + (uint)y * 668265263u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return h ^ (h >> 16);
}
float hash(int x, int y) { return (float)hashu(x, y) / 4294967296.0; }

float segDist(float2 p, float2 a, float2 b)
{
    float2 v = b - a;
    float t = saturate(dot(p - a, v) / dot(v, v));
    return length(p - (a + v * t));
}
float laneDist(float2 p)
{
    float d = segDist(p, LMID0, LMID1);
    [unroll] for (int i = 0; i < 5; i++)
    {
        d = min(d, segDist(p, LTOP[i], LTOP[i + 1]));
        d = min(d, segDist(p, LBOT[i], LBOT[i + 1]));
    }
    return d;
}
float riverDist(float2 p)
{
    float s = (p.x + p.y) / 2;
    int j = (int)floor(s / 22);
    int k = ((j % 8) + 8) % 8;
    return abs((p.x - p.y) / 1.41421356 - RIVER_JOG[k]);
}
bool inArena(float2 p)
{
    if (abs(p.x) > MAP_HALF || abs(p.y) > MAP_HALF) return false;
    if (abs(p.x - p.y) > 2 * MAP_HALF - 34) return false;
    return true;
}
bool isDeck(float2 p)
{
    if (!inArena(p)) return false;
    if (riverDist(p) < RIVER_HALF) return laneDist(p) < LANE_HALF - 0.6;
    return true;
}
float deckThickness(float2 p) { return riverDist(p) < RIVER_HALF + 0.01 ? 0.9 : 2.6; }

float3 deckColor(float2 p, bool sh)
{
    const float plate = 2;
    float ld = laneDist(p);
    bool onLane = ld < LANE_HALF;
    int gx = (int)floor(p.x / plate), gz = (int)floor(p.y / plate);
    float fx = p.x / plate - gx, fz = p.y / plate - gz;
    int px4 = (int)floor(p.x / (plate * 3)), pz4 = (int)floor(p.y / (plate * 3));
    float h = hash(px4, pz4), h2 = hash(gx, gz);
    float3 c;
    if (onLane)
    {
        c = h > 0.75 ? pal(0, 2) : pal(0, 3);
        if (ld > LANE_HALF - 0.35) c = pal(0, 4);
        else if (ld > LANE_HALF - 0.55) c = pal(0, 1);
        if (ld < 0.13)
        {
            float along = frac((p.x - p.y) / 2.4);
            if (along < 0.12) c = lerp(pal(0, 3), (p.x - p.y < 0) ? pal(4, 2) : pal(5, 2), 0.55);
        }
    }
    else
    {
        c = h > 0.8 ? pal(0, 1) : pal(0, 0);
        if (h2 < 0.035)
        {
            int sl = (int)floor(fx * 8);
            if ((sl % 2) == 1 && sl < 7 && fz > 0.25 && fz < 0.75) c = pal(3, 0);
        }
    }
    const float seam = 0.03;
    float pfx = p.x / (plate * 3) - px4, pfz = p.y / (plate * 3) - pz4;
    if (pfx < seam * 0.7 || pfz < seam * 0.7) c = lerp(c, INK, 0.6);
    else if (fx < seam || fz < seam) c = lerp(c, INK, onLane ? 0.3 : 0.22);
    if (onLane && fx > 0.07 && fx < 0.12 && fz > 0.07 && fz < 0.12) c = pal(0, 4);
    float rd = riverDist(p);
    if (rd < RIVER_HALF + 0.3 && rd >= RIVER_HALF && !onLane) c = pal(1, 2);
    if (sh) c = lerp(c, INK, 0.55);
    return c;
}

float3 voidColor(float2 s)
{
    int ix = (int)floor(s.x), iy = (int)floor(s.y);
    float h = hash(ix * 3 + 11, iy * 5 + 7);
    if (h > 0.9965) return h > 0.9993 ? WHITE : pal(4, 4) * 0.6;
    float n = sin(s.x * 0.004 + s.y * 0.006) + sin(s.x * 0.0021 - s.y * 0.0047 + 1.3);
    return n > 1.1 ? NEBULA : n > 0.55 ? lerp(VOIDC, NEBULA, 0.5) : VOIDC;
}

float3 ground(float2 p, float2 screen, bool sh)
{
    if (isDeck(p)) return deckColor(p, sh);
    // breach: look for the deck's front wall below the plane
    float tanP = sinP / cosP;
    [loop] for (float t = 0.04; t < 2.7; t += 0.04)
    {
        float2 q = float2(p.x, p.y - t / tanP);
        if (isDeck(q))
        {
            if (t > deckThickness(q)) break;
            float3 c = t < 0.16 ? pal(1, 3) : t < 0.75 ? pal(1, 1) : pal(1, 0);
            if (t > 0.75 && t < 0.85) c = pal(3, 0);
            return c;
        }
    }
    // the void is a far backdrop: slight parallax so the camera pan reads
    return voidColor(screen + camT.xz * float2(1, sinP) * (sc / ssf) * 0.25);
}

// ------------------------------------------------------------------ composite
Texture2D<float4> tCol    : register(t0);
Texture2D<float4> tId     : register(t1);
Texture2D<float4> tShadow : register(t2);

bool inside(int2 q) { return q.x >= 0 && q.y >= 0 && q.x < (int)ssSize.x && q.y < (int)ssSize.y; }

float4 ps_comp(float4 pos : SV_Position) : SV_Target
{
    int2 xy = int2(pos.xy);
    float4 me = tId.Load(int3(xy, 0));
    if (me.x < 0.5)
    {
        float2 g = float2(camT.x + (pos.x - ssSize.x * 0.5) / sc,
                          camT.z + (pos.y - ssSize.y * 0.5) / (sc * sinP));
        bool sh = tShadow.Load(int3(xy, 0)).r > 0.5;
        return float4(ground(g, pos.xy / ssf, sh), 1);
    }
    float3 col = tCol.Load(int3(xy, 0)).rgb;
    uint fl = (uint)me.w;
    uint flags = fl & 15, team = fl >> 4;
    const float EPS = 0.6;
    int OW = max(1, (int)round(2.6 * unit));
    int RW = max(1, (int)round(3.2 * unit));

    // ink outline: any tap that lands on something farther (or nothing)
    if ((flags & 2) == 0)
    {
        [loop] for (int k = 0; k < 24; k++)
        {
            float r = k < 16 ? OW : OW * 0.5;
            float a = k < 16 ? k / 16.0 * 6.2831853 : (k - 16) / 8.0 * 6.2831853;
            int2 q = xy + int2(round(cos(a) * r), round(sin(a) * r));
            if (!inside(q)) continue;
            float4 o = tId.Load(int3(q, 0));
            bool far;
            if (o.x < 0.5) far = true;
            else if (abs(o.x - me.x) < 0.5) far = o.z - me.z > EPS * 1.5;
            else far = o.z - me.z > EPS * 0.35;
            if (far) return float4(INK, 1);
        }
    }
    // rim light: one tap toward the back light (down-right)
    if ((flags & 1) == 0)
    {
        int2 q = xy + int2(round(0.62 * (OW + RW)), round(0.78 * (OW + RW)));
        if (inside(q))
        {
            float4 o = tId.Load(int3(q, 0));
            bool far = o.x < 0.5 || (abs(o.x - me.x) >= 0.5 && o.z - me.z > EPS * 0.35);
            if (far) return float4(pal(teamRamp(team), 4), 1);
        }
    }
    // crease: hairline where facets of one object meet
    int2 qr = int2(min(xy.x + 1, (int)ssSize.x - 1), xy.y);
    int2 qd = int2(xy.x, min(xy.y + 1, (int)ssSize.y - 1));
    float4 a = tId.Load(int3(qr, 0)), b = tId.Load(int3(qd, 0));
    if ((abs(a.x - me.x) < 0.5 && abs(a.y - me.y) > 0.5) || (abs(b.x - me.x) < 0.5 && abs(b.y - me.y) > 0.5))
        col = lerp(col, INK, 0.22);
    return float4(col, 1);
}

// ------------------------------------------------------------------ downsample
Texture2D<float4> tComp : register(t0);
float4 ps_down(float4 pos : SV_Position) : SV_Target
{
    int2 p = int2(pos.xy) * (int)ssf;
    if (ssf < 1.5) return float4(tComp.Load(int3(p, 0)).rgb, 1);
    float3 c = tComp.Load(int3(p, 0)).rgb + tComp.Load(int3(p + int2(1, 0), 0)).rgb
             + tComp.Load(int3(p + int2(0, 1), 0)).rgb + tComp.Load(int3(p + int2(1, 1), 0)).rgb;
    return float4(c * 0.25, 1);
}

// ------------------------------------------------------------------ HUD
// Screen-space quads in output pixels. Flat rectangles sample the atlas's
// solid white cell; text samples glyph coverage. Alpha steps are chosen by
// the HUD code (style guide: 25 / 50 / 100%).
struct UIIn  { float2 p : POSITION; float2 uv : TEXCOORD; float4 c : COLOR; };
struct UIOut { float4 pos : SV_Position; float2 uv : TEXCOORD; float4 c : COLOR; };
UIOut vs_ui(UIIn i)
{
    UIOut o;
    o.pos = float4(i.p.x / outSize.x * 2 - 1, 1 - i.p.y / outSize.y * 2, 0, 1);
    o.uv = i.uv;
    o.c = i.c;
    return o;
}
Texture2D<float> tFont : register(t0);
SamplerState sLinear : register(s0);
float4 ps_ui(UIOut i) : SV_Target
{
    float a = tFont.Sample(sLinear, i.uv);
    return float4(i.c.rgb, i.c.a * a);
}
