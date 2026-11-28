// KINCORE / BLOCKFORGE UI kit. Rules (see STYLE_GUIDE.md section 8):
// - panels are opaque, cut at 45 degrees on two opposite corners, 2px border
// - no gradients, no rounded corners, no soft shadows (hard 4px ink offset only)
// - alpha is limited to three steps: 25%, 50%, 100%
// - labels: Inter Display, uppercase, tracked +8%. numbers: JetBrains Mono
(function () {
  const U = (K.ui = {});
  const P = K.PAL, R = K.RAMPS;
  U.C = {
    panel: '#0C1019',
    panel2: '#121826',
    border: R.deck[4],
    text: P.white,
    sub: R.hull[3],
    dim: R.hull[1],
    ink: P.ink,
    blue: R.blue[3], blueL: R.blue[4], blueD: R.blue[1],
    red: R.red[3], redL: R.red[4], redD: R.red[1],
    amber: R.amber[3], amberL: R.amber[4],
    violet: R.violet[3], violetL: R.violet[4],
    energy: R.hull[4],
  };
  U.team = (t) => (t === 'blue' ? U.C.blue : t === 'red' ? U.C.red : U.C.amber);
  U.teamL = (t) => (t === 'blue' ? U.C.blueL : t === 'red' ? U.C.redL : U.C.amberL);

  // chamfer path. cut = size; corners: string of 'tl','tr','br','bl'
  U.path = function (ctx, x, y, w, h, cut = 10, corners = 'tl br') {
    const c = (k) => (corners.includes(k) ? cut : 0);
    ctx.beginPath();
    ctx.moveTo(x + c('tl'), y);
    ctx.lineTo(x + w - c('tr'), y);
    ctx.lineTo(x + w, y + c('tr'));
    ctx.lineTo(x + w, y + h - c('br'));
    ctx.lineTo(x + w - c('br'), y + h);
    ctx.lineTo(x + c('bl'), y + h);
    ctx.lineTo(x, y + h - c('bl'));
    ctx.lineTo(x, y + c('tl'));
    ctx.closePath();
  };
  U.panel = function (ctx, x, y, w, h, o = {}) {
    const cut = o.cut == null ? 10 : o.cut, corners = o.corners || 'tl br';
    if (o.shadow !== false) { ctx.fillStyle = U.C.ink; U.path(ctx, x + 4, y + 4, w, h, cut, corners); ctx.fill(); }
    ctx.fillStyle = o.fill || U.C.panel; U.path(ctx, x, y, w, h, cut, corners); ctx.fill();
    ctx.lineWidth = o.lw || 2; ctx.strokeStyle = o.stroke || U.C.border;
    U.path(ctx, x + 1, y + 1, w - 2, h - 2, Math.max(0, cut - 1), corners); ctx.stroke();
    if (o.accent) { // team accent bar along the top edge
      ctx.fillStyle = o.accent;
      const c = corners.includes('tl') ? cut : 0;
      ctx.fillRect(x + c + 2, y, Math.min(o.accentW || w * 0.35, w - c - 4), 3);
    }
  };
  U.text = function (ctx, s, x, y, o = {}) {
    const size = o.size || 14;
    const fam = o.mono ? "'JetBrains Mono'" : "'Inter Display', 'Inter'";
    ctx.font = `${o.weight || (o.mono ? 700 : 700)} ${size}px ${fam}`;
    ctx.letterSpacing = o.track != null ? o.track + 'px' : o.mono ? '0px' : size * 0.08 + 'px';
    ctx.textAlign = o.align || 'left';
    ctx.textBaseline = o.base || 'alphabetic';
    const str = o.mono || o.keepCase ? s : String(s).toUpperCase();
    if (o.outline) { ctx.lineJoin = 'miter'; ctx.miterLimit = 2; ctx.lineWidth = o.outline; ctx.strokeStyle = o.outlineColor || U.C.ink; ctx.strokeText(str, x, y); }
    ctx.fillStyle = o.color || U.C.text;
    ctx.fillText(str, x, y);
    const wdt = ctx.measureText(str).width;
    ctx.letterSpacing = '0px';
    return wdt;
  };
  // segmented resource bar. ticks every `seg` units of `max`
  U.bar = function (ctx, x, y, w, h, val, max, color, o = {}) {
    ctx.fillStyle = U.C.ink; ctx.fillRect(x - 2, y - 2, w + 4, h + 4);
    ctx.fillStyle = o.back || '#1A1F2C'; ctx.fillRect(x, y, w, h);
    const f = Math.max(0, Math.min(1, val / max));
    if (o.lost) { ctx.fillStyle = U.C.text; ctx.fillRect(x + w * f, y, w * Math.min(1 - f, o.lost / max), h); }
    ctx.fillStyle = color; ctx.fillRect(x, y, w * f, h);
    // top highlight step (flat, one band)
    if (h >= 6) { ctx.fillStyle = o.light || 'rgba(255,255,255,0.25)'; ctx.fillRect(x, y, w * f, Math.max(1, Math.round(h * 0.3))); }
    if (o.seg) {
      ctx.fillStyle = U.C.ink;
      for (let v = o.seg; v < max; v += o.seg) {
        const big = o.bigSeg && v % o.bigSeg === 0;
        const xx = Math.round(x + (v / max) * w);
        ctx.fillRect(xx - (big ? 1 : 0.5), y, big ? 2 : 1, big ? h : Math.ceil(h * 0.55));
      }
    }
  };
  // regular polygon helper (used for rings, markers, octagon badges)
  U.poly = function (ctx, cx, cy, r, n, rot = 0, sy = 1) {
    ctx.beginPath();
    for (let i = 0; i < n; i++) {
      const a = rot + (i / n) * Math.PI * 2;
      const px = cx + Math.cos(a) * r, py = cy + Math.sin(a) * r * sy;
      i ? ctx.lineTo(px, py) : ctx.moveTo(px, py);
    }
    ctx.closePath();
  };
  // ground-plane polygon ring through a projector (world -> design px)
  U.groundRing = function (ctx, P, cx, cz, r, n, y = 0.02, rot = 0) {
    ctx.beginPath();
    for (let i = 0; i < n; i++) {
      const a = rot + (i / n) * Math.PI * 2;
      const p = P([cx + Math.cos(a) * r, y, cz + Math.sin(a) * r]);
      i ? ctx.lineTo(p[0], p[1]) : ctx.moveTo(p[0], p[1]);
    }
    ctx.closePath();
  };
  U.star4 = function (ctx, x, y, r, r2, rot = 0) { // 4-point flash
    ctx.beginPath();
    for (let i = 0; i < 8; i++) {
      const a = rot + (i / 8) * Math.PI * 2, rr = i % 2 ? r2 : r;
      const px = x + Math.cos(a) * rr, py = y + Math.sin(a) * rr;
      i ? ctx.lineTo(px, py) : ctx.moveTo(px, py);
    }
    ctx.closePath();
  };
  // key cap badge
  U.key = function (ctx, k, x, y) {
    ctx.fillStyle = U.C.ink; ctx.fillRect(x - 1, y - 1, 20, 18);
    ctx.fillStyle = U.C.panel2; ctx.fillRect(x, y, 18, 16);
    ctx.strokeStyle = U.C.border; ctx.lineWidth = 1; ctx.strokeRect(x + 0.5, y + 0.5, 17, 15);
    U.text(ctx, k, x + 9, y + 12.5, { size: 11, align: 'center', mono: true, color: U.C.text });
  };

  // ------------------------------------------------------------------ icons
  // All icons: 2-3 flat colours, built from squares, 45-degree wedges and octagons.
  U.icons = {
    rail(ctx, x, y, s, c) {
      ctx.fillStyle = c;
      ctx.save(); ctx.translate(x + s / 2, y + s / 2); ctx.rotate(-Math.PI / 4);
      ctx.fillRect(-s * 0.38, -s * 0.16, s * 0.62, s * 0.08);
      ctx.fillRect(-s * 0.38, s * 0.08, s * 0.62, s * 0.08);
      ctx.fillStyle = U.C.text; ctx.fillRect(-s * 0.3, -s * 0.035, s * 0.72, s * 0.07);
      ctx.beginPath(); ctx.moveTo(s * 0.42, -s * 0.1); ctx.lineTo(s * 0.52, 0); ctx.lineTo(s * 0.42, s * 0.1); ctx.fill();
      ctx.restore();
    },
    fold(ctx, x, y, s, c) {
      ctx.fillStyle = c;
      for (let i = 0; i < 3; i++) {
        const ox = x + s * (0.18 + i * 0.22), cy = y + s / 2;
        ctx.globalAlpha = i === 2 ? 1 : i === 1 ? 0.5 : 0.25;
        ctx.beginPath(); ctx.moveTo(ox, cy - s * 0.26); ctx.lineTo(ox + s * 0.16, cy); ctx.lineTo(ox, cy + s * 0.26); ctx.lineTo(ox + s * 0.08, cy); ctx.closePath(); ctx.fill();
      }
      ctx.globalAlpha = 1;
    },
    spike(ctx, x, y, s, c) {
      const cx = x + s / 2, cy = y + s / 2;
      ctx.lineWidth = s * 0.07; ctx.strokeStyle = c;
      U.poly(ctx, cx, cy, s * 0.34, 8, Math.PI / 8); ctx.stroke();
      ctx.fillStyle = c; U.poly(ctx, cx, cy, s * 0.14, 4, 0); ctx.fill();
      ctx.fillStyle = U.C.text; U.poly(ctx, cx, cy, s * 0.06, 4, 0); ctx.fill();
    },
    overcharge(ctx, x, y, s, c) {
      ctx.fillStyle = c;
      ctx.beginPath();
      const p = [[0.58, 0.1], [0.26, 0.54], [0.48, 0.54], [0.36, 0.9], [0.76, 0.42], [0.54, 0.42], [0.7, 0.1]];
      p.forEach((q, i) => (i ? ctx.lineTo(x + q[0] * s, y + q[1] * s) : ctx.moveTo(x + q[0] * s, y + q[1] * s)));
      ctx.closePath(); ctx.fill();
      ctx.strokeStyle = U.C.text; ctx.lineWidth = s * 0.035; ctx.stroke();
    },
    boost(ctx, x, y, s, c) {
      ctx.fillStyle = c;
      for (let i = 0; i < 2; i++) {
        const oy = y + s * (0.22 + i * 0.26);
        ctx.beginPath(); ctx.moveTo(x + s * 0.2, oy + s * 0.28); ctx.lineTo(x + s * 0.5, oy); ctx.lineTo(x + s * 0.8, oy + s * 0.28); ctx.lineTo(x + s * 0.66, oy + s * 0.28); ctx.lineTo(x + s * 0.5, oy + s * 0.14); ctx.lineTo(x + s * 0.34, oy + s * 0.28); ctx.closePath(); ctx.fill();
      }
    },
    repair(ctx, x, y, s, c) {
      ctx.fillStyle = c;
      ctx.fillRect(x + s * 0.4, y + s * 0.18, s * 0.2, s * 0.64);
      ctx.fillRect(x + s * 0.18, y + s * 0.4, s * 0.64, s * 0.2);
      ctx.fillStyle = U.C.text; ctx.fillRect(x + s * 0.45, y + s * 0.45, s * 0.1, s * 0.1);
    },
    // ship class glyphs (top-down silhouettes, used in roster/minimap/feed)
    cls(ctx, kind, cx, cy, s, c) {
      ctx.fillStyle = c;
      const shapes = {
        lancer: [[0, -0.5], [0.12, -0.1], [0.42, 0.25], [0.42, 0.4], [0.12, 0.3], [0.1, 0.45], [-0.1, 0.45], [-0.12, 0.3], [-0.42, 0.4], [-0.42, 0.25], [-0.12, -0.1]],
        bulwark: [[0, -0.5], [0.3, -0.25], [0.36, 0.38], [0.24, 0.48], [-0.24, 0.48], [-0.36, 0.38], [-0.3, -0.25]],
        razor: [[0, -0.5], [0.14, -0.15], [0.48, 0.2], [0.5, 0.45], [0.14, 0.3], [0, 0.4], [-0.14, 0.3], [-0.5, 0.45], [-0.48, 0.2], [-0.14, -0.15]],
        warden: null,
        mauler: [[-0.3, -0.3], [-0.22, -0.5], [-0.12, -0.5], [-0.12, -0.3], [0.12, -0.3], [0.12, -0.5], [0.22, -0.5], [0.3, -0.3], [0.32, 0.45], [-0.32, 0.45]],
      };
      if (kind === 'warden') {
        U.poly(ctx, cx, cy, s * 0.28, 8, Math.PI / 8); ctx.fill();
        for (const [dx, dy] of [[-0.36, -0.2], [0.36, -0.2], [-0.33, 0.3], [0.33, 0.3]]) { U.poly(ctx, cx + dx * s, cy + dy * s, s * 0.12, 8, Math.PI / 8); ctx.fill(); }
        return;
      }
      ctx.beginPath();
      shapes[kind].forEach((q, i) => (i ? ctx.lineTo(cx + q[0] * s, cy + q[1] * s) : ctx.moveTo(cx + q[0] * s, cy + q[1] * s)));
      ctx.closePath(); ctx.fill();
    },
  };

  // mouse cursors (drawn, 1px ink outline + 2px white)
  U.cursorAttack = function (ctx, x, y) {
    ctx.save(); ctx.translate(x, y);
    const draw = () => {
      ctx.beginPath();
      // blocky crosshair with 4 wedge ticks
      for (const a of [0, 1, 2, 3]) {
        ctx.save(); ctx.rotate((a * Math.PI) / 2);
        ctx.moveTo(-3, -16); ctx.lineTo(3, -16); ctx.lineTo(3, -8); ctx.lineTo(0, -5); ctx.lineTo(-3, -8); ctx.closePath();
        ctx.restore();
      }
    };
    ctx.lineWidth = 4; ctx.strokeStyle = U.C.ink;
    for (const a of [0, 1, 2, 3]) {
      ctx.save(); ctx.rotate((a * Math.PI) / 2);
      ctx.beginPath(); ctx.moveTo(-3, -17); ctx.lineTo(3, -17); ctx.lineTo(3, -8); ctx.lineTo(0, -5); ctx.lineTo(-3, -8); ctx.closePath();
      ctx.stroke(); ctx.fillStyle = U.C.redL; ctx.fill();
      ctx.restore();
    }
    ctx.fillStyle = U.C.ink; ctx.fillRect(-3, -3, 6, 6);
    ctx.fillStyle = U.C.text; ctx.fillRect(-1.5, -1.5, 3, 3);
    ctx.restore();
  };
})();
