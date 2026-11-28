// KINCORE ship roster in the SCRAPWELD style. Local units, nose points to -y.
// Each ship: symmetric core silhouette + at least one asymmetric salvaged part.
'use strict';

const COPPER = '#8A5A34';

const SHIPS = {
  bulwark: {
    name: 'BULWARK', role: 'Vanguard / Tank', len: 108,
    plumes: [[-13, 47, 10, 34, 1], [13, 47, 10, 34, 1], [0, 46, 6, 20, 0.8]],
    blurb: 'Hazard-striped ram plow, slab sponsons, twin flak turret. Mismatched starboard tank.',
    draw(P, o = {}) {
      const t = o.thrust ?? 1;
      // engines first (under hull)
      for (const x of [-13, 13]) P.nozzle([x, 36], 12, 11);
      P.nozzle([0, 38], 7, 8);
      // sponsons (port is original, starboard salvaged + different)
      P.plate(rectC(-38, -22, 14, 54, [5, 0, 0, 7]), { mat: 'gun', rust: 0.6, h: 1.8, rivets: { spacing: 5, edges: [0, 1, 4, 5] }, seams: [[[-38, 4], [-24, 4]]] });
      P.plate(rectC(24, -14, 13, 42, [0, 6, 6, 0]), { mat: 'worn', rust: 0.9, h: 1.8, rivets: { spacing: 4.5, missing: 0.2 }, welds: [[[24, -14], [24, 28]]] });
      // main hull
      const hull = [[-22, -38], [22, -38], [26, -31], [26, 34], [18, 42], [-18, 42], [-26, 34], [-26, -31]];
      P.plate(hull, { mat: 'steel', rust: 0.5, h: 2.6, rivets: { spacing: 5, inset: 2.3 }, seams: [[[-26, -6], [26, -6]], [[-26, 20], [26, 20]], [[0, 20], [0, 42]]] });
      // side pipe runs
      P.cyl([-24, -24], [-24, 30], 1.5, { color: PAL.worn, bands: [0.2, 0.55, 0.85], h: 0.6 });
      // ram plow
      P.plate([[-31, -37], [31, -37], [26, -49], [14, -54], [-14, -54], [-26, -49]], { paint: 'hazard', stripe: 4.2, rust: 0.7, h: 2.2, rivets: { spacing: 6, edges: [0] } });
      P.weld([-25, -37.5], [25, -37.5]);
      // livery panel
      P.plate(rectC(-17, -33, 34, 24, [5, 5, 2, 2]), { paint: 'team', rust: 0.3, h: 0.8, decal: { text: '07', at: [-12.5, -22], size: 9 }, rivets: { spacing: 5.5, inset: 1.6, r: 0.55 } });
      // rear deck + vents
      P.plate(rectC(-19, 22, 38, 16, [0, 0, 4, 4]), { mat: 'gun', rust: 0.4, h: 0.7 });
      P.grille(-15, 25, 11, 10, 4); P.grille(4, 25, 11, 10, 4);
      // starboard salvaged tank
      P.cyl([31, -8], [31, 22], 4.4, { color: '#5B5A50', bands: [0.15, 0.85], cap: 'cap', capB: 'cap', h: 2 });
      P.plate(rectC(29, -1, 6, 4, 1), { paint: 'hazard', stripe: 1.2, h: 0.4, rust: 0.2 });
      // turret: twin flak
      P.ring([0, 8], 12.5, { bolts: 12 });
      P.plate(rectC(-8, -4, 16, 18, [4, 4, 3, 3]), { mat: 'steel', rust: 0.3, h: 1.4 });
      for (const x of [-4, 4]) P.cyl([x, -4], [x, -30], 1.7, { color: '#3B3D3D', cap: false, capB: 'muzzle', bands: [0.75], h: 2.5 });
      P.bolt([-4.5, 9], 1); P.bolt([4.5, 9], 1);
      // lights
      P.lamp([-26, -30], P.team.light, 0.9, 7); P.lamp([26, -30], P.team.light, 0.9, 7);
      P.lamp([-18, 41], P.team.light, 0.7, 5); P.lamp([18, 41], P.team.light, 0.7, 5);

    },
  },

  riveter: {
    name: 'RIVETER', role: 'Gunboat / Sustained DPS', len: 100,
    plumes: [[-8, 43, 5.5, 26, 0.9], [0, 43, 5.5, 26, 0.9], [8, 43, 5.5, 26, 0.9]],
    blurb: 'Twin belt-fed autocannons on welded wing struts. Oversized port ammo drum.',
    draw(P, o = {}) {
      const t = o.thrust ?? 1;
      for (const x of [-8, 0, 8]) P.nozzle([x, 34], 6.5, 9);
      // wing struts
      P.plate([[-30, -2], [-14, -10], [-14, 16], [-30, 14]], { mat: 'gun', rust: 0.6, h: 2, rivets: { spacing: 4.5 } });
      P.plate([[30, -2], [14, -10], [14, 16], [30, 14]], { mat: 'gun', rust: 0.6, h: 2, rivets: { spacing: 4.5 } });
      // spine hull
      const hull = [[-8, -50], [8, -50], [15, -38], [16, 28], [12, 40], [-12, 40], [-16, 28], [-15, -38]];
      P.plate(hull, { mat: 'steel', rust: 0.5, h: 2.4, rivets: { spacing: 4.6, inset: 2 }, seams: [[[-15, -18], [15, -18]], [[-16, 12], [16, 12]]] });
      // livery chevrons down spine
      P.plate([[-12, -14], [0, -22], [12, -14], [12, -8], [0, -16], [-12, -8]], { paint: 'team', h: 0.4, rust: 0.2 });
      P.plate([[-12, -4], [0, -12], [12, -4], [12, 2], [0, -6], [-12, 2]], { paint: 'team', h: 0.4, rust: 0.2 });
      P.plate(rectC(-9, 14, 18, 20, [0, 0, 3, 3]), { mat: 'gun', h: 0.6, rust: 0.4, decal: { text: 'R-3', at: [0, 24], size: 7, color: hexA(PAL.bone, 0.6) }, paint: P.team.worn });
      // cockpit slit
      P.plate(rectC(-5, -42, 10, 12, [3, 3, 1, 1]), { mat: 'dark', h: 0.5, rust: 0 });
      P.lamp([-2, -38], PAL.sodium, 0.45, 4);
      // receivers + barrels
      for (const s of [-1, 1]) {
        P.plate(rectC(s * 22 - 4, -8, 8, 16, 2), { mat: 'steel', h: 1.6, rust: 0.4, rivets: { spacing: 4, inset: 1.4, r: 0.5 } });
        P.cyl([s * 22, -8], [s * 22, -42], 1.9, { color: '#383A3A', cap: false, capB: 'muzzle', bands: [0.2, 0.8], h: 3 });
        P.cyl([s * 22, -30], [s * 22, -40], 2.6, { color: '#2E3030', cap: false, h: 0, bands: [0.33, 0.66], bandW: 0.5 }); // muzzle brake
      }
      // port ammo drum (asymmetric)
      P.ring([-25, 22], 7.5, { bolts: 8, color: '#4E4A3E' });
      P.plate(rectC(-26.5, 8, 3, 12, 0.6), { mat: 'gun', h: 0.8, rust: 0.5 }); // feed chute
      P.weld([-14, 18], [-18, 25]);
      P.lamp([-30, 13], P.team.light, 0.8, 6); P.lamp([30, 13], P.team.light, 0.8, 6);

    },
  },

  longbore: {
    name: 'LONGBORE', role: 'Artillery / Long Range', len: 124,
    plumes: [[-10, 54, 8, 28, 1], [10, 54, 8, 28, 1]],
    blurb: 'Coil mass-driver spine, capacitor banks, outrigger stabilisers. Chain-hung counterweight.',
    draw(P, o = {}) {
      const t = o.thrust ?? 1, charge = o.charge ?? 0.6;
      for (const x of [-10, 10]) P.nozzle([x, 44], 9, 10);
      // outriggers
      P.plate([[-34, 14], [-18, 4], [-16, 30], [-30, 40]], { paint: 'team', rust: 0.5, h: 2, rivets: { spacing: 5 } });
      P.plate([[34, 14], [18, 4], [16, 30], [30, 40]], { paint: 'team', rust: 0.5, h: 2, rivets: { spacing: 5 } });
      // reactor block
      P.plate(rectC(-19, -2, 38, 48, [7, 7, 5, 5]), { mat: 'steel', rust: 0.5, h: 2.6, rivets: { spacing: 5 }, seams: [[[-19, 18], [19, 18]]] });
      // capacitors
      for (const x of [-14, 14]) P.cyl([x, 2], [x, 30], 3.6, { color: '#55554C', bands: [0.12, 0.5, 0.88], cap: 'cap', capB: 'cap', h: 1.4 });
      P.plate(rectC(-7, 22, 14, 16, 2), { mat: 'gun', h: 0.8, rust: 0.3 });
      P.grille(-5.5, 24, 11, 12, 4);
      // rails
      P.plate(rectC(-7.5, -64, 4, 66, [1.2, 1.2, 0, 0]), { mat: 'gun', h: 3.5, rust: 0.6, rivets: { spacing: 6, inset: 1, r: 0.45, edges: [2, 6] } });
      P.plate(rectC(3.5, -64, 4, 66, [1.2, 1.2, 0, 0]), { mat: 'gun', h: 3.5, rust: 0.6, rivets: { spacing: 6, inset: 1, r: 0.45, edges: [2, 6] } });
      // charge glow between rails
      if (charge > 0) {
        const c = P.ctx; c.save(); c.globalCompositeOperation = 'lighter';
        const q = P.TP(rectC(-3.4, -62, 6.8, 62, 0));
        const a = P.T([0, -62]), b = P.T([0, 0]);
        const g = c.createLinearGradient(a[0], a[1], b[0], b[1]);
        g.addColorStop(0, `rgba(255,244,214,${0.15 * charge})`); g.addColorStop(0.8, `rgba(255,176,74,${0.55 * charge})`); g.addColorStop(1, `rgba(255,176,74,${0.2 * charge})`);
        c.filter = `blur(${P.s * 0.8}px)`; c.fillStyle = g; tracePoly(c, q); c.fill(); c.restore();
      }
      // copper coils across rails
      for (let y = -58; y <= -30; y += 3.6) P.cyl([-8.6, y], [8.6, y], 1.6, { color: COPPER, h: 1.2, rust: 0 });
      P.plate(rectC(-9.5, -26, 19, 26, [2, 2, 0, 0]), { mat: 'gun', h: 2, rust: 0.5, rivets: { spacing: 4, inset: 1.3, r: 0.5 }, seams: [[[0, -26], [0, 0]]] });
      P.plate(rectC(-6, -22, 12, 8, 1.5), { paint: 'team', h: 0.3, rust: 0.3 });
      // muzzle collar
      P.plate(rectC(-10, -68, 20, 6, [2, 2, 0, 0]), { paint: 'hazard', stripe: 1.6, h: 2.5, rust: 0.6 });
      // counterweight (asymmetric, hung starboard)
      P.plate(rectC(20, -8, 8, 10, 1.5), { mat: 'rust', h: 3, rust: 1 });
      P.cyl([19, -5], [12, -2], 0.5, { color: '#5A5650', h: 1, rust: 0 });
      P.lamp([-33, 16], P.team.light, 0.8, 6); P.lamp([33, 16], P.team.light, 0.8, 6);
      P.lamp([0, 40], P.team.light, 0.6, 5);

    },
  },

  tender: {
    name: 'TENDER', role: 'Support / Field Repair', len: 104,
    plumes: [[-11, 48, 8.5, 30, 1], [11, 48, 8.5, 30, 1]],
    blurb: 'Hydraulic salvage crane with grapple, twin fuel tanks, two weld-drone cradles.',
    draw(P, o = {}) {
      const t = o.thrust ?? 1;
      for (const x of [-11, 11]) P.nozzle([x, 38], 10, 10);
      // fuel tanks port
      for (const x of [-29, -21]) P.cyl([x, -26], [x, 26], 4, { color: '#5C5848', bands: [0.1, 0.5, 0.9], cap: 'cap', capB: 'cap', h: 1.6 });
      // hull
      P.plate(rectC(-18, -40, 38, 80, [8, 10, 5, 5]), { mat: 'steel', rust: 0.55, h: 2.6, rivets: { spacing: 5 }, seams: [[[-18, -10], [20, -10]], [[-18, 16], [20, 16]]] });
      // bridge
      P.plate(rectC(-12, -36, 18, 14, [4, 4, 1, 1]), { mat: 'gun', h: 1, rust: 0.3 });
      P.plate(rectC(-9, -34, 12, 5, 1.5), { mat: 'dark', h: 0.3, rust: 0 });
      P.lamp([-6, -32], PAL.sodium, 0.4, 4); P.lamp([0, -32], PAL.sodium, 0.4, 4);
      // side livery
      P.plate(rectC(-17, -6, 10, 20, 2), { paint: 'team', h: 0.4, rust: 0.3, decal: { text: 'AUX', at: [-12, 4], size: 5, rot: -Math.PI / 2 } });
      // drone cradles on rear deck
      for (const [x, y] of [[-6, 26], [9, 26]]) {
        P.ring([x, y], 5.6, { bolts: 6, color: '#3A3C3C' });
        P.plate(rectC(x - 3, y - 3, 6, 6, 1.6), { paint: 'hazard', stripe: 1.1, h: 1.2, rust: 0.3 });
      }
      // crane: base ring, boom (hazard striped), hydraulic ram, grapple
      P.ring([12, -14], 7.2, { bolts: 8 });
      const ang = -0.35; // boom swings forward-right
      const L = 42, w = 4.6;
      const rot = (x, y) => [12 + x * Math.cos(ang) - y * Math.sin(ang), -14 + x * Math.sin(ang) + y * Math.cos(ang)];
      const boom = [[-w / 2, 2], [w / 2, 2], [w / 2, -L], [0.6 * w / 2, -L - 3], [-0.6 * w / 2, -L - 3], [-w / 2, -L]].map(([x, y]) => rot(x, y));
      P.plate(boom, { paint: 'hazard', stripe: 2.2, h: 5, rust: 0.6, rivets: { spacing: 4, inset: 0.9, r: 0.4, edges: [1, 5] } });
      P.cyl(rot(2.8, -2), rot(2.8, -24), 1.3, { color: '#B9B4A4', h: 5.2, rust: 0, bands: [0.0, 0.5] });
      P.cyl(rot(2.8, -20), rot(2.8, -26), 1.7, { color: PAL.gunmetal, h: 5.2 });
      // grapple claw
      const tip = rot(0, -L - 3);
      P.ring(tip, 3.2, { bolts: 4, color: '#3A3A36', h: 0 });
      for (const s of [-1, 1]) {
        const claw = [[s * 1, -1], [s * 4.5, -3], [s * 5, -7], [s * 3, -9], [s * 3.4, -5.5], [s * 1, -3]].map(([x, y]) => rot(x, y - L - 4));
        P.plate(claw, { mat: 'gun', h: 5.5, rust: 0.4 });
      }
      P.ring(rot(0, -L - 3), 1.6, { bolts: 0, color: '#555', h: 0 });
      P.lamp(rot(-2.2, -L + 2), PAL.sodium, 0.6, 7);
      P.lamp([-18, -36], P.team.light, 0.8, 6); P.lamp([20, -36], P.team.light, 0.8, 6);

    },
  },

  cutter: {
    name: 'CUTTER', role: 'Skirmisher / Assassin', len: 92,
    plumes: [[-12, 39, 12, 40, 1.1], [12, 39, 12, 40, 1.1]],
    blurb: 'Arrowhead hull, oversized engines, plasma cutting torch between salvaged shears.',
    draw(P, o = {}) {
      const t = o.thrust ?? 1;
      for (const x of [-12, 12]) P.nozzle([x, 26], 14, 13);
      // intakes
      P.plate([[-26, 18], [-20, 2], [-14, 4], [-16, 24]], { mat: 'gun', h: 1.6, rust: 0.4 });
      P.plate([[26, 18], [20, 2], [14, 4], [16, 24]], { mat: 'gun', h: 1.6, rust: 0.4 });
      // delta hull
      const hull = [[0, -42], [9, -30], [24, 16], [20, 28], [-20, 28], [-24, 16], [-9, -30]];
      P.plate(hull, { mat: 'steel', h: 2.4, rust: 0.45, rivets: { spacing: 4.8, inset: 2 }, seams: [[[-14, 0], [14, 0]], [[0, 0], [0, 28]]] });
      // team wingtips
      P.plate([[-24, 16], [-17, -4], [-13, 6], [-20, 28]], { paint: 'team', h: 0.5, rust: 0.3 });
      P.plate([[24, 16], [17, -4], [13, 6], [20, 28]], { paint: 'team', h: 0.5, rust: 0.3 });
      // shears (salvaged hydraulic cutters)
      for (const s of [-1, 1]) P.plate([[s * 5, -30], [s * 9, -34], [s * 6, -52], [s * 3.5, -50], [s * 4, -38]], { paint: 'hazard', stripe: 1.4, h: 3, rust: 0.6 });
      // spine + canopy
      P.plate(rectC(-5, -26, 10, 30, [3, 3, 2, 2]), { mat: 'gun', h: 1, rust: 0.3 });
      P.plate(rectC(-3, -22, 6, 8, [2, 2, 1, 1]), { mat: 'dark', h: 0.3, rust: 0 });
      P.lamp([0, -19], PAL.sodium, 0.4, 4);
      // asymmetric: patched hull plate starboard
      P.plate([[6, -6], [14, -8], [16, 4], [8, 6]], { mat: 'worn', h: 0.8, rust: 0.9, welds: [[[6, -6], [14, -8]], [[14, -8], [16, 4]]] });
      // torch
      P.cyl([0, -30], [0, -46], 1.6, { color: COPPER, h: 3, cap: false, rust: 0, bands: [0.3, 0.6] });
      P.lamp([0, -47], PAL.weld, 1.0, 9);
      P.lamp([0, -47], PAL.sodium, 0.6, 14);
      P.lamp([-23, 15], P.team.light, 0.8, 6); P.lamp([23, 15], P.team.light, 0.8, 6);

    },
  },

  barge: {
    name: 'SCRAP BARGE', role: 'Lane drone (minion)', len: 34,
    plumes: [[0, 14, 5, 14, 1]],
    draw(P, o = {}) {
      const t = o.thrust ?? 1;
      P.nozzle([0, 9], 6, 5);
      P.plate(rectC(-8, -12, 16, 22, [3, 3, 2, 2]), { mat: 'steel', h: 1.6, rust: 0.7, rivets: { spacing: 4, inset: 1.4, r: 0.5 } });
      P.plate(rectC(-6, -9, 12, 9, 2), { paint: 'team', h: 0.4, rust: 0.4 });
      P.cyl([0, -4], [0, -17], 1.2, { color: '#3A3C3C', cap: false, capB: 'muzzle', h: 1.6 });
      P.lamp([0, 8], P.team.light, 0.7, 6);

    },
  },
};

// BASTION: lane tower, salvaged gun platform
function drawBastion(ctx, x, y, s, team, seed = 5, aim = -0.8) {
  const P = new Painter(ctx, { x, y, scale: s, team, seed, wear: 0.7 });
  const oct = (r) => { const p = []; for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2 + Math.PI / 8; p.push([Math.cos(a) * r, Math.sin(a) * r]); } return p; };
  // support struts
  for (let i = 0; i < 4; i++) {
    const a = i / 4 * Math.PI * 2 + Math.PI / 4;
    P.plate(rectC(-3, 22, 6, 18, [0, 0, 2, 2]).map(([px, py]) => [px * Math.cos(a) - py * Math.sin(a), px * Math.sin(a) + py * Math.cos(a)]), { mat: 'gun', h: 4, rust: 0.8 });
  }
  P.plate(oct(30), { paint: 'hazard', stripe: 3, h: 6, rust: 0.7 });
  P.plate(oct(26), { mat: 'steel', h: 1, rust: 0.6, rivets: { spacing: 5, inset: 2 } });
  const inner = oct(19);
  P.plate(inner, { paint: 'team', h: 0.6, rust: 0.5 });
  for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2 + Math.PI / 8; P.lamp([Math.cos(a) * 27.5, Math.sin(a) * 27.5], i % 2 ? P.team.light : PAL.sodium, 0.7, 5); }
  P.ring([0, 0], 13, { bolts: 14 });
  // heavy gun
  const Pg = new Painter(ctx, { x, y, rot: aim, scale: s, team, seed: seed + 1, wear: 0.6 });
  Pg.plate(rectC(-9, -8, 18, 20, [5, 5, 3, 3]), { mat: 'steel', h: 2.5, rust: 0.5, rivets: { spacing: 4, inset: 1.6, r: 0.55 } });
  Pg.cyl([-3.2, -8], [-3.2, -40], 2.4, { color: '#383A3A', cap: false, capB: 'muzzle', bands: [0.3, 0.85], h: 4 });
  Pg.cyl([3.2, -8], [3.2, -40], 2.4, { color: '#383A3A', cap: false, capB: 'muzzle', bands: [0.3, 0.85], h: 4 });
  Pg.plate(rectC(-6, 4, 12, 6, 1.5), { paint: 'hazard', stripe: 1.4, h: 0.5 });
  return P;
}

// Draw a ship with a whole-hull cast shadow on the dust plane and plumes.
// height: hover height in local units (larger = shadow further away + softer)
function drawShip(ctx, key, o) {
  const def = SHIPS[key], dpr = window.devicePixelRatio || 1;
  const S = Math.ceil(def.len * 1.6 * o.scale), half = S / 2;
  const off = document.createElement('canvas'); off.width = S * dpr; off.height = S * dpr;
  const oc = off.getContext('2d'); oc.scale(dpr, dpr);
  const P = new Painter(oc, { ...o, x: half, y: half });
  def.draw(P, o);
  const h = (o.height ?? 14) * o.scale;
  ctx.save();
  ctx.filter = `blur(${(h * 0.35).toFixed(1)}px) brightness(0)`;
  ctx.globalAlpha = o.shadowA ?? 0.5;
  ctx.drawImage(off, o.x - half - LIGHT[0] * h, o.y - half - LIGHT[1] * h, S, S);
  ctx.restore();
  const t = o.thrust ?? 1;
  const Q = new Painter(ctx, { ...o });
  if (t > 0) for (const [x, y, w, len, k] of def.plumes) Q.plume([x, y], w, len * t, k * t);
  ctx.drawImage(off, o.x - half, o.y - half, S, S);
  return Q;
}
