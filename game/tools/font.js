// KINCORE font baker: renders the style guide's label face (Inter Display Bold,
// uppercase + digits) into a single-channel atlas the HUD samples.
//
// usage: node tools/font.js [out.kfnt]   (needs Playwright's Chromium)
//
// Layout (little endian):
//   0 char[4] 'KFNT'
//   4 u16 cellW, u16 cellH, u16 cols, u16 rows, u16 baseline, u16 pad
//  16 u8 advance[96]          px advance at cell size, chars 32..127
// 112 u8 pixels[cols*cellW * rows*cellH]   row-major, R8
// Cell for char 127 is solid white: the HUD uses it to draw flat rectangles.
'use strict';
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const CW = 40, CH = 48, COLS = 16, ROWS = 6, SIZE = 36, BASE = 37;
const FONT = `700 ${SIZE}px "Inter Display", "Inter", sans-serif`;

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.setContent('<html><body style="font-family:Inter Display">x</body></html>');
  const res = await page.evaluate(async ({ CW, CH, COLS, ROWS, BASE, FONT }) => {
    await document.fonts.load(FONT);
    const c = document.createElement('canvas');
    c.width = CW * COLS; c.height = CH * ROWS;
    const g = c.getContext('2d');
    g.fillStyle = '#000'; g.fillRect(0, 0, c.width, c.height);
    g.font = FONT; g.fillStyle = '#fff'; g.textBaseline = 'alphabetic';
    const adv = [];
    for (let i = 0; i < 96; i++) {
      const ch = String.fromCharCode(32 + i);
      const cx = (i % COLS) * CW, cy = Math.floor(i / COLS) * CH;
      if (i === 95) { g.fillRect(cx, cy, CW, CH); adv.push(CW); continue; }
      const w = g.measureText(ch).width;
      adv.push(Math.min(CW, Math.round(w)));
      g.fillText(ch, cx + Math.max(0, (CW - w) / 2) * 0 + 1, cy + BASE);
    }
    const d = g.getImageData(0, 0, c.width, c.height).data;
    const px = [];
    for (let k = 0; k < d.length; k += 4) px.push(d[k]);
    return { adv, px };
  }, { CW, CH, COLS, ROWS, BASE, FONT });
  await browser.close();
  const buf = Buffer.alloc(112 + res.px.length);
  buf.write('KFNT', 0, 'ascii');
  [CW, CH, COLS, ROWS, BASE, 0].forEach((v, i) => buf.writeUInt16LE(v, 4 + i * 2));
  res.adv.forEach((v, i) => buf.writeUInt8(v, 16 + i));
  Buffer.from(res.px).copy(buf, 112);
  const out = path.resolve(process.argv[2] || path.join(__dirname, '../assets/kincore.kfnt'));
  fs.writeFileSync(out, buf);
  console.log(`baked font atlas ${CW * COLS}x${CH * ROWS} -> ${out}`);
})();
