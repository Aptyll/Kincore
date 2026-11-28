// KINCORE asset baker.
//
// The concept renderer in concept-art/lowpoly-blockforge/src is the visual spec,
// and its ship/world builders (engine.js, ships.js, world.js) are the single
// source of truth for geometry. This tool runs those builders in Node and
// writes one flat binary (assets/kincore.kmsh) that the assembly engine
// embeds with `incbin`. No geometry is hand-copied, so the game and the
// concept art can never drift apart.
//
// usage: node tools/bake.js [out.kmsh]
//
// File layout (little endian, all offsets from file start):
//   0  char[4] 'KMSH'
//   4  u32 meshCount
//   8  u32 instCount
//  12  u32 vertCount
//  16  u32 playerInstance
//  20  u32 markerInstance
//  24  u32 meshTableOffset   -> meshCount x { u32 firstVertex, u32 vertexCount }
//  28  u32 instTableOffset   -> instCount x Instance (48 bytes, see INSTANCE below)
//  32  u32 vertOffset        -> vertCount x Vertex (32 bytes)
//  36  u32 selRingInstance
//  40  u32 enemy, boltFirst, boltCount, sparkFirst, sparkCount, debrisFirst, debrisCount, beam, enemyRing
//
// Vertex (32 bytes): f32 px,py,pz, f32 nx,ny,nz, u32 material, u32 faceId
// Instance (48 bytes): u32 mesh, u32 team, u32 flags, f32 x,y,z, f32 yaw,
//   f32 scale, f32 baseY, f32 bobPhase, f32 bobAmp, u32 pad
//
// Material codes (see game/src/kincore.hlsl):
//   0..7 lit ramp: deck terrain hull dark blue red amber violet
//   8 paint (team ramp)   16 glow (team LIGHT)  17 glowHot (white)
//   18 amberGlow 19 violetGlow 20 blueGlow 21 redGlow 22 ink (decal borders)
// Teams: 0 neutral (amber), 1 blue, 2 red, 3 violet
// Flags: 1 noRim, 2 noOutline, 4 noShadow, 8 hidden
'use strict';
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const SPEC = path.resolve(__dirname, '../../concept-art/lowpoly-blockforge/src');
const ctx = { Math, console };
ctx.window = ctx;
vm.createContext(ctx);
for (const f of ['engine.js', 'ships.js', 'world.js']) {
  vm.runInContext(fs.readFileSync(path.join(SPEC, f), 'utf8'), ctx, { filename: f });
}
const K = ctx.K;
const S3 = K.ships;

const MAT = {
  deck: 0, terrain: 1, hull: 2, dark: 3, blue: 4, red: 5, amber: 6, violet: 7,
  paint: 8, glow: 16, glowHot: 17, amberGlow: 18, violetGlow: 19, blueGlow: 20, redGlow: 21, ink: 22,
};
const TEAM = { neutral: 0, blue: 1, red: 2, violet: 3 };
const F = { noRim: 1, noOutline: 2, noShadow: 4, hidden: 8 };

// ------------------------------------------------------------ mesh library
const meshes = []; // { key, verts: [] }
const meshIndex = new Map();
function addMesh(m) {
  const verts = [];
  let faceId = 0;
  for (const f of m.faces) {
    faceId++;
    const mat = MAT[f.mat];
    if (mat === undefined) throw new Error('unknown material ' + f.mat);
    for (let i = 1; i < f.v.length - 1; i++) {
      for (const p of [f.v[0], f.v[i], f.v[i + 1]]) verts.push([p[0], p[1], p[2], f.n[0], f.n[1], f.n[2], mat, faceId]);
    }
  }
  const key = JSON.stringify(verts);
  if (meshIndex.has(key)) return meshIndex.get(key);
  meshes.push({ verts });
  meshIndex.set(key, meshes.length - 1);
  return meshes.length - 1;
}

// ------------------------------------------------------------ scene
// Mirrors the object list in gameplay.html so the first frame of the game
// can be compared 1:1 against images/gameplay.png.
const insts = [];
function add(mesh, team, x, y, z, yaw = 0, extra = {}) {
  const o = {
    mesh: addMesh(mesh), team: TEAM[team], flags: 0, x, y, z, yaw,
    scale: extra.scale || 1, bobAmp: extra.bobAmp || 0, bobPhase: insts.length * 1.37,
  };
  if (extra.noRim) o.flags |= F.noRim;
  if (extra.noOutline) o.flags |= F.noOutline;
  if (extra.noShadow) o.flags |= F.noShadow;
  if (extra.hidden) o.flags |= F.hidden;
  insts.push(o);
  return insts.length - 1;
}
const toward = (a, b) => K.yawTo(b[0] - a[0], b[1] - a[1]);

const mach = [[-22, 0, 6, 5, 1], [-31, -5, 5, 6, 2], [-24, 13, 4, 3, 3], [0, -17, 6, 4, 4], [-8, -22, 5, 4, 5], [10, -22, 6, 4, 6], [-15, -25, 4, 3, 13],
  [20, 2, 6, 5, 7], [27, -8, 5, 6, 8], [23, 12, 5, 4, 9], [31, 4, 3, 4, 12], [2, 15, 6, 4, 10], [-6, 16.5, 4, 3, 11]];
for (const [x, z, w, d, seed] of mach) add(S3.machinery(seed, w, d, 2.0), 'neutral', x, 0, z, 0, { noRim: true });
for (const sgn of [-1, 1]) {
  const c = [sgn * 3.11, sgn * 3.11], dir = [0.7071, -0.7071];
  add(S3.rail(11), 'neutral', c[0] - dir[0] * 5.5, 0, c[1] - dir[1] * 5.5, (3 * Math.PI) / 4, { noRim: true });
}
add(S3.bastion(), 'red', 12, 0, -12, K.yawTo(-1, 0.75));
add(S3.bastion(), 'blue', -12, 0, 12, K.yawTo(1, -1));
add(S3.crawler(), 'neutral', -21.5, 0.6, -8.4, K.yawTo(1, 0.4), { scale: 1.35, bobAmp: 0.05 });
add(S3.crawler(), 'neutral', -18.6, 0.6, -10.2, K.yawTo(0.6, 1), { scale: 1.35, bobAmp: 0.05 });
add(S3.crawler(), 'neutral', -22.4, 0.6, -11.8, K.yawTo(1, 1), { scale: 1.35, bobAmp: 0.05 });

// ---- 1v1 combat prototype: the player's Lancer against one AI Razor.
const HOVER = 1.5, BOB = 0.12;
const player = add(S3.lancer(), 'blue', -8, HOVER, 4, toward([-8, 4], [6, -6]), { bobAmp: BOB });
const enemy = add(S3.razor(), 'red', 6, HOVER + 0.2, -6, toward([6, -6], [-8, 4]), { bobAmp: BOB });

// ---- UI-in-world meshes (flat ground decals, emissive white, ink outlined)
// Move marker: octagon ring + 4 chevrons converging on the click point.
// Decals are not outlined by the edge pass (they are too thin); instead each
// white stroke sits on a wider ink stroke, like the concept's 2D overlay.
function ringMesh(r, w, n, rot, h, mat = 'glowHot', m = K.mesh()) {
  const o = K.ngon(0, 0, r + w / 2, n, rot), i = K.ngon(0, 0, r - w / 2, n, rot);
  for (let k = 0; k < n; k++) {
    const j = (k + 1) % n;
    const quad = [o[k], o[j], i[j], i[k]];
    K.loft(m, quad, 0.01, quad, h, mat);
  }
  return m;
}
function markerMesh() {
  const m = ringMesh(1.0, 0.34, 8, Math.PI / 8, 0.03, 'ink');
  ringMesh(1.0, 0.14, 8, Math.PI / 8, 0.06, 'glowHot', m);
  for (let k = 0; k < 4; k++) {
    // chevron "V" pointing at the centre, built from two thin quads
    const c = K.mesh();
    const arm = (sx, g) => [[0, -g], [sx * (0.42 + g), 0.42 - g * 0.4], [sx * (0.42 + g), 0.62 + g], [0, 0.2 + g * 1.4]];
    K.loft(c, arm(1, 0.09), 0.01, arm(1, 0.09), 0.03, 'ink');
    K.loft(c, arm(-1, 0.09), 0.01, arm(-1, 0.09), 0.03, 'ink');
    K.loft(c, arm(1, 0), 0.03, arm(1, 0), 0.06, 'glowHot');
    K.loft(c, arm(-1, 0), 0.03, arm(-1, 0), 0.06, 'glowHot');
    K.translate(c, 0, 0, 1.35);
    K.rotY(c, (k * Math.PI) / 2);
    K.merge(m, c);
  }
  return m;
}
const marker = add(markerMesh(), 'neutral', 0, 0, 0, 0, { noRim: true, noOutline: true, noShadow: true, hidden: true });
// Player selection ring: 24-gon (the style guide's ring rule) with 4 notches.
function selRingMesh() {
  const m = ringMesh(2.9, 0.26, 24, 0, 0.02, 'ink');
  ringMesh(2.9, 0.1, 24, 0, 0.04, 'glowHot', m);
  for (let k = 0; k < 4; k++) {
    const t = K.mesh();
    K.box(t, -0.14, 0.01, 2.8, 0.14, 0.02, 3.6, 'ink');
    K.box(t, -0.06, 0.02, 2.9, 0.06, 0.04, 3.5, 'glowHot');
    K.rotY(t, (k * Math.PI) / 2 + Math.PI / 4);
    K.merge(m, t);
  }
  return m;
}
const selRing = add(selRingMesh(), 'neutral', insts[player].x, 0, insts[player].z, 0, { noRim: true, noOutline: true, noShadow: true });
// Attack-target ring: the same 24-gon in red, shown under whatever you attack.
function targetRingMesh() {
  const m = ringMesh(3.0, 0.26, 24, 0, 0.02, 'ink');
  ringMesh(3.0, 0.1, 24, 0, 0.04, 'redGlow', m);
  return m;
}
const enemyRing = add(targetRingMesh(), 'red', 0, 0, 0, 0, { noRim: true, noOutline: true, noShadow: true, hidden: true });

// ---- effect pools (hidden until the game spawns them; team set at spawn)
const FX = { noRim: true, noShadow: true, hidden: true };
function boltMesh() {
  const m = K.mesh();
  K.barrel(m, 0, 0, 0.8, -0.8, 0.16, 'glow', 6, 0.05);
  K.barrel(m, 0, 0, 0.5, -0.9, 0.07, 'glowHot', 6, 0.02);
  return m;
}
function sparkMesh() {
  const m = K.mesh();
  K.loft(m, K.ngon(0, 0, 0.55, 8), 0, K.ngon(0, 0, 0.001, 8), 0.7, 'glow');
  K.loft(m, K.ngon(0, 0, 0.55, 8), 0, K.ngon(0, 0, 0.001, 8), -0.7, 'glow');
  K.loft(m, K.ngon(0, 0, 0.3, 8, 0), 0.05, K.ngon(0, 0, 0.001, 8, 0), 0.9, 'glowHot');
  return m;
}
function debrisMesh(mat) { const m = K.mesh(); K.cbox(m, -0.22, -0.22, -0.22, 0.22, 0.22, 0.22, 0.06, mat); return m; }
function beamMesh(len) {
  const m = K.mesh();
  K.box(m, -0.22, -0.14, -len, 0.22, 0.14, 0, 'glow');
  K.box(m, -0.08, 0.14, -len, 0.08, 0.2, 0, 'glowHot');
  return m;
}
const BOLTS = 48, SPARKS = 16, DEBRIS = 24;
const boltFirst = insts.length;
for (let i = 0; i < BOLTS; i++) add(boltMesh(), 'blue', 0, 0, 0, 0, FX);
const sparkFirst = insts.length;
for (let i = 0; i < SPARKS; i++) add(sparkMesh(), 'blue', 0, 0, 0, 0, FX);
const debrisFirst = insts.length;
for (let i = 0; i < DEBRIS; i++) add(debrisMesh(i % 3 ? 'hull' : 'paint'), 'blue', 0, 0, 0, 0, { hidden: true, noShadow: true });
const beam = add(beamMesh(26), 'blue', 0, 0, 0, 0, FX);

// ------------------------------------------------------------ write
let vertCount = 0;
const table = meshes.map((m) => { const e = [vertCount, m.verts.length]; vertCount += m.verts.length; return e; });
const HDR = 80;
const meshOff = HDR, instOff = meshOff + meshes.length * 8, vertOff = instOff + insts.length * 48;
const buf = Buffer.alloc(vertOff + vertCount * 32);
buf.write('KMSH', 0, 'ascii');
buf.writeUInt32LE(meshes.length, 4);
buf.writeUInt32LE(insts.length, 8);
buf.writeUInt32LE(vertCount, 12);
buf.writeUInt32LE(player, 16);
buf.writeUInt32LE(marker, 20);
buf.writeUInt32LE(meshOff, 24);
buf.writeUInt32LE(instOff, 28);
buf.writeUInt32LE(vertOff, 32);
buf.writeUInt32LE(selRing, 36);
[enemy, boltFirst, BOLTS, sparkFirst, SPARKS, debrisFirst, DEBRIS, beam, enemyRing].forEach((v, i) => buf.writeUInt32LE(v, 40 + i * 4));
table.forEach(([a, b], i) => { buf.writeUInt32LE(a, meshOff + i * 8); buf.writeUInt32LE(b, meshOff + i * 8 + 4); });
insts.forEach((o, i) => {
  const p = instOff + i * 48;
  buf.writeUInt32LE(o.mesh, p); buf.writeUInt32LE(o.team, p + 4); buf.writeUInt32LE(o.flags, p + 8);
  [o.x, o.y, o.z, o.yaw, o.scale, o.y, o.bobPhase, o.bobAmp].forEach((v, k) => buf.writeFloatLE(v, p + 12 + k * 4));
});
let p = vertOff;
for (const m of meshes) for (const v of m.verts) {
  for (let k = 0; k < 6; k++) buf.writeFloatLE(v[k], p + k * 4);
  buf.writeUInt32LE(v[6], p + 24); buf.writeUInt32LE(v[7], p + 28);
  p += 32;
}
const out = path.resolve(process.argv[2] || path.join(__dirname, '../assets/kincore.kmsh'));
fs.writeFileSync(out, buf);
console.log(`baked ${meshes.length} meshes, ${insts.length} instances, ${vertCount} vertices -> ${out} (${buf.length} bytes)`);
