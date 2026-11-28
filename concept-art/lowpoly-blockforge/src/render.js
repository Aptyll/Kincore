// usage: node render.js page.html out.png [width height]
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const [page, out, w = '1920', h = '1080'] = process.argv.slice(2);
  const browser = await chromium.launch();
  const p = await browser.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: 1 });
  p.on('console', (m) => console.log('[page]', m.text()));
  p.on('pageerror', (e) => console.log('[pageerror]', e.message));
  await p.goto('file://' + path.resolve(__dirname, page), { waitUntil: 'commit', timeout: 0 });
  await p.waitForFunction('window.DONE === true', null, { timeout: 900000 });
  const el = await p.$('#out');
  await el.screenshot({ path: out });
  await browser.close();
})();
