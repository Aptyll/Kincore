// Effects + world markers for the SCRAPWELD style. All glows are additive and warm,
// except team lights. Markers follow the UI rules in STYLE_GUIDE.md section 8.
'use strict';

function glow(ctx, x, y, r, col, a = 1) {
  ctx.save(); ctx.globalCompositeOperation = 'lighter';
  const g = ctx.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, hexA(col, 0.9 * a)); g.addColorStop(0.2, hexA(col, 0.35 * a)); g.addColorStop(1, hexA(col, 0));
  ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, r, 0, 7); ctx.fill(); ctx.restore();
}
function tracer(ctx, a, b, col, w = 2, a0 = 1) {
  ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.lineCap = 'round';
  const g = ctx.createLinearGradient(a[0], a[1], b[0], b[1]);
  g.addColorStop(0, hexA(col, 0)); g.addColorStop(0.7, hexA(col, 0.55 * a0)); g.addColorStop(1, hexA(PAL.weld, 0.95 * a0));
  ctx.filter = `blur(${w * 1.2}px)`; ctx.strokeStyle = g; ctx.lineWidth = w * 3; ctx.beginPath(); ctx.moveTo(...a); ctx.lineTo(...b); ctx.stroke();
  ctx.filter = 'none'; ctx.lineWidth = w; ctx.stroke(); ctx.restore();
}
function sparks(ctx, x, y, n, r, seed, dir = null, spread = Math.PI * 2) {
  const R = mulberry32(seed);
  ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.lineCap = 'round';
  for (let i = 0; i < n; i++) {
    const base = dir == null ? R() * Math.PI * 2 : dir + (R() - 0.5) * spread;
    const L = r * (0.3 + R() * 0.9), s0 = r * R() * 0.3;
    const x0 = x + Math.cos(base) * s0, y0 = y + Math.sin(base) * s0;
    const x1 = x + Math.cos(base) * (s0 + L), y1 = y + Math.sin(base) * (s0 + L);
    const g = ctx.createLinearGradient(x0, y0, x1, y1);
    g.addColorStop(0, hexA(PAL.sodium, 0)); g.addColorStop(1, hexA(R() < 0.5 ? PAL.weld : PAL.sodium, 0.9));
    ctx.strokeStyle = g; ctx.lineWidth = 0.6 + R() * 1.1; ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(x1, y1); ctx.stroke();
  }
  ctx.restore();
}
function smoke(ctx, x, y, r, seed, n = 10, drift = [0.5, -0.3]) {
  const R = mulberry32(seed);
  for (let i = 0; i < n; i++) {
    const t = i / n, px = x + drift[0] * r * t * 2.2 + (R() - 0.5) * r * 0.6, py = y + drift[1] * r * t * 2.2 + (R() - 0.5) * r * 0.6;
    const rr = r * (0.35 + t * 0.7) * (0.7 + R() * 0.5);
    const g = ctx.createRadialGradient(px - rr * 0.3, py - rr * 0.3, 0, px, py, rr);
    const a = 0.32 * (1 - t * 0.7);
    g.addColorStop(0, `rgba(70,66,58,${a})`); g.addColorStop(0.6, `rgba(30,29,26,${a * 0.8})`); g.addColorStop(1, 'rgba(20,20,18,0)');
    ctx.fillStyle = g; ctx.beginPath(); ctx.arc(px, py, rr, 0, 7); ctx.fill();
  }
}
function explosion(ctx, x, y, r, seed) {
  smoke(ctx, x + r * 0.2, y - r * 0.1, r * 1.2, seed + 3, 12);
  ctx.save(); ctx.globalCompositeOperation = 'lighter';
  const g = ctx.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, 'rgba(255,244,214,0.95)'); g.addColorStop(0.25, 'rgba(255,190,90,0.75)'); g.addColorStop(0.6, 'rgba(220,90,30,0.35)'); g.addColorStop(1, 'rgba(120,40,10,0)');
  ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, r, 0, 7); ctx.fill(); ctx.restore();
  sparks(ctx, x, y, 34, r * 2.1, seed);
  glow(ctx, x, y, r * 3, PAL.sodium, 0.35);
}
function embers(ctx, x, y, r, n, seed) {
  const R = mulberry32(seed);
  for (let i = 0; i < n; i++) {
    const a = R() * 7, d = R() * r, px = x + Math.cos(a) * d, py = y + Math.sin(a) * d;
    ctx.fillStyle = hexA(R() < 0.5 ? PAL.sodium : '#FF7A2E', 0.5 + R() * 0.5);
    ctx.fillRect(px, py, 1 + R() * 1.4, 1 + R() * 1.4);
  }
}
// MOVE ORDER: sodium chevron ring stamped on the plane (+ dashed path)
function moveMarker(ctx, x, y, r, phase = 0.35) {
  ctx.save();
  // ground-contact shadow (it is projected onto the plane)
  ctx.globalAlpha = 1 - phase * 0.4;
  ctx.strokeStyle = hexA(PAL.sodium, 0.9); ctx.lineWidth = 2;
  const rr = r * (1 - phase * 0.3);
  for (let i = 0; i < 4; i++) { // four inward-pointing arrowheads (not brackets: brackets mean attack)
    const a = i * Math.PI / 2 + Math.PI / 4;
    ctx.save(); ctx.translate(x + Math.cos(a) * rr, y + Math.sin(a) * rr); ctx.rotate(a + Math.PI / 2);
    ctx.beginPath(); ctx.moveTo(0, -7); ctx.lineTo(6, 3); ctx.lineTo(-6, 3); ctx.closePath();
    ctx.rotate(0); ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(0,0,0,0.55)'; ctx.stroke(); ctx.fillStyle = PAL.sodium; ctx.fill();
    ctx.restore();
  }
  ctx.setLineDash([10, 6]); ctx.lineWidth = 1.6; ctx.strokeStyle = hexA(PAL.sodium, 0.75);
  ctx.beginPath(); ctx.arc(x, y, rr * 0.62, 0, 7); ctx.stroke(); ctx.setLineDash([]);
  ctx.fillStyle = PAL.sodium; ctx.beginPath(); ctx.arc(x, y, 2.4, 0, 7); ctx.fill();
  // expanding stamp ring (the "thunk")
  ctx.strokeStyle = hexA(PAL.sodium, 0.3 * (1 - phase)); ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(x, y, r * (1 + phase * 0.8), 0, 7); ctx.stroke();
  ctx.restore();
  glow(ctx, x, y, r * 1.2, PAL.sodium, 0.25);
}
function pathLine(ctx, pts, col = PAL.sodium) {
  ctx.save(); ctx.setLineDash([2, 9]); ctx.lineCap = 'round'; ctx.lineWidth = 3; ctx.strokeStyle = hexA(col, 0.8);
  ctx.beginPath(); ctx.moveTo(...pts[0]); for (const p of pts.slice(1)) ctx.lineTo(...p); ctx.stroke(); ctx.restore();
}
// ATTACK: hazard-yellow corner brackets around target
function attackBrackets(ctx, x, y, r, rot = 0) {
  ctx.save(); ctx.translate(x, y); ctx.rotate(rot);
  const L = r * 0.38;
  for (const [sx, sy] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
    ctx.beginPath(); ctx.moveTo(sx * r, sy * (r - L)); ctx.lineTo(sx * r, sy * r); ctx.lineTo(sx * (r - L), sy * r);
    ctx.lineWidth = 5; ctx.strokeStyle = 'rgba(10,9,6,0.6)'; ctx.stroke();
    ctx.lineWidth = 2.6; ctx.strokeStyle = PAL.hazard; ctx.stroke();
  }
  // tick marks
  ctx.fillStyle = PAL.hazard;
  for (const [sx, sy] of [[0, -1], [1, 0], [0, 1], [-1, 0]]) ctx.fillRect(sx * (r + 6) - 1.5 - (sy ? 0 : 3) * sx, sy * (r + 6) - 1.5 - (sx ? 0 : 3) * sy, sy ? 3 : 7, sx ? 3 : 7);
  ctx.restore();
}
function selectionRing(ctx, x, y, r, col) {
  ctx.save();
  ctx.lineWidth = 2; ctx.strokeStyle = hexA(col, 0.85);
  for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4 + 0.12; ctx.beginPath(); ctx.arc(x, y, r, a, a + Math.PI / 4 - 0.24); ctx.stroke(); }
  ctx.lineWidth = 6; ctx.strokeStyle = hexA(col, 0.12); ctx.beginPath(); ctx.arc(x, y, r, 0, 7); ctx.stroke();
  ctx.restore();
}
function rangeRing(ctx, x, y, r, col) {
  ctx.save();
  const g = ctx.createRadialGradient(x, y, r * 0.8, x, y, r);
  g.addColorStop(0, hexA(col, 0)); g.addColorStop(1, hexA(col, 0.07));
  ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, r, 0, 7); ctx.fill();
  ctx.setLineDash([14, 10]); ctx.lineWidth = 1.5; ctx.strokeStyle = hexA(col, 0.45); ctx.stroke(); ctx.restore();
}
// navigation buoy that marks lane edges
function buoy(ctx, x, y, team, seed, s = 1) {
  const P = new Painter(ctx, { x, y, scale: s, team, seed, wear: 0.8 });
  P.plate(rectC(-5, -5, 10, 10, 3), { mat: 'gun', h: 6, rust: 0.8 });
  P.plate(rectC(-3, -3, 6, 6, 1.5), { paint: 'hazard', stripe: 1.2, h: 0.5 });
  P.lamp([0, 0], team ? TEAM[team].light : PAL.sodium, 1, 9);
}
