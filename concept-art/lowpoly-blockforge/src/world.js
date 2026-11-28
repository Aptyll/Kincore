// KINCORE / BLOCKFORGE world layout + deck shader, shared by the gameplay mock
// and the map overview so both describe the same 5v5 arena: "The Kincore", a
// derelict ring-station deck. Lanes are causeways on the hull, the river is a
// breach in the deck (open void), jungle is dead machinery.
(function () {
  const W = (K.world = {});
  const R = K.RAMP_RGB;
  W.HALF = 80; // map is 160 x 160 units
  W.BLUE_BASE = [-64, 64];
  W.RED_BASE = [64, -64];

  // lane polylines (x, z)
  W.LANES = {
    top: [[-62, 50], [-66, 40], [-66, -56], [-56, -66], [40, -66], [50, -62]],
    mid: [[-52, 52], [52, -52]],
    bot: [[-50, 62], [-40, 66], [56, 66], [66, 56], [66, -40], [62, -50]],
  };
  W.LANE_HALF = 5; // lane half-width
  W.RIVER_HALF = 4.6;

  function segDist(px, pz, a, b) {
    const vx = b[0] - a[0], vz = b[1] - a[1];
    const t = Math.max(0, Math.min(1, ((px - a[0]) * vx + (pz - a[1]) * vz) / (vx * vx + vz * vz)));
    const dx = px - (a[0] + vx * t), dz = pz - (a[1] + vz * t);
    return Math.hypot(dx, dz);
  }
  W.laneDist = function (x, z) {
    let d = 1e9, which = null;
    for (const k in W.LANES) {
      const L = W.LANES[k];
      for (let i = 0; i < L.length - 1; i++) { const s = segDist(x, z, L[i], L[i + 1]); if (s < d) { d = s; which = k; } }
    }
    return [d, which];
  };
  // river runs along x = z with a gentle stepped wobble (45-degree jogs only)
  W.riverCenterOffset = function (x, z) {
    const s = (x + z) / 2; // position along river
    // stepped jog: offset changes in plateaus
    const j = Math.floor(s / 22);
    return [0, 1.5, -1, 0.5, -1.5, 1, -0.5, 1.5][((j % 8) + 8) % 8] * 1.0;
  };
  W.riverDist = function (x, z) {
    return Math.abs((x - z) / Math.SQRT2 - W.riverCenterOffset(x, z));
  };
  W.inArena = function (x, z) {
    const H = W.HALF;
    if (Math.abs(x) > H || Math.abs(z) > H) return false;
    // chamfer the two river-exit corners (top-left, bottom-right)
    if (Math.abs(x - z) > 2 * H - 34) return false;
    return true;
  };
  // where deck plating exists (false = open void)
  W.isDeck = function (x, z) {
    if (!W.inArena(x, z)) return false;
    if (W.riverDist(x, z) < W.RIVER_HALF) {
      const [ld] = W.laneDist(x, z);
      return ld < W.LANE_HALF - 0.6; // bridges carry lanes over the breach
    }
    return true;
  };
  W.deckThickness = function (x, z) {
    return W.riverDist(x, z) < W.RIVER_HALF + 0.01 ? 0.9 : 2.6;
  };
  W.isBlueSide = (x, z) => x - z < 0;

  // ---------------------------------------------------------------- shader
  // returns rgb for a ground pixel. Rules: deck values stay in the bottom 25%
  // of the value range so every unit reads above it.
  W.makeGround = function (cam, opt = {}) {
    const voidC = K.hex(K.PAL.void);
    const ink = K.hex(K.PAL.ink);
    const tanP = Math.tan(cam.pitch);
    const plate = opt.plate || 2;
    const detail = opt.detail !== false;
    function deckColor(x, z, sh) {
      const [ld, lane] = W.laneDist(x, z);
      const onLane = ld < W.LANE_HALF;
      // plates are 2x2; panels (4 plates) share a tone so the floor reads calm
      const gx = Math.floor(x / plate), gz = Math.floor(z / plate);
      const fx = x / plate - gx, fz = z / plate - gz;
      const px4 = Math.floor(x / (plate * 3)), pz4 = Math.floor(z / (plate * 3));
      const h = K.hash(px4, pz4), h2 = K.hash(gx, gz);
      let c;
      if (onLane) {
        c = h > 0.75 ? R.deck[2] : R.deck[3];
        if (ld > W.LANE_HALF - 0.35) c = R.deck[4];
        else if (ld > W.LANE_HALF - 0.55) c = R.deck[1];
        // territory dots down the lane centre: whose half of the station this is
        if (detail && ld < 0.13) {
          const along = (((x - z) / 2.4) % 1 + 1) % 1;
          if (along < 0.12) c = K.mix(R.deck[3], W.isBlueSide(x, z) ? R.blue[2] : R.red[2], 0.55);
        }
      } else {
        c = h > 0.8 ? R.deck[1] : R.deck[0];
        if (detail && h2 < 0.035) {
          const sl = Math.floor(fx * 8);
          if (sl % 2 === 1 && sl < 7 && fz > 0.25 && fz < 0.75) c = R.dark[0];
        }
      }
      const seam = 0.03;
      const pfx = x / (plate * 3) - px4, pfz = z / (plate * 3) - pz4;
      if (pfx < seam * 0.7 || pfz < seam * 0.7) c = K.mix(c, ink, 0.6);
      else if (fx < seam || fz < seam) c = K.mix(c, ink, onLane ? 0.3 : 0.22);
      if (detail && onLane && fx > 0.07 && fx < 0.12 && fz > 0.07 && fz < 0.12) c = R.deck[4];
      const rd = W.riverDist(x, z);
      if (rd < W.RIVER_HALF + 0.3 && rd >= W.RIVER_HALF && !onLane) c = R.terrain[2];
      if (sh) c = K.mix(c, ink, 0.55);
      return c;
    }
    // cached deck mask for the breach-wall search
    const CR = 0.04, CN = Math.ceil((2 * W.HALF + 8) / CR);
    const cache = new Int8Array(CN * CN).fill(-1);
    function deckCached(x, z) {
      const ix = Math.floor((x + W.HALF + 4) / CR), iz = Math.floor((z + W.HALF + 4) / CR);
      if (ix < 0 || iz < 0 || ix >= CN || iz >= CN) return false;
      const k = iz * CN + ix;
      if (cache[k] < 0) cache[k] = W.isDeck(x, z) ? 1 : 0;
      return cache[k] === 1;
    }
    function voidColor(sx, sy) {
      const ix = Math.floor(sx), iy = Math.floor(sy);
      const h = K.hash(ix * 3 + 11, iy * 5 + 7);
      if (h > 0.9965) return h > 0.9993 ? K.hex(K.PAL.white) : R.blue[4].map((v) => v * 0.6);
      const neb = K.hex(K.PAL.nebula);
      // banded nebula: hard steps, not gradients
      const n = Math.sin(sx * 0.004 + sy * 0.006) + Math.sin(sx * 0.0021 - sy * 0.0047 + 1.3);
      return n > 1.1 ? neb : n > 0.55 ? K.mix(voidC, neb, 0.5) : voidC;
    }
    return function (x, z, sx, sy, sh) {
      if (W.isDeck(x, z)) return deckColor(x, z, sh);
      // breach: look for the deck's front wall below the plane
      for (let t = 0.04; t < 2.7; t += 0.04) {
        const zz = z - t / tanP;
        if (deckCached(x, zz)) {
          if (t > W.deckThickness(x, zz)) break;
          // wall ribs
          let c = t < 0.16 ? R.terrain[3] : t < 0.75 ? R.terrain[1] : R.terrain[0];
          if (t > 0.75 && t < 0.85) c = R.dark[0];
          return c;
        }
      }
      return voidColor(sx, sy);
    };
  };

  // bastion placements (team, x, z)
  W.BASTIONS = [];
  const lanePoint = (lane, t) => {
    // walk along polyline by fraction t
    const L = W.LANES[lane];
    let total = 0; const segs = [];
    for (let i = 0; i < L.length - 1; i++) { const l = Math.hypot(L[i + 1][0] - L[i][0], L[i + 1][1] - L[i][1]); segs.push(l); total += l; }
    let d = t * total;
    for (let i = 0; i < segs.length; i++) {
      if (d <= segs[i]) { const f = d / segs[i]; return [L[i][0] + (L[i + 1][0] - L[i][0]) * f, L[i][1] + (L[i + 1][1] - L[i][1]) * f]; }
      d -= segs[i];
    }
    return L[L.length - 1];
  };
  W.lanePoint = lanePoint;
  for (const lane of ['top', 'mid', 'bot']) {
    for (const t of [0.08, 0.24, lane === 'mid' ? 0.385 : 0.4]) {
      const p = lanePoint(lane, t); W.BASTIONS.push(['blue', p[0], p[1], lane]);
      const q = lanePoint(lane, 1 - t); W.BASTIONS.push(['red', q[0], q[1], lane]);
    }
  }
  // neutral objectives in the breach
  W.OBJECTIVES = [
    { name: 'OVERCORE', x: -30, z: -30 },
    { name: 'SALVAGE HULK', x: 30, z: 30 },
  ];
})();
