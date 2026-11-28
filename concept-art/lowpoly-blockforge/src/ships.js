// KINCORE / BLOCKFORGE asset library. Every asset is assembled from the five
// legal primitives in the style guide: block, chamfer-block, wedge, octo-prism,
// and spike. Local space: +Y up, ship nose points to -Z. 1 unit = 1 block.
(function () {
  const { mesh, loft, box, cbox, prism, barrel, mirrorX, merge, translate, rotY, ngon } = K;
  const S = (K.ships = {});

  // helper: wedge that slopes down toward -z (front). footprint x0..x1, z0..z1
  function wedgeF(m, x0, y0, z0, x1, y1, z1, mat, opt) {
    // top edge along back (z1); front edge stays at y0+small
    const b = [[x0, z0], [x1, z0], [x1, z1], [x0, z1]];
    const t = [[x0, z1 - 0.001], [x1, z1 - 0.001], [x1, z1], [x0, z1]];
    return loft(m, b, y0, t, y1, mat, opt);
  }
  S.wedgeF = wedgeF;
  // turret: octo base + chamfered housing + twin barrels, facing -z
  function turret(m, x, y, z, s = 1, barrels = 2, len = 1.6) {
    prism(m, x, z, 0.62 * s, y, y + 0.22 * s, 'dark', 8);
    cbox(m, x - 0.5 * s, y + 0.22 * s, z - 0.45 * s, x + 0.5 * s, y + 0.62 * s, z + 0.55 * s, 0.14 * s, 'hull', { top: 'hull' });
    // paint cap stripe
    box(m, x - 0.36 * s, y + 0.62 * s, z + 0.1 * s, x + 0.36 * s, y + 0.66 * s, z + 0.36 * s, 'paint');
    const off = barrels === 1 ? [0] : barrels === 2 ? [-0.2, 0.2] : [-0.28, 0, 0.28];
    for (const o of off) {
      barrel(m, x + o * s, y + 0.42 * s, z - 0.4 * s, z - 0.4 * s - len * s, 0.11 * s, 'dark', 6);
      barrel(m, x + o * s, y + 0.42 * s, z - 0.4 * s - len * s, z - 0.4 * s - len * s - 0.25 * s, 0.15 * s, 'hull', 6);
    }
  }
  S.turret = turret;
  // engine nozzle facing +z (rear) with emissive disc
  function engine(m, x, y, z0, z1, r) {
    barrel(m, x, y, z0, z1, r, 'dark', 8, r * 1.12);
    barrel(m, x, y, z1, z1 + 0.06, r * 0.82, 'glow', 8);
    barrel(m, x, y, z1 + 0.06, z1 + 0.1, r * 0.45, 'glowHot', 8);
  }
  S.engine = engine;

  // ------------------------------------------------------------- LANCER
  // Long-range rail sniper. Silhouette: a needle with a forked rail nose.
  S.lancer = function () {
    const m = mesh();
    // spine
    loft(m, [[-0.55, -1.2], [0.55, -1.2], [0.7, 2.0], [-0.7, 2.0]], 0, [[-0.35, -1.0], [0.35, -1.0], [0.45, 1.8], [-0.45, 1.8]], 0.75, 'hull');
    // dorsal paint stripe
    box(m, -0.18, 0.75, -0.8, 0.18, 0.8, 1.6, 'paint');
    // canopy
    wedgeF(m, -0.28, 0.75, -0.9, 0.28, 1.05, -0.1, 'dark');
    box(m, -0.2, 0.75, -0.95, 0.2, 0.8, -0.85, 'glow');
    // rail housings (forked nose)
    mirrorX(m, (q) => {
      box(q, 0.18, 0.15, -4.4, 0.42, 0.55, -1.0, 'dark');
      cbox(q, 0.14, 0.55, -4.0, 0.46, 0.7, -1.2, 0.06, 'hull');
      box(q, 0.42, 0.25, -3.2, 0.52, 0.45, -1.6, 'paint');
      box(q, 0.2, 0.2, -4.55, 0.4, 0.5, -4.4, 'glow');
    });
    // rail core (charged slug channel)
    box(m, -0.07, 0.3, -4.2, 0.07, 0.42, -1.1, 'glow');
    // swept wings
    mirrorX(m, (q) => {
      loft(q, [[0.6, 0.2], [2.5, 1.5], [2.5, 2.1], [0.7, 1.9]], 0.15, [[0.6, 0.35], [2.35, 1.6], [2.35, 2.0], [0.7, 1.75]], 0.42, 'hull');
      box(q, 1.7, 0.42, 1.25, 2.3, 0.46, 1.75, 'paint');
      box(q, 2.3, 0.0, 1.45, 2.6, 0.6, 2.2, 'dark'); // wingtip fin
    });
    // engines
    mirrorX(m, (q) => engine(q, 0.42, 0.38, 1.9, 2.8, 0.3));
    return m;
  };

  // ------------------------------------------------------------- BULWARK
  // Frontline battleship. Wide pointed bow, two naval twin turrets, bridge.
  S.bulwark = function () {
    const m = mesh();
    const deck = [[0, -3.4], [1.5, -2.0], [1.9, 2.2], [1.3, 3.0], [-1.3, 3.0], [-1.9, 2.2], [-1.5, -2.0]];
    const deckTop = deck.map((p) => [p[0] * 0.86, p[1] * 0.9 + 0.1]);
    const keel = deck.map((p) => [p[0] * 0.7, p[1] * 0.85]);
    loft(m, keel, -0.55, deck, 0, 'dark');
    loft(m, deck, 0, deckTop, 0.85, 'hull');
    // side armour belts (team paint, slanted)
    mirrorX(m, (q) => {
      loft(q, [[1.55, -1.6], [1.95, -1.4], [1.95, 2.0], [1.6, 2.2]], 0.1, [[1.45, -1.5], [1.7, -1.35], [1.7, 1.9], [1.5, 2.05]], 0.7, 'paint');
      box(q, 1.2, 0.85, -1.9, 1.4, 1.0, 1.9, 'dark'); // gunwale rail
    });
    // turrets
    turret(m, 0, 0.85, -1.6, 1.0, 2, 1.7);
    turret(m, 0, 1.55, 0.05, 0.9, 2, 1.5);
    // raised barbette under turret 2
    prism(m, 0, 0.05, 0.75, 0.85, 1.55, 'hull', 8, 0.68);
    // bridge tower
    cbox(m, -0.8, 0.85, 1.0, 0.8, 1.75, 2.5, 0.15, 'hull');
    cbox(m, -0.55, 1.75, 1.3, 0.55, 2.35, 2.2, 0.12, 'hull');
    box(m, -0.5, 2.0, 1.25, 0.5, 2.15, 1.32, 'glow'); // bridge window
    box(m, -0.1, 2.35, 1.6, 0.1, 3.0, 1.8, 'dark'); // mast
    box(m, -0.45, 2.75, 1.65, 0.45, 2.85, 1.75, 'dark'); // yard
    box(m, -0.35, 1.76, 1.8, 0.35, 1.8, 2.1, 'paint');
    // engines
    for (const x of [-0.9, 0, 0.9]) engine(m, x, 0.35, 2.7, 3.45, 0.32);
    return m;
  };

  // ------------------------------------------------------------- RAZOR
  // Assassin interceptor. Arrowhead delta, blade wings, twin hot engines.
  S.razor = function () {
    const m = mesh();
    loft(m, [[0, -3.0], [0.65, -0.8], [0.75, 1.9], [-0.75, 1.9], [-0.65, -0.8]], 0, [[0, -2.6], [0.4, -0.7], [0.45, 1.7], [-0.45, 1.7], [-0.4, -0.7]], 0.6, 'hull');
    wedgeF(m, -0.3, 0.6, -1.2, 0.3, 0.95, 0.4, 'dark'); // canopy
    box(m, -0.22, 0.6, -1.25, 0.22, 0.66, -1.15, 'glow');
    box(m, -0.12, 0.6, -2.4, 0.12, 0.64, -1.3, 'paint'); // nose stripe
    mirrorX(m, (q) => {
      // blade wing (forward-swept tip)
      loft(q, [[0.6, -0.6], [2.7, 1.0], [2.9, 2.3], [0.7, 1.4]], 0.1, [[0.6, -0.45], [2.6, 1.1], [2.75, 2.15], [0.7, 1.3]], 0.35, 'hull');
      // leading edge paint
      loft(q, [[0.62, -0.75], [2.75, 0.85], [2.72, 1.05], [0.6, -0.55]], 0.12, [[0.62, -0.7], [2.7, 0.9], [2.68, 1.0], [0.6, -0.55]], 0.37, 'paint');
      // blade tip spike
      loft(q, [[2.6, 0.9], [3.0, 1.2], [3.1, 2.6], [2.75, 2.3]], 0.0, [[2.75, 1.4], [2.85, 1.45], [2.9, 2.35], [2.8, 2.2]], 0.6, 'dark');
      engine(q, 0.42, 0.32, 1.7, 2.5, 0.28);
    });
    return m;
  };

  // ------------------------------------------------------------- WARDEN
  // Support carrier. Octagonal hub, four drone pods, shield emitter crown.
  S.warden = function () {
    const m = mesh();
    prism(m, 0, 0.3, 1.25, -0.3, 0.1, 'dark', 8, 1.4);
    prism(m, 0, 0.3, 1.4, 0.1, 0.75, 'hull', 8, 1.15);
    prism(m, 0, 0.3, 0.75, 0.75, 1.15, 'hull', 8, 0.55);
    prism(m, 0, 0.3, 0.5, 1.15, 1.25, 'glow', 8, 0.42); // emitter crown
    // nose sensor
    loft(m, [[-0.5, -1.0], [0.5, -1.0], [0.4, -2.2], [-0.4, -2.2]], 0.1, [[-0.35, -1.0], [0.35, -1.0], [0.18, -2.0], [-0.18, -2.0]], 0.55, 'hull');
    box(m, -0.12, 0.55, -1.9, 0.12, 0.6, -1.1, 'paint');
    // pods on arms
    for (const [x, z] of [[1.9, -0.6], [-1.9, -0.6], [1.75, 1.35], [-1.75, 1.35]]) {
      const dx = x > 0 ? 1 : -1;
      box(m, Math.min(dx * 1.1, x), 0.25, z - 0.18, Math.max(dx * 1.1, x), 0.5, z + 0.18, 'dark');
      prism(m, x, z, 0.55, 0.0, 0.55, 'hull', 8, 0.45);
      prism(m, x, z, 0.38, 0.55, 0.68, 'paint', 8, 0.3);
      prism(m, x, z, 0.16, 0.68, 0.74, 'glow', 8);
    }
    for (const x of [-0.55, 0.55]) engine(m, x, 0.35, 1.5, 2.2, 0.28);
    return m;
  };

  // ------------------------------------------------------------- MAULER
  // Salvage bruiser. Brick body, hydraulic claws, bolted scrap plates.
  S.mauler = function () {
    const m = mesh();
    cbox(m, -1.1, 0, -1.4, 1.1, 1.0, 1.8, 0.2, 'hull');
    box(m, -0.9, -0.4, -1.2, 0.9, 0.0, 1.6, 'dark');
    // scrap plates: overlapping, offset (45° step rule obeyed)
    cbox(m, -0.75, 1.0, -1.2, 0.75, 1.25, 0.1, 0.1, 'paint');
    cbox(m, -0.6, 1.0, 0.25, 0.9, 1.4, 1.5, 0.12, 'hull');
    box(m, 0.15, 1.4, 0.5, 0.65, 1.45, 1.2, 'paint');
    // exhaust stacks (Rust-style salvage)
    box(m, -0.85, 1.0, 0.6, -0.55, 1.9, 0.9, 'dark');
    box(m, -0.85, 1.0, 1.1, -0.55, 1.65, 1.4, 'dark');
    box(m, -0.83, 1.9, 0.62, -0.57, 1.93, 0.88, 'glow');
    // cockpit slit
    box(m, -0.5, 0.6, -1.43, 0.5, 0.72, -1.38, 'glow');
    mirrorX(m, (q) => {
      // claw arm
      box(q, 0.75, 0.2, -2.0, 1.15, 0.7, -1.2, 'dark');
      loft(q, [[0.7, -2.0], [1.3, -2.0], [1.1, -3.6], [0.55, -3.3]], 0.15, [[0.75, -2.0], [1.2, -2.0], [1.0, -3.4], [0.62, -3.2]], 0.75, 'hull');
      loft(q, [[0.55, -3.3], [1.1, -3.6], [0.55, -4.1], [0.35, -3.7]], 0.2, [[0.6, -3.3], [1.0, -3.5], [0.55, -3.95], [0.42, -3.7]], 0.68, 'dark');
      box(q, 1.12, 0.3, -3.0, 1.22, 0.6, -2.1, 'paint');
      // side armour plate
      loft(q, [[1.1, -1.2], [1.4, -1.0], [1.4, 1.5], [1.1, 1.7]], 0.05, [[1.1, -1.1], [1.25, -0.9], [1.25, 1.4], [1.1, 1.55]], 0.85, 'hull');
      engine(q, 0.55, 0.45, 1.75, 2.5, 0.36);
    });
    return m;
  };

  // ------------------------------------------------------------- DRONES (lane minions)
  S.drone = function (ranged) {
    const m = mesh();
    cbox(m, -0.45, 0, -0.4, 0.45, 0.5, 0.55, 0.1, 'hull');
    wedgeF(m, -0.45, 0, -0.95, 0.45, 0.5, -0.4, 'hull');
    box(m, -0.3, 0.5, -0.2, 0.3, 0.56, 0.35, 'paint');
    box(m, -0.25, 0.18, -0.93, 0.25, 0.26, -0.85, 'glow');
    mirrorX(m, (q) => box(q, 0.45, 0.1, -0.1, 0.75, 0.35, 0.5, 'dark'));
    if (ranged) barrel(m, 0, 0.32, -0.6, -1.5, 0.08, 'dark', 6);
    barrel(m, 0, 0.25, 0.55, 0.62, 0.18, 'glow', 6);
    return m;
  };

  // ------------------------------------------------------------- BASTION (lane tower)
  S.bastion = function () {
    const m = mesh();
    prism(m, 0, 0, 2.3, 0, 0.5, 'dark', 8, 2.1);
    prism(m, 0, 0, 1.9, 0.5, 1.6, 'hull', 8, 1.6);
    prism(m, 0, 0, 1.62, 1.6, 1.85, 'paint', 8, 1.55);
    prism(m, 0, 0, 1.25, 1.85, 4.0, 'hull', 8, 1.0);
    prism(m, 0, 0, 1.05, 4.0, 4.3, 'paint', 8, 1.05);
    // buttresses
    for (let i = 0; i < 4; i++) {
      const b = mesh();
      loft(b, [[1.4, -0.3], [2.6, -0.3], [2.6, 0.3], [1.4, 0.3]], 0, [[1.1, -0.2], [1.3, -0.2], [1.3, 0.2], [1.1, 0.2]], 3.2, 'hull');
      rotY(b, (i * Math.PI) / 2 + Math.PI / 4);
      merge(m, b);
    }
    // gun head
    prism(m, 0, 0, 1.15, 4.3, 4.6, 'dark', 8);
    cbox(m, -0.9, 4.6, -0.8, 0.9, 5.5, 1.0, 0.2, 'hull');
    box(m, -0.6, 5.5, 0.1, 0.6, 5.56, 0.7, 'paint');
    barrel(m, 0, 5.05, -0.8, -3.0, 0.2, 'dark', 6);
    barrel(m, 0, 5.05, -3.0, -3.4, 0.3, 'hull', 6);
    // floating core crystal (spike primitive: loft to a point)
    loft(m, ngon(0, 0, 0.5, 8), 6.0, ngon(0, 0, 0.001, 8), 7.0, 'glow');
    loft(m, ngon(0, 0, 0.5, 8), 6.0, ngon(0, 0, 0.001, 8), 5.65, 'glow');
    return m;
  };

  // ------------------------------------------------------------- KINCORE HEART (base nexus)
  S.heart = function () {
    const m = mesh();
    prism(m, 0, 0, 5.2, 0, 0.8, 'dark', 8, 5.0);
    prism(m, 0, 0, 4.4, 0.8, 1.8, 'hull', 8, 3.9);
    prism(m, 0, 0, 3.95, 1.8, 2.05, 'paint', 8, 3.9);
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2 + Math.PI / 8;
      const x = Math.cos(a) * 3.2, z = Math.sin(a) * 3.2;
      const p = mesh();
      cbox(p, -0.4, 2.05, -0.4, 0.4, 4.6, 0.4, 0.1, 'hull');
      box(p, -0.25, 4.6, -0.25, 0.25, 4.75, 0.25, 'glow');
      translate(p, x, 0, z);
      merge(m, p);
    }
    loft(m, ngon(0, 0, 1.6, 8), 3.4, ngon(0, 0, 0.001, 8), 6.8, 'glow');
    loft(m, ngon(0, 0, 1.6, 8), 3.4, ngon(0, 0, 0.001, 8), 2.2, 'glow');
    return m;
  };

  // ------------------------------------------------------------- terrain: machinery block
  // Dead station machinery (the "jungle"). Terrain uses the terrain ramp only,
  // never team colour, and tops out below unit values so ships always pop.
  S.machinery = function (seed, w, d, hmax) {
    const m = mesh();
    const R = (i) => K.hash(seed * 31 + i, seed * 7 + i * 13);
    const q = (v) => Math.round(v * 2) / 2; // 0.5 grid snap
    cbox(m, -w / 2, 0, -d / 2, w / 2, 0.5, d / 2, 0.15, 'terrain');
    let i = 0;
    const n = 2 + Math.floor(R(i++) * 2);
    const tops = [];
    for (let k = 0; k < n; k++) {
      const cw = Math.max(1.5, q(w * (0.35 + R(i++) * 0.35)));
      const cd = Math.max(1.5, q(d * (0.35 + R(i++) * 0.35)));
      const cx = q((R(i++) - 0.5) * (w - cw - 0.4));
      const cz = q((R(i++) - 0.5) * (d - cd - 0.4));
      const h = 0.5 + q(R(i++) * hmax);
      cbox(m, cx - cw / 2, 0.5, cz - cd / 2, cx + cw / 2, 0.5 + h, cz + cd / 2, 0.2, 'terrain');
      tops.push([cx, cz, cw, cd, 0.5 + h]);
    }
    // detail pass on the tallest block: vent grille or a capped stack
    tops.sort((a, b) => b[4] - a[4]);
    const [tx, tz, tw, td, th] = tops[0];
    if (R(i++) > 0.45) {
      for (let k = 0; k < 3; k++) box(m, tx - tw / 2 + 0.45, th - 0.18, tz - td / 2 + 0.45 + k * 0.32, tx + tw / 2 - 0.45, th + 0.02, tz - td / 2 + 0.6 + k * 0.32, 'dark');
    } else {
      prism(m, tx, tz, Math.min(tw, td) * 0.22, th - 0.2, th + 0.9, 'terrain', 8, Math.min(tw, td) * 0.18);
      prism(m, tx, tz, Math.min(tw, td) * 0.14, th + 0.9, th + 0.95, 'dark', 8);
    }
    // second block: small hatch
    if (tops[1]) { const [a, b, c, e, f] = tops[1]; box(m, a - 0.35, f - 0.15, b - 0.35, a + 0.35, f + 0.05, b + 0.35, 'dark'); }
    // pipe run along one long side
    const side = R(i++) > 0.5 ? 1 : -1;
    const pm = mesh();
    barrel(pm, 0, 0.5, -w / 2 + 0.3, w / 2 - 0.3, 0.2, 'dark', 6);
    for (let x = -w / 2 + 0.8; x < w / 2 - 0.5; x += 1.5) barrel(pm, 0, 0.5, x, x + 0.25, 0.27, 'terrain', 6);
    rotY(pm, Math.PI / 2);
    translate(pm, 0, 0.0, side * (d / 2 + 0.05));
    merge(m, pm);
    return m;
  };

  // neutral jungle creature: a salvage crawler (reads amber via the neutral team)
  S.crawler = function () {
    const m = mesh();
    cbox(m, -0.5, 0, -0.6, 0.5, 0.55, 0.6, 0.15, 'hull');
    box(m, -0.3, 0.55, -0.3, 0.3, 0.62, 0.4, 'paint');
    box(m, -0.22, 0.2, -0.64, 0.22, 0.32, -0.58, 'glow');
    mirrorX(m, (q) => {
      for (const z of [-0.4, 0.1, 0.5]) loft(q, [[0.45, z - 0.08], [1.0, z - 0.12], [1.0, z + 0.12], [0.45, z + 0.08]], 0.15, [[0.45, z - 0.05], [0.7, z - 0.05], [0.7, z + 0.05], [0.45, z + 0.05]], 0.5, 'dark');
    });
    return m;
  };

  // lane bridge rail segment etc
  S.rail = function (len) {
    const m = mesh();
    box(m, -0.15, 0, 0, 0.15, 0.35, len, 'terrain');
    for (let z = 0.5; z < len; z += 2) box(m, -0.22, 0, z, 0.22, 0.55, z + 0.4, 'dark');
    return m;
  };
})();
