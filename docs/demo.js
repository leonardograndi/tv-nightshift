// Live demo: same math as tv-nightshift.m (strength -> Kelvin -> RGB gamma multipliers),
// applied per pixel to a tiny pixel-art desktop drawn on a canvas.
(() => {
  const kelvinToRGB = (k) => {
    const t = k / 100;
    const R = t <= 66 ? 255 : 329.698727446 * Math.pow(t - 60, -0.1332047592);
    const G = t <= 66 ? 99.4708025861 * Math.log(t) - 161.1195681661 : 288.1221695283 * Math.pow(t - 60, -0.0755148492);
    const B = t >= 66 ? 255 : t <= 19 ? 0 : 138.5177312231 * Math.log(t - 10) - 305.0447927307;
    return [R, G, B].map((v) => Math.min(Math.max(v, 0), 255) / 255);
  };
  const strengthToKelvin = (s) => 6500 - Math.max(0, Math.min(1, s)) * 3800;
  const strengthToRGB = (s) => {
    const w = kelvinToRGB(6500), c = kelvinToRGB(strengthToKelvin(s));
    return c.map((v, i) => Math.min(1, v / w[i]));
  };

  // 96x54 cold-looking desktop scene
  const W = 96, H = 54;
  const drawScene = (ctx) => {
    const px = (x, y, w, h, c) => { ctx.fillStyle = c; ctx.fillRect(x, y, w, h); };
    for (let y = 0; y < H; y++) {
      const t = y / H;
      px(0, y, W, 1, `rgb(${70 + 60 * t | 0},${130 + 60 * t | 0},${210 + 30 * t | 0})`);
    }
    // hills on wallpaper
    for (let x = 0; x < W; x++) {
      const h1 = Math.max(0, 14 - Math.abs(x - 22) / 2.2), h2 = Math.max(0, 10 - Math.abs(x - 70) / 2.6);
      px(x, H - 6 - h1, 1, h1, '#3d6fb0');
      if (h2 > h1) px(x, H - 6 - h2, 1, h2 - 0, '#335f9c');
    }
    px(0, 0, W, 3, '#e8eef8');                     // menu bar
    px(2, 1, 2, 1, '#5a6578'); px(7, 1, 6, 1, '#5a6578'); px(16, 1, 5, 1, '#5a6578'); px(84, 1, 10, 1, '#5a6578');
    // window
    px(12, 8, 52, 32, '#f4f7fc'); px(12, 8, 52, 4, '#d9e1ee');
    px(14, 9, 2, 2, '#ff6b5e'); px(17, 9, 2, 2, '#ffc04a'); px(20, 9, 2, 2, '#3fcf6b');
    for (let i = 0; i < 6; i++) px(16, 15 + i * 4, 18 + ((i * 7) % 20), 2, '#9fb1cc');
    px(40, 15, 20, 20, '#cfe0ff'); px(44, 19, 12, 12, '#7fa6e6');
    // second window
    px(58, 22, 30, 20, '#ffffff'); px(58, 22, 30, 3, '#dfe6f2');
    for (let i = 0; i < 3; i++) px(61, 28 + i * 4, 22 - i * 5, 2, '#b8c6dc');
    // dock
    px(26, H - 6, 44, 5, 'rgba(255,255,255,.55)');
    ['#4aa3ff', '#ff8a3d', '#5ad17b', '#b07aff', '#ffcf3d', '#ff5f8a'].forEach((c, i) => px(28 + i * 7, H - 5, 5, 3, c));
  };

  document.querySelectorAll('[data-nightshift-demo]').forEach((root) => {
    const canvas = root.querySelector('canvas');
    const toggle = root.querySelector('[data-toggle]');
    const slider = root.querySelector('[data-strength]');
    const readout = root.querySelector('[data-readout]');
    canvas.width = W; canvas.height = H;
    const ctx = canvas.getContext('2d');
    drawScene(ctx);
    const base = ctx.getImageData(0, 0, W, H);
    let on = toggle.getAttribute('aria-pressed') === 'true';

    const render = () => {
      const s = slider.value / 100;
      const [r, g, b] = on ? strengthToRGB(s) : [1, 1, 1];
      const out = new ImageData(new Uint8ClampedArray(base.data), W, H);
      for (let i = 0; i < out.data.length; i += 4) {
        out.data[i] *= r; out.data[i + 1] *= g; out.data[i + 2] *= b;
      }
      ctx.putImageData(out, 0, 0);
      toggle.setAttribute('aria-pressed', String(on));
      root.dataset.on = on;
      slider.disabled = !on;
      if (readout) readout.textContent = on
        ? `${Math.round(strengthToKelvin(s))}K · RGB ${r.toFixed(2)}/${g.toFixed(2)}/${b.toFixed(2)}`
        : `6500K · RGB 1.00/1.00/1.00`;
    };
    toggle.addEventListener('click', () => { on = !on; render(); });
    slider.addEventListener('input', render);
    render();
  });

  document.querySelectorAll('[data-copy]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const text = document.querySelector(btn.dataset.copy).innerText;
      try { await navigator.clipboard.writeText(text); btn.dataset.state = 'done'; }
      catch { btn.dataset.state = 'error'; }
      const label = btn.querySelector('span') || btn;
      const old = label.dataset.label || label.textContent;
      label.dataset.label = old;
      label.textContent = btn.dataset.state === 'done' ? 'COPIED!' : 'SELECT & COPY';
      setTimeout(() => { label.textContent = old; delete btn.dataset.state; }, 1600);
    });
  });
})();
