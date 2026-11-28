// Shared page boot: sizes the world canvas for the device pixel ratio, waits for fonts.
function boot(draw) {
  const cv = document.getElementById('world');
  const dpr = window.devicePixelRatio || 1;
  cv.width = 1920 * dpr; cv.height = 1080 * dpr;
  const ctx = cv.getContext('2d'); ctx.scale(dpr, dpr);
  document.fonts.ready.then(() => Promise.all([...document.fonts].map(f => f.load()))).then(() => {
    draw(ctx);
    requestAnimationFrame(() => requestAnimationFrame(() => { window.__done = true; }));
  });
}
