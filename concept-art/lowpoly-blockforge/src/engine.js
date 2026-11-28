// KINCORE / BLOCKFORGE concept renderer
// A deliberately tiny flat-shaded software rasterizer, written the way an
// assembly renderer would work: orthographic camera, z-buffer, one colour per
// face picked from a 4-step palette ramp, screen-space ink outlines and a
// single-sample rim light. Everything in the concept images obeys STYLE_GUIDE.md.
(function () {
  const K = (window.K = {});

  // ------------------------------------------------------------------ palette
  const hex = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
  K.hex = hex;
  K.PAL = {
    ink: '#06080F',
    void: '#090C17',
    nebula: '#1A1533',
    white: '#F2F5FA',
  };
  // Each ramp is [shadow, side, face, top, LIGHT]. Steps 0-3 are the only
  // colours a lit face may take; step 4 is reserved for rim light and glow.
  K.RAMPS = {
    deck:    ['#151A26', '#1B212F', '#222938', '#2A3244', '#394258'],
    terrain: ['#1F2533', '#293142', '#343E52', '#434E67', '#5A6684'],
    hull:    ['#343B4B', '#4D566A', '#6F7A92', '#9CA8BF', '#D5DCEA'],
    dark:    ['#181C25', '#212632', '#2B3140', '#373E50', '#4A5266'],
    blue:    ['#0B2257', '#1546A8', '#2264DB', '#3B8BFF', '#8CCBFF'],
    red:     ['#560D19', '#A11B29', '#D9302E', '#FF5A45', '#FFA48C'],
    amber:   ['#5E3C0E', '#A86812', '#E39420', '#FFBE3D', '#FFE08A'],
    violet:  ['#2E1D5C', '#5338B0', '#7B5CE6', '#A48BFF', '#D9CCFF'],
  };
  const RAMP_RGB = {};
  for (const k in K.RAMPS) RAMP_RGB[k] = K.RAMPS[k].map(hex);
  K.RAMP_RGB = RAMP_RGB;
  K.teamRamp = (team) => (team === 'blue' ? 'blue' : team === 'red' ? 'red' : team === 'violet' ? 'violet' : 'amber');

  // material name + team -> {ramp, emissive}
  function resolveMat(mat, team) {
    const tr = K.teamRamp(team);
    switch (mat) {
      case 'paint': return { ramp: RAMP_RGB[tr] };
      case 'glow': return { emissive: RAMP_RGB[tr][4] };
      case 'glowHot': return { emissive: hex(K.PAL.white) };
      case 'amber': return { ramp: RAMP_RGB.amber };
      case 'amberGlow': return { emissive: RAMP_RGB.amber[4] };
      case 'violet': return { ramp: RAMP_RGB.violet };
      case 'violetGlow': return { emissive: RAMP_RGB.violet[4] };
      case 'blue': return { ramp: RAMP_RGB.blue };
      case 'red': return { ramp: RAMP_RGB.red };
      case 'blueGlow': return { emissive: RAMP_RGB.blue[4] };
      case 'redGlow': return { emissive: RAMP_RGB.red[4] };
      default: return { ramp: RAMP_RGB[mat] || RAMP_RGB.hull };
    }
  }

  // ------------------------------------------------------------------ vectors
  const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
  const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const norm = (a) => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };
  K.v = { sub, add, dot, cross, norm };

  // Key light: from upper-left-front. Chosen so the three visible faces of an
  // axis-aligned block always land on three different ramp steps.
  K.LIGHT = norm([-0.5, 0.85, 0.35]);

  // ------------------------------------------------------------------ meshes
  // mesh = { faces: [{ v: [[x,y,z]...], mat, n }] }   faces are convex polygons
  K.mesh = () => ({ faces: [] });

  function finishPrim(faces, mesh) {
    // orient each face normal outward from the primitive centroid (prims are convex)
    let c = [0, 0, 0], cnt = 0;
    for (const f of faces) for (const p of f.v) { c = add(c, p); cnt++; }
    c = c.map((x) => x / cnt);
    for (const f of faces) {
      // newell normal handles degenerate verts
      let n = [0, 0, 0];
      for (let i = 0; i < f.v.length; i++) {
        const a = f.v[i], b = f.v[(i + 1) % f.v.length];
        n[0] += (a[1] - b[1]) * (a[2] + b[2]);
        n[1] += (a[2] - b[2]) * (a[0] + b[0]);
        n[2] += (a[0] - b[0]) * (a[1] + b[1]);
      }
      if (Math.hypot(n[0], n[1], n[2]) < 1e-9) continue;
      n = norm(n);
      let fc = [0, 0, 0];
      for (const p of f.v) fc = add(fc, p);
      fc = fc.map((x) => x / f.v.length);
      if (dot(n, sub(fc, c)) < 0) n = n.map((x) => -x);
      f.n = n;
      mesh.faces.push(f);
    }
    mesh.prims = (mesh.prims || 0) + 1;
    return mesh;
  }

  // Loft between two convex polygons (same vertex count) at heights y0 -> y1.
  // poly points are [x, z]. Covers boxes, wedges, frustums and prisms.
  K.loft = function (mesh, bot, y0, top, y1, mat, opt = {}) {
    const n = bot.length;
    const B = bot.map((p) => [p[0], y0, p[1]]);
    const T = top.map((p) => [p[0], y1, p[1]]);
    const faces = [];
    faces.push({ v: B.slice().reverse(), mat: opt.bottom || mat });
    faces.push({ v: T.slice(), mat: opt.top || mat });
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n;
      const sm = opt.sides && opt.sides[i] ? opt.sides[i] : opt.side || mat;
      faces.push({ v: [B[i], B[j], T[j], T[i]], mat: sm });
    }
    return finishPrim(faces, mesh);
  };

  // axis-aligned box
  K.box = function (mesh, x0, y0, z0, x1, y1, z1, mat, opt = {}) {
    const p = [[x0, z0], [x1, z0], [x1, z1], [x0, z1]];
    return K.loft(mesh, p, y0, p, y1, mat, opt);
  };
  // box with chamfered (bevelled) top: top face inset by b
  K.cbox = function (mesh, x0, y0, z0, x1, y1, z1, b, mat, opt = {}) {
    const p = [[x0, z0], [x1, z0], [x1, z1], [x0, z1]];
    const t = [[x0 + b, z0 + b], [x1 - b, z0 + b], [x1 - b, z1 - b], [x0 + b, z1 - b]];
    return K.loft(mesh, p, y0, t, y1, mat, opt);
  };
  // regular n-gon (max 8 sides by style rule) prism, vertical, centred cx,cz
  K.ngon = (cx, cz, r, n = 8, rot = Math.PI / 8) => {
    const out = [];
    for (let i = 0; i < n; i++) { const a = rot + (i / n) * Math.PI * 2; out.push([cx + Math.cos(a) * r, cz + Math.sin(a) * r]); }
    return out;
  };
  K.prism = function (mesh, cx, cz, r, y0, y1, mat, n = 8, rTop = null, opt = {}) {
    return K.loft(mesh, K.ngon(cx, cz, r, n), y0, K.ngon(cx, cz, rTop == null ? r : rTop, n), y1, mat, opt);
  };
  // horizontal octagonal barrel along -z from (x,y,z0) to z1
  K.barrel = function (mesh, x, y, z0, z1, r, mat, n = 6, rEnd = null, opt = {}) {
    const m = K.mesh();
    K.prism(m, 0, 0, r, 0, Math.abs(z1 - z0), mat, n, rEnd, opt);
    // rotate so prism axis (y) -> (-z)
    const dir = z1 < z0 ? -1 : 1;
    for (const f of m.faces) {
      f.v = f.v.map((p) => [p[0] + x, -p[2] + y, z0 + dir * p[1]]);
      f.n = [f.n[0], -f.n[2], dir * f.n[1]];
      mesh.faces.push(f);
    }
    return mesh;
  };
  // generic transform of everything already in a mesh (or a sub mesh)
  K.xform = function (m, fn, fnN) {
    for (const f of m.faces) { f.v = f.v.map(fn); f.n = norm(fnN(f.n)); }
    return m;
  };
  K.merge = function (into, m) { for (const f of m.faces) into.faces.push(f); into.prims = (into.prims || 0) + (m.prims || 0); return into; };
  K.translate = (m, dx, dy, dz) => K.xform(m, (p) => [p[0] + dx, p[1] + dy, p[2] + dz], (n) => n);
  K.rotY = (m, a) => {
    const c = Math.cos(a), s = Math.sin(a);
    const f = (p) => [p[0] * c + p[2] * s, p[1], -p[0] * s + p[2] * c];
    return K.xform(m, f, f);
  };
  K.rotX = (m, a) => {
    const c = Math.cos(a), s = Math.sin(a);
    const f = (p) => [p[0], p[1] * c - p[2] * s, p[1] * s + p[2] * c];
    return K.xform(m, f, f);
  };
  K.rotZ = (m, a) => {
    const c = Math.cos(a), s = Math.sin(a);
    const f = (p) => [p[0] * c - p[1] * s, p[0] * s + p[1] * c, p[2]];
    return K.xform(m, f, f);
  };
  K.scale = (m, s) => K.xform(m, (p) => [p[0] * s, p[1] * s, p[2] * s], (n) => n);
  // mirror a builder across x=0: call fn twice, second time with mirrored mesh
  K.mirrorX = function (mesh, build) {
    const a = K.mesh(); build(a); K.merge(mesh, a);
    const b = K.mesh(); build(b);
    K.xform(b, (p) => [-p[0], p[1], p[2]], (n) => [-n[0], n[1], n[2]]);
    for (const f of b.faces) f.v.reverse();
    return K.merge(mesh, b);
  };
  K.clone = (m) => ({ faces: m.faces.map((f) => ({ v: f.v.map((p) => p.slice()), mat: f.mat, n: f.n.slice() })) });

  // ------------------------------------------------------------------ camera
  // Orthographic. yaw rotates around +Y, pitch = degrees below horizontal.
  K.camera = function (o) {
    const yaw = ((o.yaw || 0) * Math.PI) / 180, pitch = ((o.pitch == null ? 52 : o.pitch) * Math.PI) / 180;
    const ry = (v) => [v[0] * Math.cos(yaw) + v[2] * Math.sin(yaw), v[1], -v[0] * Math.sin(yaw) + v[2] * Math.cos(yaw)];
    const f = ry([0, -Math.sin(pitch), -Math.cos(pitch)]);
    const r = ry([1, 0, 0]);
    const u = ry([0, Math.cos(pitch), -Math.sin(pitch)]);
    return { f, r, u, target: o.target || [0, 0, 0], scale: o.scale || 40, yaw, pitch };
  };

  // ------------------------------------------------------------------ render
  // opts: { W, H (output px), SS, cam, objects:[{mesh,pos,yaw,team,noShadow,noRim,noOutline}],
  //         ground(x,z,sx,sy,shadowed)->[r,g,b] | null, bg:[r,g,b], outline, rim,
  //         design (design width for line weights) }
  K.render = function (canvas, o) {
    const W = o.W, H = o.H, SS = o.SS || 2;
    const SW = W * SS, SH = H * SS, N = SW * SH;
    const cam = o.cam;
    const unit = (W / (o.design || 1920)) * SS; // SS px per design px
    const OW = Math.max(1, Math.round((o.outline == null ? 2.6 : o.outline) * unit));
    const RW = Math.max(1, Math.round((o.rim == null ? 3.2 : o.rim) * unit));
    const depth = new Float32Array(N).fill(Infinity);
    const obj = new Int32Array(N); // 0 = background
    const face = new Int32Array(N);
    const col = new Uint8ClampedArray(N * 3);
    const shadow = new Uint8Array(N);
    const sc = cam.scale * unit; // SS px per world unit
    const T = cam.target;
    const projS = (p) => {
      const d = [p[0] - T[0], p[1] - T[1], p[2] - T[2]];
      return [SW / 2 + sc * dot(d, cam.r), SH / 2 - sc * dot(d, cam.u), dot(d, cam.f)];
    };
    const L = o.light || K.LIGHT;
    const objInfo = [null];
    let faceId = 1;

    function raster(a, b, c, z, cb) {
      const minx = Math.max(0, Math.floor(Math.min(a[0], b[0], c[0])));
      const maxx = Math.min(SW - 1, Math.ceil(Math.max(a[0], b[0], c[0])));
      const miny = Math.max(0, Math.floor(Math.min(a[1], b[1], c[1])));
      const maxy = Math.min(SH - 1, Math.ceil(Math.max(a[1], b[1], c[1])));
      if (minx > maxx || miny > maxy) return;
      const area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
      if (Math.abs(area) < 1e-9) return;
      const ia = 1 / area;
      for (let y = miny; y <= maxy; y++) {
        const py = y + 0.5;
        for (let x = minx; x <= maxx; x++) {
          const px = x + 0.5;
          let w0 = ((b[0] - px) * (c[1] - py) - (b[1] - py) * (c[0] - px)) * ia;
          let w1 = ((c[0] - px) * (a[1] - py) - (c[1] - py) * (a[0] - px)) * ia;
          let w2 = 1 - w0 - w1;
          if (w0 < -1e-6 || w1 < -1e-6 || w2 < -1e-6) continue;
          cb(y * SW + x, w0 * a[2] + w1 * b[2] + w2 * c[2]);
        }
      }
    }

    // --- geometry pass
    o.objects.forEach((ob) => {
      const id = objInfo.length;
      objInfo.push(ob);
      const cy = Math.cos(ob.yaw || 0), sy = Math.sin(ob.yaw || 0);
      const s = ob.scale || 1;
      const P = ob.pos || [0, 0, 0];
      const tf = (p) => [P[0] + (p[0] * cy + p[2] * sy) * s, P[1] + p[1] * s, P[2] + (-p[0] * sy + p[2] * cy) * s];
      const tn = (n) => [n[0] * cy + n[2] * sy, n[1], -n[0] * sy + n[2] * cy];
      for (const f of ob.mesh.faces) {
        const wv = f.v.map(tf);
        const n = tn(f.n);
        const m = resolveMat(f.mat, ob.team);
        let rgb;
        if (m.emissive) rgb = m.emissive;
        else {
          const l = dot(n, L);
          const band = l > 0.7 ? 3 : l > 0.42 ? 2 : l > 0.12 ? 1 : 0;
          rgb = m.ramp[ob.bandShift ? Math.max(0, Math.min(3, band + ob.bandShift)) : band];
        }
        const sv = wv.map(projS);
        const fid = faceId++;
        for (let i = 1; i < sv.length - 1; i++) {
          raster(sv[0], sv[i], sv[i + 1], 0, (idx, z) => {
            if (z < depth[idx]) {
              depth[idx] = z; obj[idx] = id; face[idx] = fid;
              col[idx * 3] = rgb[0]; col[idx * 3 + 1] = rgb[1]; col[idx * 3 + 2] = rgb[2];
            }
          });
        }
        // hard shadow: project along light onto ground plane y=0
        if (!ob.noShadow && o.shadows !== false) {
          const gv = wv.map((p) => { const t = p[1] / L[1]; return projS([p[0] - L[0] * t, 0, p[2] - L[2] * t]); });
          for (let i = 1; i < gv.length - 1; i++) raster(gv[0], gv[i], gv[i + 1], 0, (idx) => { shadow[idx] = 1; });
        }
      }
    });

    // --- ground / background pass
    // inverse projection onto plane y=0
    const r = cam.r, u = cam.u;
    const det = r[0] * u[2] - r[2] * u[0];
    const bg = o.bg || hex(K.PAL.void);
    for (let y = 0; y < SH; y++) {
      for (let x = 0; x < SW; x++) {
        const idx = y * SW + x;
        if (obj[idx]) continue;
        let rgb = bg;
        if (o.ground) {
          const A = (x + 0.5 - SW / 2) / sc, B = -(y + 0.5 - SH / 2) / sc + u[1] * T[1];
          // A = dx*r0 + dz*r2 ; B = dx*u0 + dz*u2
          const dx = (A * u[2] - B * r[2]) / det, dz = (r[0] * B - u[0] * A) / det;
          rgb = o.ground(T[0] + dx, T[2] + dz, x / SS, y / SS, shadow[idx]) || bg;
        }
        col[idx * 3] = rgb[0]; col[idx * 3 + 1] = rgb[1]; col[idx * 3 + 2] = rgb[2];
      }
    }

    // --- edge pass: ink outline + rim light (screen space, one tap per test)
    const out = new Uint8ClampedArray(col);
    const ink = hex(K.PAL.ink);
    const EPS = o.depthEps || 0.6; // world units
    const dirs = [];
    for (let k = 0; k < 16; k++) { const a = (k / 16) * Math.PI * 2; dirs.push([Math.round(Math.cos(a) * OW), Math.round(Math.sin(a) * OW)]); }
    const half = [];
    for (let k = 0; k < 8; k++) { const a = (k / 8) * Math.PI * 2; half.push([Math.round(Math.cos(a) * OW * 0.5), Math.round(Math.sin(a) * OW * 0.5)]); }
    const rimV = o.rimDir || [0.62, 0.78]; // screen direction toward the back light (down-right)
    const rx = Math.round(rimV[0] * (OW + RW)), ryy = Math.round(rimV[1] * (OW + RW));
    const farther = (i, j) => {
      // is pixel j "behind" pixel i (another object or background)?
      if (!obj[j]) return true;
      if (obj[j] === obj[i]) return depth[j] - depth[i] > EPS * 1.5;
      return depth[j] - depth[i] > EPS * 0.35;
    };
    const fartherRim = (i, j) => {
      if (!obj[j]) return true;
      if (obj[j] === obj[i]) return false;
      return depth[j] - depth[i] > EPS * 0.35;
    };
    for (let y = 0; y < SH; y++) {
      for (let x = 0; x < SW; x++) {
        const i = y * SW + x;
        const id = obj[i];
        if (!id) continue;
        const ob = objInfo[id];
        let isOut = false;
        if (!ob.noOutline) {
          for (const set of [dirs, half]) {
            for (const d of set) {
              const xx = x + d[0], yy = y + d[1];
              if (xx < 0 || yy < 0 || xx >= SW || yy >= SH) continue;
              if (farther(i, yy * SW + xx)) { isOut = true; break; }
            }
            if (isOut) break;
          }
        }
        if (isOut) { out[i * 3] = ink[0]; out[i * 3 + 1] = ink[1]; out[i * 3 + 2] = ink[2]; continue; }
        // rim
        if (!ob.noRim) {
          const xx = x + rx, yy = y + ryy;
          if (xx >= 0 && yy >= 0 && xx < SW && yy < SH && fartherRim(i, yy * SW + xx)) {
            const rc = ob.rimColor || RAMP_RGB[K.teamRamp(ob.team)][4];
            out[i * 3] = rc[0]; out[i * 3 + 1] = rc[1]; out[i * 3 + 2] = rc[2];
            continue;
          }
        }
        // crease: hairline where facets meet (darken 22% toward ink)
        if (o.crease !== false) {
          const j = x + 1 < SW ? i + 1 : i, k2 = y + 1 < SH ? i + SW : i;
          if ((obj[j] === id && face[j] !== face[i]) || (obj[k2] === id && face[k2] !== face[i])) {
            const t = 0.22;
            out[i * 3] = out[i * 3] * (1 - t) + ink[0] * t;
            out[i * 3 + 1] = out[i * 3 + 1] * (1 - t) + ink[1] * t;
            out[i * 3 + 2] = out[i * 3 + 2] * (1 - t) + ink[2] * t;
          }
        }
      }
    }

    // --- downsample SSxSS box
    canvas.width = W; canvas.height = H;
    const ctx = canvas.getContext('2d');
    const img = ctx.createImageData(W, H);
    const inv = 1 / (SS * SS);
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        let R = 0, G = 0, Bc = 0;
        for (let sy2 = 0; sy2 < SS; sy2++) {
          let i = ((y * SS + sy2) * SW + x * SS) * 3;
          for (let sx2 = 0; sx2 < SS; sx2++) { R += out[i]; G += out[i + 1]; Bc += out[i + 2]; i += 3; }
        }
        const o4 = (y * W + x) * 4;
        if (o.transparent) {
          let cov = 0;
          for (let sy2 = 0; sy2 < SS; sy2++) for (let sx2 = 0; sx2 < SS; sx2++) if (obj[(y * SS + sy2) * SW + x * SS + sx2]) cov++;
          if (!cov) { img.data[o4 + 3] = 0; continue; }
          // un-premultiply against background contribution
          let r2 = 0, g2 = 0, b2 = 0;
          for (let sy2 = 0; sy2 < SS; sy2++) for (let sx2 = 0; sx2 < SS; sx2++) { const k = (y * SS + sy2) * SW + x * SS + sx2; if (obj[k]) { r2 += out[k * 3]; g2 += out[k * 3 + 1]; b2 += out[k * 3 + 2]; } }
          img.data[o4] = r2 / cov; img.data[o4 + 1] = g2 / cov; img.data[o4 + 2] = b2 / cov; img.data[o4 + 3] = (255 * cov) / (SS * SS);
          continue;
        }
        img.data[o4] = R * inv; img.data[o4 + 1] = G * inv; img.data[o4 + 2] = Bc * inv; img.data[o4 + 3] = 255;
      }
    }
    ctx.putImageData(img, 0, 0);

    // projection helper in output px for overlays
    const so = cam.scale * (W / (o.design || 1920));
    return {
      proj: (p) => {
        const d = [p[0] - T[0], p[1] - T[1], p[2] - T[2]];
        return [W / 2 + so * dot(d, cam.r), H / 2 - so * dot(d, cam.u)];
      },
      pxPerUnit: so,
    };
  };

  K.yawTo = (dx, dz) => Math.atan2(-dx, -dz); // yaw that points a ship's nose along (dx,dz)
  // ------------------------------------------------------------------ util
  K.hash = (x, y) => { let h = (x * 374761393 + y * 668265263) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
  K.mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
  K.rgb = (c) => `rgb(${c[0] | 0},${c[1] | 0},${c[2] | 0})`;
  K.rgba = (h, a) => { const c = typeof h === 'string' ? hex(h) : h; return `rgba(${c[0]},${c[1]},${c[2]},${a})`; };
})();
