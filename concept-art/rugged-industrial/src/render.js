// Render concept pages to PNG: node render.js [page ...]
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const pages = process.argv.slice(2);
  const scale = Number(process.env.SCALE || 2);
  const browser = await chromium.launch();
  for (const p of pages) {
    const ctx = await browser.newContext({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: scale });
    const page = await ctx.newPage();
    page.on('console', m => console.log(`[${p}]`, m.text()));
    page.on('pageerror', e => console.log(`[${p}] ERROR`, e.message));
    await page.goto('file://' + path.resolve(__dirname, p + '.html'));
    await page.waitForFunction('window.__done === true', null, { timeout: 180000 });
    const out = path.resolve(__dirname, '..', (process.env.OUT || '') + p + '.png');
    await page.screenshot({ path: out, fullPage: true });
    console.log('wrote', out);
    await ctx.close();
  }
  await browser.close();
})();
