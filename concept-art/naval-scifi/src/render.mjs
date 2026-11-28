// Usage: node render.mjs [page ...] [--dpr=N] [--out=dir]
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const dpr = Number((args.find(a => a.startsWith('--dpr=')) || '--dpr=2').split('=')[1]);
const out = (args.find(a => a.startsWith('--out=')) || `--out=${path.join(here, '..')}`).split('=')[1];
const pages = args.filter(a => !a.startsWith('--'));
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: dpr });
for (const p of pages) {
  const page = await ctx.newPage();
  page.on('console', m => console.log(`[${p}]`, m.text()));
  page.on('pageerror', e => console.log(`[${p}] ERROR`, e.message));
  await page.goto('file://' + path.join(here, `${p}.html`));
  await page.waitForFunction(() => window.__done === true, null, { timeout: 30000 });
  await page.screenshot({ path: path.join(out, `${p}.png`) });
  console.log('wrote', path.join(out, `${p}.png`));
  await page.close();
}
await browser.close();
