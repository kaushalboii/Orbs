(() => {
  'use strict';

  const WHEEL_FORMATS = [
    { id: 'png',  label: 'PNG',  sub: 'Lossless', mime: 'image/png',       ext: 'png',  available: true,  lossy: false, opaque: false },
    { id: 'jpg',  label: 'JPG',  sub: 'Compact',  mime: 'image/jpeg',      ext: 'jpg',  available: true,  lossy: true,  opaque: true  },
    { id: 'svg',  label: 'SVG',  sub: 'Scalable', mime: 'image/svg+xml',   ext: 'svg',  available: true,  lossy: false, opaque: false },
    { id: 'webp', label: 'WEBP', sub: 'Web',      mime: 'image/webp',      ext: 'webp', available: true,  lossy: true,  opaque: false },
    { id: 'pdf',  label: 'PDF',  sub: 'Document', mime: 'application/pdf', ext: 'pdf',  available: true,  lossy: false, opaque: true  },
    { id: 'ico',  label: 'ICO',  sub: 'Icon',     mime: 'image/x-icon',    ext: 'ico',  available: true,  lossy: false, opaque: false },
    { id: 'bmp',  label: 'BMP',  sub: 'Bitmap',   mime: 'image/bmp',       ext: 'bmp',  available: true,  lossy: false, opaque: true  },
    { id: 'heic', label: 'HEIC', sub: 'macOS',    mime: 'image/heic',      ext: 'heic', available: false, lossy: true,  opaque: false }
  ];

  const EXTRA_FORMATS = [
    { id: 'avif', label: 'AVIF', sub: 'macOS', available: false },
    { id: 'icns', label: 'ICNS', sub: 'macOS', available: false },
    { id: 'tiff', label: 'TIFF', sub: 'macOS', available: false },
    { id: 'gif',  label: 'GIF',  sub: 'macOS', available: false },
    { id: 'psd',  label: 'PSD',  sub: 'macOS', available: false },
    { id: 'tga',  label: 'TGA',  sub: 'macOS', available: false },
    { id: 'jp2',  label: 'JP2',  sub: 'macOS', available: false },
    { id: 'exr',  label: 'EXR',  sub: 'macOS', available: false }
  ];

  const CX = 194, CY = 194, INNER_R = 84, OUTER_R = 166, GAP_DEG = 3.0;
  const RING_C = 2 * Math.PI * 62;
  const MAX_WEB_BYTES = 100 * 1024 * 1024;
  const MAX_DIM = 16000;

  const state = {
    mode: 'idle',
    hidden: false,
    files: [],
    hoveredId: null,
    optionsOpen: false,
    moreOpen: false,
    menuOpen: false,
    removeBG: false,
    quality: 85,
    resize: 'original',
    saveFolder: 'Downloads/Orbs',
    progress: 0,
    progressLabel: '0%',
    activeFmt: null,
    savedItems: [],
    errorMsg: '',
    cancel: false,
    previewItem: null
  };

  // Elements
  const macFrame = document.getElementById('macFrame');
  const desktopFilesEl = document.getElementById('desktopFiles');
  const orbWindow = document.getElementById('orbWindow');
  const orbArena = document.getElementById('orbArena');
  const wheelGlassLayer = document.getElementById('wheelGlassLayer');
  const wheelSvg = document.getElementById('wheelSvg');
  const centerOrb = document.getElementById('centerOrb');
  const orbBody = document.getElementById('orbBody');
  const progBar = document.getElementById('progBar');
  const dismissBtn = document.getElementById('dismissBtn');
  const orbBar = document.getElementById('orbBar');
  const optionsPop = document.getElementById('optionsPop');
  const morePop = document.getElementById('morePop');
  const qualSlider = document.getElementById('qualSlider');
  const qualVal = document.getElementById('qualVal');
  const bgPopToggle = document.getElementById('bgPopToggle');
  const saveModeSelect = document.getElementById('saveModeSelect');
  const outputShelf = document.getElementById('outputShelf');
  const finderBar = document.getElementById('finderBar');
  const shelfFolderName = document.getElementById('shelfFolderName');
  const shelfCount = document.getElementById('shelfCount');
  const shelfList = document.getElementById('shelfList');
  const shelfFoot = document.getElementById('shelfFoot');
  const saveAllBtn = document.getElementById('saveAllBtn');
  const clearShelfBtn = document.getElementById('clearShelfBtn');
  const welcomeWin = document.getElementById('welcomeWin');
  const welContinueBtn = document.getElementById('welContinueBtn');
  const openWelcomeBtn = document.getElementById('openWelcomeBtn');
  const previewModal = document.getElementById('previewModal');
  const prevTitle = document.getElementById('prevTitle');
  const prevImg = document.getElementById('prevImg');
  const prevMeta = document.getElementById('prevMeta');
  const prevCloseBtn = document.getElementById('prevCloseBtn');
  const prevDlBtn = document.getElementById('prevDlBtn');
  const realFileInput = document.getElementById('realFileInput');
  const browseRealBtn = document.getElementById('browseRealBtn');
  const batchDemoBtn = document.getElementById('batchDemoBtn');
  const quickBgDemoBtn = document.getElementById('quickBgDemoBtn');
  const summonDemoBtn = document.getElementById('summonDemoBtn');
  const resetDesktopBtn = document.getElementById('resetDesktopBtn');
  const mbOrbsBtn = document.getElementById('mbOrbsBtn');
  const mbDropdown = document.getElementById('mbDropdown');
  const mbClock = document.getElementById('mbClock');
  const copyBtn = document.getElementById('copyBtn');
  const scrollProgress = document.getElementById('scrollProgress');
  const playTourBtn = document.getElementById('playTourBtn');
  const tourCursor = document.getElementById('tourCursor');
  const tourStatus = document.getElementById('tourStatus');
  const idleOpacityRange = document.getElementById('idleOpacityRange');
  const idleOpacityVal = document.getElementById('idleOpacityVal');
  const lowPowerBtn = document.getElementById('lowPowerBtn');

  // ============================================================
  // REAL OPTICAL LIQUID GLASS DISPLACEMENT MAP (Snell's Law Bezels)
  // Generates a smooth convex bezel normal map locally on canvas so
  // feDisplacementMap physically bends background pixels at the orb rim.
  // ============================================================
  (function buildLiquidLensMap() {
    const lensImg = document.getElementById('orbsLensMap');
    if (!lensImg) return;
    try {
      const N = 160;
      const c = document.createElement('canvas');
      c.width = N; c.height = N;
      const ctx = c.getContext('2d');
      const img = ctx.createImageData(N, N);
      const d = img.data;
      const half = (N - 1) / 2;
      for (let y = 0; y < N; y++) {
        for (let x = 0; x < N; x++) {
          const nx = (x - half) / half;
          const ny = (y - half) / half;
          const r = Math.hypot(nx, ny);
          let dx = 0, dy = 0;
          if (r > 0.42 && r < 1.0) {
            // Smooth convex rim slope peaking near the outer glass curvature
            const t = (r - 0.42) / 0.58;
            const bend = Math.sin(t * Math.PI) * (0.35 + 0.65 * t) * 0.92;
            dx = (nx / r) * bend;
            dy = (ny / r) * bend;
          }
          const idx = (y * N + x) * 4;
          d[idx]     = Math.max(0, Math.min(255, Math.round(128 + dx * 126)));
          d[idx + 1] = Math.max(0, Math.min(255, Math.round(128 + dy * 126)));
          d[idx + 2] = 128;
          d[idx + 3] = 255;
        }
      }
      ctx.putImageData(img, 0, 0);
      lensImg.setAttribute('href', c.toDataURL('image/png'));
    } catch {}
  })();

  // ============================================================
  // LIVE CUSTOMIZATION (Glass Style, Orb Size, Opacity, Studio, Low-Power)
  // ============================================================
  const cust = (() => {
    const defaults = { glass: 'regular', orbSize: '1', idleOpacity: 100, backdrop: null, lowPower: false };
    try { return { ...defaults, ...JSON.parse(localStorage.getItem('orbs-cust-v2') || '{}') }; } catch { return defaults; }
  })();
  function saveCust() { try { localStorage.setItem('orbs-cust-v2', JSON.stringify(cust)); } catch {} }
  function applyCust() {
    macFrame.dataset.glass = cust.glass;
    macFrame.dataset.lowpower = String(Boolean(cust.lowPower));
    const resolvedTheme = document.documentElement.getAttribute('data-theme') || 'light';
    macFrame.dataset.backdrop = cust.backdrop || (resolvedTheme === 'dark' ? 'obsidian' : 'pearl');
    document.documentElement.style.setProperty('--orb-scale', cust.orbSize);
    document.documentElement.style.setProperty('--orb-idle-opacity', String(cust.idleOpacity / 100));
    idleOpacityRange.value = String(cust.idleOpacity);
    idleOpacityVal.textContent = `${cust.idleOpacity}%`;
    lowPowerBtn.textContent = cust.lowPower ? 'On' : 'Off';
    document.querySelectorAll('[data-glass]').forEach(b => b.classList.toggle('active', b.dataset.glass === cust.glass));
    document.querySelectorAll('[data-orbsize]').forEach(b => b.classList.toggle('active', b.dataset.orbsize === cust.orbSize));
    document.querySelectorAll('[data-backdrop]').forEach(b => b.classList.toggle('active', b.dataset.backdrop === macFrame.dataset.backdrop));
  }
  document.querySelectorAll('[data-glass]').forEach(b => b.addEventListener('click', () => { cust.glass = b.dataset.glass; applyCust(); saveCust(); }));
  document.querySelectorAll('[data-orbsize]').forEach(b => b.addEventListener('click', () => { cust.orbSize = b.dataset.orbsize; applyCust(); saveCust(); }));
  document.querySelectorAll('[data-backdrop]').forEach(b => b.addEventListener('click', () => { cust.backdrop = b.dataset.backdrop; applyCust(); saveCust(); }));
  idleOpacityRange.addEventListener('input', () => { cust.idleOpacity = Number(idleOpacityRange.value); applyCust(); saveCust(); });
  lowPowerBtn.addEventListener('click', () => { cust.lowPower = !cust.lowPower; applyCust(); saveCust(); });

  // ============================================================
  // LIVE SYSTEM THEME (Auto follows macOS / OS appearance!)
  // ============================================================
  const mqDark = window.matchMedia('(prefers-color-scheme: dark)');
  const themeButtons = [...document.querySelectorAll('[data-theme-pref]')];

  function applyAppearance(pref) {
    const resolved = pref === 'system' ? (mqDark.matches ? 'dark' : 'light') : pref;
    document.documentElement.setAttribute('data-theme', resolved);
    document.documentElement.setAttribute('data-appearance', pref);
    themeButtons.forEach(b => b.classList.toggle('active', b.dataset.themePref === pref));
    document.querySelectorAll('.theme-swap').forEach(img => {
      img.src = resolved === 'dark' ? img.dataset.dark : img.dataset.light;
    });
    if (!cust.backdrop) macFrame.dataset.backdrop = resolved === 'dark' ? 'obsidian' : 'pearl';
    document.querySelectorAll('[data-backdrop]').forEach(b => b.classList.toggle('active', b.dataset.backdrop === macFrame.dataset.backdrop));
    try { localStorage.setItem('orbs-appearance', pref); } catch {}
  }

  let currentPref = (() => { try { return localStorage.getItem('orbs-appearance') || 'system'; } catch { return 'system'; } })();
  applyAppearance(currentPref);
  mqDark.addEventListener('change', () => { if (currentPref === 'system') applyAppearance('system'); });
  themeButtons.forEach(btn => btn.addEventListener('click', () => { currentPref = btn.dataset.themePref; applyAppearance(currentPref); }));

  // ============================================================
  // KINETIC SCROLL PROGRESS + REVEALS + MAGNETIC CTAs
  // ============================================================
  window.addEventListener('scroll', () => {
    const max = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
    scrollProgress.style.width = `${Math.min(100, (window.scrollY / max) * 100).toFixed(2)}%`;
  }, { passive: true });

  const io = new IntersectionObserver(entries => {
    entries.forEach(e => { if (e.isIntersecting) { e.target.classList.add('is-in'); io.unobserve(e.target); } });
  }, { threshold: 0.12 });
  document.querySelectorAll('.reveal').forEach(el => io.observe(el));

  document.querySelectorAll('.magnetic').forEach(el => {
    el.addEventListener('pointermove', e => {
      const r = el.getBoundingClientRect();
      const dx = (e.clientX - (r.left + r.width / 2)) * 0.12;
      const dy = (e.clientY - (r.top + r.height / 2)) * 0.15;
      el.style.transform = `translate(${dx.toFixed(1)}px, ${dy.toFixed(1)}px)`;
    });
    el.addEventListener('pointerleave', () => { el.style.transform = ''; });
  });

  // ============================================================
  // SAMPLE ASSETS & DESKTOP ICONS
  // ============================================================
  function createSampleCanvas(kind) {
    const c = document.createElement('canvas'); c.width = 720; c.height = 540;
    const ctx = c.getContext('2d');
    if (kind === 'object') {
      ctx.fillStyle = '#e7edf5'; ctx.fillRect(0, 0, 720, 540);
      ctx.fillStyle = '#181c26'; ctx.beginPath(); ctx.arc(360, 270, 148, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#cfd8e8'; ctx.beginPath(); ctx.arc(360, 270, 96, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#10141c'; ctx.beginPath(); ctx.arc(360, 270, 52, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#ffffff'; ctx.beginPath(); ctx.arc(336, 246, 14, 0, Math.PI * 2); ctx.fill();
    } else if (kind === 'alpine') {
      const g = ctx.createLinearGradient(0, 0, 0, 380);
      g.addColorStop(0, '#3a5680'); g.addColorStop(0.55, '#a8bdd8'); g.addColorStop(1, '#f4e8de');
      ctx.fillStyle = g; ctx.fillRect(0, 0, 720, 540);
      ctx.fillStyle = '#fff'; ctx.beginPath(); ctx.arc(520, 150, 52, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#40526c'; ctx.beginPath(); ctx.moveTo(0, 540); ctx.lineTo(0, 320); ctx.lineTo(220, 200); ctx.lineTo(440, 310); ctx.lineTo(610, 225); ctx.lineTo(720, 290); ctx.lineTo(720, 540); ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#161f2e'; ctx.beginPath(); ctx.moveTo(0, 540); ctx.lineTo(140, 380); ctx.lineTo(350, 440); ctx.lineTo(540, 325); ctx.lineTo(720, 405); ctx.lineTo(720, 540); ctx.closePath(); ctx.fill();
    } else if (kind === 'logo') {
      ctx.fillStyle = '#f8f9fb'; ctx.fillRect(0, 0, 720, 540);
      ctx.fillStyle = '#111318'; ctx.beginPath(); ctx.roundRect(210, 120, 300, 300, 72); ctx.fill();
      ctx.strokeStyle = '#ffffff'; ctx.lineWidth = 20; ctx.beginPath(); ctx.arc(360, 270, 88, 0, Math.PI * 2); ctx.stroke();
      ctx.fillStyle = '#ffffff'; ctx.beginPath(); ctx.arc(360, 270, 30, 0, Math.PI * 2); ctx.fill();
    } else {
      ctx.fillStyle = '#dce3ee'; ctx.fillRect(0, 0, 720, 540);
      ctx.fillStyle = '#fff'; ctx.beginPath(); ctx.roundRect(150, 70, 420, 400, 20); ctx.fill();
      ctx.fillStyle = '#111318'; ctx.font = '700 42px -apple-system, sans-serif'; ctx.fillText('Orbs Spec', 200, 165);
      ctx.fillStyle = '#9aa4b5'; for (let i = 0; i < 6; i++) ctx.fillRect(200, 210 + i * 32, i % 2 === 0 ? 310 : 240, 13);
    }
    return c;
  }

  const SAMPLES = [
    { name: 'camera.png', ext: 'png', formatId: 'png', sizeBytes: 184020, kind: 'object' },
    { name: 'alpine.jpg', ext: 'jpg', formatId: 'jpg', sizeBytes: 124600, kind: 'alpine' },
    { name: 'mark.png',   ext: 'png', formatId: 'png', sizeBytes: 86200,  kind: 'logo' },
    { name: 'spec.pdf',   ext: 'pdf', formatId: 'pdf', sizeBytes: 162400, kind: 'doc' }
  ].map(s => {
    const canvas = createSampleCanvas(s.kind);
    return { ...s, canvasSource: canvas, thumbURL: canvas.toDataURL('image/png'), width: canvas.width, height: canvas.height };
  });

  SAMPLES.forEach((s, idx) => {
    const btn = document.createElement('button');
    btn.type = 'button'; btn.className = 'desk-file'; btn.draggable = true;
    btn.innerHTML = `<img src="${s.thumbURL}" alt="${s.name}" /><span class="f-name">${s.name}</span><span class="f-meta">${fmtBytes(s.sizeBytes)}</span>`;
    btn.addEventListener('click', () => { stopTour(); stageFiles([s]); });
    btn.addEventListener('dragstart', e => {
      stopTour();
      e.dataTransfer.setData('text/orbs-sample', String(idx));
      e.dataTransfer.effectAllowed = 'copy';
    });
    desktopFilesEl.appendChild(btn);
  });

  const moreCap = document.createElement('div');
  moreCap.className = 'more-caption';
  moreCap.textContent = 'Native ImageIO formats inside Orbs.app for macOS';
  morePop.appendChild(moreCap);
  EXTRA_FORMATS.forEach(fmt => {
    const b = document.createElement('button');
    b.type = 'button'; b.className = 'more-item';
    b.textContent = fmt.label;
    b.title = `${fmt.label} — available natively inside Orbs.app on macOS`;
    b.disabled = !fmt.available;
    morePop.appendChild(b);
  });

  function tickClock() { mbClock.textContent = new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }); }
  let clockInterval = null;
  let desktopInView = true;
  function syncPowerState() {
    const active = !document.hidden && desktopInView;
    macFrame.dataset.paused = String(!active);
    if (active && !clockInterval) {
      tickClock();
      clockInterval = setInterval(tickClock, 30000);
    } else if (!active && clockInterval) {
      clearInterval(clockInterval);
      clockInterval = null;
    }
  }
  const desktopIO = new IntersectionObserver(entries => {
    desktopInView = entries[0] ? entries[0].isIntersecting : true;
    syncPowerState();
  }, { threshold: 0.05 });
  desktopIO.observe(macFrame);
  document.addEventListener('visibilitychange', syncPowerState);
  syncPowerState();

  macFrame.addEventListener('pointermove', e => {
    const r = centerOrb.getBoundingClientRect();
    const lx = (((e.clientX - r.left) / Math.max(1, r.width)) * 100).toFixed(1);
    const ly = (((e.clientY - r.top) / Math.max(1, r.height)) * 100).toFixed(1);
    document.documentElement.style.setProperty('--lx', `${Math.min(95, Math.max(5, lx))}%`);
    document.documentElement.style.setProperty('--ly', `${Math.min(95, Math.max(5, ly))}%`);
  });

  copyBtn.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(document.getElementById('xattrCmd').textContent.trim());
      copyBtn.textContent = 'Copied'; setTimeout(() => { copyBtn.textContent = 'Copy'; }, 1400);
    } catch {}
  });

  function fmtBytes(b) {
    if (b < 1024) return `${b} B`;
    if (b < 1024 * 1024) return `${(b / 1024).toFixed(1)} KB`;
    return `${(b / (1024 * 1024)).toFixed(1)} MB`;
  }
  function sanitizeName(raw) {
    return (raw || 'orb-file').replace(/[\/\\:<>|?*"\x00-\x1f]/g, '_').replace(/\.\.+/g, '_').slice(0, 120) || 'orb-file';
  }
  function uniqueName(base, ext) {
    const used = new Set(state.savedItems.map(i => i.name));
    let name = `${base}.${ext}`, n = 2;
    while (used.has(name)) { name = `${base} ${n}.${ext}`; n++; }
    return name;
  }

  // Border-seeded Background Remover (100% client-side offline)
  function removeBackgroundCanvas(srcCanvas) {
    const w = srcCanvas.width, h = srcCanvas.height;
    const out = document.createElement('canvas'); out.width = w; out.height = h;
    const ctx = out.getContext('2d'); ctx.drawImage(srcCanvas, 0, 0);
    const img = ctx.getImageData(0, 0, w, h), d = img.data;
    const corners = [0, (w - 1) * 4, ((h - 1) * w) * 4, ((h - 1) * w + (w - 1)) * 4];
    let br = 0, bg = 0, bb = 0;
    for (const idx of corners) { br += d[idx]; bg += d[idx + 1]; bb += d[idx + 2]; }
    br /= 4; bg /= 4; bb /= 4;
    const tol = 58, visited = new Uint8Array(w * h), queue = [];
    const push = (x, y) => {
      if (x < 0 || y < 0 || x >= w || y >= h) return;
      const p = y * w + x; if (visited[p]) return; visited[p] = 1;
      const i = p * 4, dist = Math.hypot(d[i] - br, d[i + 1] - bg, d[i + 2] - bb);
      if (dist < tol) queue.push(p);
      else if (dist < tol + 24) d[i + 3] = Math.round(d[i + 3] * ((dist - tol) / 24));
    };
    for (let x = 0; x < w; x++) { push(x, 0); push(x, h - 1); }
    for (let y = 0; y < h; y++) { push(0, y); push(w - 1, y); }
    let head = 0;
    while (head < queue.length) {
      const p = queue[head++]; d[p * 4 + 3] = 0;
      const x = p % w, y = (p - x) / w;
      push(x + 1, y); push(x - 1, y); push(x, y + 1); push(x, y - 1);
    }
    ctx.putImageData(img, 0, 0);
    return out;
  }

  function refreshPreviewThumb() {
    if (!state.files.length) return;
    const f = state.files[0];
    if (state.removeBG) {
      const src = f.canvasSource || (() => {
        const c = document.createElement('canvas'); c.width = f.width; c.height = f.height;
        c.getContext('2d').drawImage(f.imageSource, 0, 0); return c;
      })();
      f.bgPreviewURL = removeBackgroundCanvas(src).toDataURL('image/png');
    } else f.bgPreviewURL = null;
    renderOrbBody();
  }

  // Polar Wheel Geometry
  function activeTargets() {
    if (!state.files.length) return WHEEL_FORMATS;
    const set = new Set(state.files.map(f => f.formatId));
    return set.size === 1 ? WHEEL_FORMATS.filter(f => f.id !== [...set][0]) : WHEEL_FORMATS;
  }
  function polar(r, deg) { const rad = (deg * Math.PI) / 180; return { x: CX + r * Math.cos(rad), y: CY + r * Math.sin(rad) }; }
  function wedgeD(a0, a1) {
    const p1 = polar(OUTER_R, a0), p2 = polar(OUTER_R, a1), p3 = polar(INNER_R, a1), p4 = polar(INNER_R, a0);
    const big = a1 - a0 > 180 ? 1 : 0;
    return `M ${p1.x.toFixed(2)} ${p1.y.toFixed(2)} A ${OUTER_R} ${OUTER_R} 0 ${big} 1 ${p2.x.toFixed(2)} ${p2.y.toFixed(2)} L ${p3.x.toFixed(2)} ${p3.y.toFixed(2)} A ${INNER_R} ${INNER_R} 0 ${big} 0 ${p4.x.toFixed(2)} ${p4.y.toFixed(2)} Z`;
  }
  function hitTest(clientX, clientY) {
    const r = wheelSvg.getBoundingClientRect();
    const x = (clientX - r.left) * (388 / r.width) - CX, y = (clientY - r.top) * (388 / r.height) - CY;
    const dist = Math.hypot(x, y); if (dist < INNER_R - 2 || dist > OUTER_R + 10) return null;
    let deg = (Math.atan2(y, x) * 180) / Math.PI + 90;
    while (deg < 0) deg += 360; while (deg >= 360) deg -= 360;
    const list = activeTargets(), span = 360 / list.length, idx = Math.floor(deg / span);
    const local = deg - idx * span;
    if (local < GAP_DEG * 0.25 || local > span - GAP_DEG * 0.25) return null;
    return list[idx] || null;
  }

  function renderWheel() {
    const list = activeTargets(), span = 360 / list.length;
    wheelSvg.innerHTML = '';
    if (wheelGlassLayer) wheelGlassLayer.innerHTML = '';
    list.forEach((fmt, i) => {
      const a0 = -90 + i * span + GAP_DEG / 2, a1 = -90 + (i + 1) * span - GAP_DEG / 2;
      const mid = (a0 + a1) / 2, rad = (mid * Math.PI) / 180;
      const hov = state.hoveredId === fmt.id && fmt.available, lift = hov ? 7 : 0;
      const d = wedgeD(a0, a1);
      const tx = (Math.cos(rad) * lift).toFixed(1), ty = (Math.sin(rad) * lift).toFixed(1);

      // Real optical HTML glass slice with SVG feDisplacementMap refraction + backdrop blur!
      if (wheelGlassLayer) {
        const glassDiv = document.createElement('div');
        glassDiv.className = `wheel-slice-glass${hov ? ' is-hovered' : ''}${!fmt.available ? ' is-disabled' : ''}`;
        glassDiv.style.clipPath = `path("${d}")`;
        glassDiv.style.transform = `translate(${tx}px, ${ty}px)`;
        wheelGlassLayer.appendChild(glassDiv);
      }

      const g = document.createElementNS('http://www.w3.org/2000/svg', 'g');
      g.classList.add('wheel-slice'); if (hov) g.classList.add('is-hovered'); if (!fmt.available) g.classList.add('is-disabled');
      g.style.transform = `translate(${tx}px, ${ty}px)`;
      const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
      path.setAttribute('d', d); path.classList.add('wheel-slice-path'); g.appendChild(path);
      const lp = polar((INNER_R + OUTER_R) / 2, mid);
      const t = document.createElementNS('http://www.w3.org/2000/svg', 'text');
      t.setAttribute('x', lp.x.toFixed(1)); t.setAttribute('y', (lp.y - (hov || !fmt.available ? 5 : 0)).toFixed(1));
      t.classList.add('wheel-label'); t.textContent = fmt.label; g.appendChild(t);
      if (hov || !fmt.available) {
        const s = document.createElementNS('http://www.w3.org/2000/svg', 'text');
        s.setAttribute('x', lp.x.toFixed(1)); s.setAttribute('y', (lp.y + 9).toFixed(1));
        s.classList.add('wheel-sub'); s.textContent = fmt.available ? fmt.sub : 'Unavailable'; g.appendChild(s);
      }
      wheelSvg.appendChild(g);
    });
  }

  function renderOrbBody() {
    switch (state.mode) {
      case 'idle':
        orbBody.innerHTML = `<div class="aperture"><svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.6"><circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="3.6"/></svg></div><span class="orb-lbl">Orbs</span>`;
        break;
      case 'hovering':
        orbBody.innerHTML = `<svg viewBox="0 0 24 24" width="28" height="28" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><circle cx="12" cy="12" r="9.5"/><path d="M12 8v8M8.5 12.5 12 16l3.5-3.5"/></svg><span class="orb-lbl">Drop Files</span>`;
        break;
      case 'ready': {
        const first = state.files[0], hov = WHEEL_FORMATS.find(f => f.id === state.hoveredId);
        const preview = state.removeBG && first.bgPreviewURL ? first.bgPreviewURL : first.thumbURL;
        const caption = hov
          ? (hov.available ? (state.removeBG ? `→ ${hov.label} · Cutout` : `→ ${hov.label}`) : 'Unavailable')
          : (state.removeBG ? 'No Background' : (state.files.length > 1 ? `Mixed · ${state.files.length} files` : first.ext.toUpperCase()));
        orbBody.innerHTML = `<div class="orb-thumb-box"><img class="orb-thumb" src="${preview}" alt="" />${state.files.length > 1 ? `<span class="orb-badge">${state.files.length}</span>` : ''}</div><span class="orb-lbl">${caption}</span>`;
        break;
      }
      case 'converting':
        orbBody.innerHTML = `<span class="orb-pct">${state.progressLabel}</span><span class="orb-lbl">${state.activeFmt ? state.activeFmt.label : ''}</span>`;
        break;
      case 'completed':
        orbBody.innerHTML = `<svg viewBox="0 0 32 24" width="28" height="22" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M3 13l8 8L29 3"/></svg><span class="orb-lbl">${state.savedItems.length > 1 ? `${state.savedItems.length} Ready` : 'Ready'}</span>`;
        break;
      case 'error':
        orbBody.innerHTML = `<span class="orb-lbl">${state.errorMsg || 'Try Again'}</span>`;
        break;
    }
  }

  function renderBar() {
    orbBar.innerHTML = '';
    if (state.mode === 'ready') {
      const bgBtn = document.createElement('button');
      bgBtn.type = 'button'; bgBtn.className = `orb-pill${state.removeBG ? ' active' : ''}`;
      bgBtn.textContent = state.removeBG ? 'Background Removed' : 'Remove Background';
      bgBtn.addEventListener('click', e => {
        e.stopPropagation(); state.removeBG = !state.removeBG; bgPopToggle.checked = state.removeBG;
        refreshPreviewThumb(); renderBar();
      });
      const moreBtn = document.createElement('button');
      moreBtn.type = 'button'; moreBtn.className = `orb-pill${state.moreOpen ? ' active' : ''}`; moreBtn.textContent = 'More…';
      moreBtn.addEventListener('click', e => {
        e.stopPropagation(); state.optionsOpen = false; optionsPop.hidden = true;
        state.moreOpen = !state.moreOpen; morePop.hidden = !state.moreOpen; renderBar();
      });
      const optBtn = document.createElement('button');
      optBtn.type = 'button'; optBtn.className = `orb-pill${state.optionsOpen ? ' active' : ''}`; optBtn.textContent = 'Options…';
      optBtn.addEventListener('click', e => {
        e.stopPropagation(); state.moreOpen = false; morePop.hidden = true;
        state.optionsOpen = !state.optionsOpen; optionsPop.hidden = !state.optionsOpen; renderBar();
      });
      orbBar.append(bgBtn, moreBtn, optBtn);
    } else if (state.mode === 'completed') {
      const latest = state.savedItems[0];
      const dlBtn = document.createElement('button');
      dlBtn.type = 'button'; dlBtn.className = 'orb-pill active';
      dlBtn.textContent = latest ? (latest.downloaded ? 'Downloaded ✓' : 'Download File') : 'Done';
      dlBtn.addEventListener('click', () => latest && triggerDownload(latest));
      const prevBtn = document.createElement('button');
      prevBtn.type = 'button'; prevBtn.className = 'orb-pill';
      prevBtn.textContent = 'Preview';
      prevBtn.addEventListener('click', () => latest && openPreview(latest));
      const doneBtn = document.createElement('button');
      doneBtn.type = 'button'; doneBtn.className = 'orb-pill'; doneBtn.textContent = 'Done';
      doneBtn.addEventListener('click', resetOrb);
      orbBar.append(dlBtn, prevBtn, doneBtn);
    }
  }

  function openPreview(item) {
    state.previewItem = item;
    prevTitle.textContent = item.name;
    prevImg.src = item.preview;
    const deltaText = item.deltaLabel ? ` · ${item.deltaLabel}` : '';
    prevMeta.textContent = `${fmtBytes(item.blob.size)}${deltaText}`;
    previewModal.hidden = false;
  }

  function renderShelf() {
    shelfFolderName.textContent = state.saveFolder;
    shelfCount.textContent = state.savedItems.length;
    shelfFoot.hidden = state.savedItems.length === 0;
    if (!state.savedItems.length) {
      shelfList.innerHTML = '<div class="shelf-empty">Drop any file onto the orb to see converted outputs with size savings appear here.</div>';
      return;
    }
    shelfList.innerHTML = '';
    state.savedItems.slice(0, 8).forEach(item => {
      const row = document.createElement('div'); row.className = 'shelf-item';
      const deltaCls = item.deltaPct < 0 ? 'delta-neg' : '';
      const deltaHtml = item.deltaLabel ? ` · <span class="${deltaCls}">${item.deltaLabel}</span>` : '';
      row.innerHTML = `<button type="button" class="shelf-thumb-btn" title="Inspect preview"><img class="shelf-mini-thumb" src="${item.preview}" alt="" /></button><div class="shelf-info"><strong>${item.name}</strong><small>${fmtBytes(item.blob.size)}${deltaHtml}</small></div>`;
      row.querySelector('.shelf-thumb-btn').addEventListener('click', () => openPreview(item));
      const btn = document.createElement('button'); btn.type = 'button'; btn.className = 'shelf-dl';
      btn.textContent = item.downloaded ? 'Saved ✓' : 'Download';
      btn.addEventListener('click', () => triggerDownload(item));
      row.appendChild(btn); shelfList.appendChild(row);
    });
  }

  function render() {
    orbWindow.classList.toggle('is-hidden', state.hidden);
    orbWindow.classList.toggle('is-idle', state.mode === 'idle');
    orbWindow.classList.toggle('is-hovering', state.mode === 'hovering');
    orbWindow.classList.toggle('is-ready', state.mode === 'ready');
    orbWindow.classList.toggle('is-converting', state.mode === 'converting');
    optionsPop.hidden = !state.optionsOpen || state.mode !== 'ready';
    morePop.hidden = !state.moreOpen || state.mode !== 'ready';
    mbDropdown.hidden = !state.menuOpen;
    mbOrbsBtn.setAttribute('aria-expanded', String(state.menuOpen));
    progBar.style.strokeDashoffset = (RING_C * (1 - Math.max(0.04, state.progress))).toFixed(1);
    if (state.mode === 'ready') renderWheel();
    renderOrbBody(); renderBar(); renderShelf();
  }

  function resetOrb() {
    state.cancel = true; state.optionsOpen = false; state.moreOpen = false;
    state.hoveredId = null; state.progress = 0; state.files = []; state.mode = 'idle';
    render();
  }

  function stageFiles(list, immediateFmt = null, autoBG = false) {
    welcomeWin.hidden = true; previewModal.hidden = true;
    state.hidden = false; state.menuOpen = false;
    state.files = list; state.hoveredId = null; state.optionsOpen = false; state.moreOpen = false; state.mode = 'ready';
    if (autoBG) { state.removeBG = true; bgPopToggle.checked = true; }
    render();
    if (state.removeBG) refreshPreviewThumb();
    if (immediateFmt && immediateFmt.available) startConvert(immediateFmt);
  }

  // Real client-side offline encoders
  function targetSize(w, h) {
    if (state.resize === '75') return { w: Math.max(1, Math.round(w * 0.75)), h: Math.max(1, Math.round(h * 0.75)) };
    if (state.resize === '50') return { w: Math.max(1, Math.round(w * 0.50)), h: Math.max(1, Math.round(h * 0.50)) };
    if (state.resize === '1080p') { const s = Math.min(1, 1920 / Math.max(w, h), 1080 / Math.min(w, h)); return { w: Math.max(1, Math.round(w * s)), h: Math.max(1, Math.round(h * s)) }; }
    return { w, h };
  }
  function toBMP(canvas) {
    const { width: w, height: h } = canvas, d = canvas.getContext('2d').getImageData(0, 0, w, h).data;
    const stride = Math.floor((24 * w + 31) / 32) * 4, buf = new ArrayBuffer(54 + stride * h), dv = new DataView(buf);
    dv.setUint8(0, 0x42); dv.setUint8(1, 0x4d); dv.setUint32(2, 54 + stride * h, true);
    dv.setUint32(10, 54, true); dv.setUint32(14, 40, true); dv.setInt32(18, w, true); dv.setInt32(22, h, true);
    dv.setUint16(26, 1, true); dv.setUint16(28, 24, true); dv.setUint32(34, stride * h, true);
    const out = new Uint8Array(buf);
    for (let y = 0; y < h; y++) { const sy = h - 1 - y; for (let x = 0; x < w; x++) { const si = (sy * w + x) * 4, di = 54 + y * stride + x * 3; out[di] = d[si + 2]; out[di + 1] = d[si + 1]; out[di + 2] = d[si]; } }
    return new Blob([buf], { type: 'image/bmp' });
  }
  async function toICO(canvas) {
    const ic = document.createElement('canvas'); ic.width = 256; ic.height = 256;
    const sc = Math.min(256 / canvas.width, 256 / canvas.height), dw = canvas.width * sc, dh = canvas.height * sc;
    ic.getContext('2d').drawImage(canvas, (256 - dw) / 2, (256 - dh) / 2, dw, dh);
    const pb = new Uint8Array(await (await new Promise(r => ic.toBlob(r, 'image/png'))).arrayBuffer());
    const header = new ArrayBuffer(22), dv = new DataView(header);
    dv.setUint16(0, 0, true); dv.setUint16(2, 1, true); dv.setUint16(4, 1, true);
    dv.setUint16(10, 1, true); dv.setUint16(12, 32, true); dv.setUint32(14, pb.length, true); dv.setUint32(18, 22, true);
    return new Blob([header, pb], { type: 'image/x-icon' });
  }
  function toSVG(canvas) {
    const svg = `<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${canvas.width} ${canvas.height}" width="${canvas.width}" height="${canvas.height}">\n  <image width="${canvas.width}" height="${canvas.height}" href="${canvas.toDataURL('image/png')}" />\n</svg>`;
    return new Blob([svg], { type: 'image/svg+xml' });
  }
  async function toPDF(canvas, q) {
    const jb = new Uint8Array(await (await new Promise(r => canvas.toBlob(r, 'image/jpeg', q))).arrayBuffer());
    const iw = canvas.width, ih = canvas.height, pw = iw > ih ? 792 : 612, ph = iw > ih ? 612 : 792;
    const sc = Math.min((pw - 48) / iw, (ph - 48) / ih);
    const dw = (iw * sc).toFixed(2), dh = (ih * sc).toFixed(2), dx = ((pw - iw * sc) / 2).toFixed(2), dy = ((ph - ih * sc) / 2).toFixed(2);
    const enc = new TextEncoder(), parts = [], offs = [0]; let pos = 0;
    const ps = s => { const b = enc.encode(s); parts.push(b); pos += b.length; };
    ps('%PDF-1.4\n');
    offs.push(pos); ps('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    offs.push(pos); ps('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');
    offs.push(pos); ps(`3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pw} ${ph}] /Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>\nendobj\n`);
    offs.push(pos); ps(`4 0 obj\n<< /Type /XObject /Subtype /Image /Width ${iw} /Height ${ih} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${jb.length} >>\nstream\n`);
    parts.push(jb); pos += jb.length; ps('\nendstream\nendobj\n');
    const cs = `q\n${dw} 0 0 ${dh} ${dx} ${dy} cm\n/Im0 Do\nQ\n`;
    offs.push(pos); ps(`5 0 obj\n<< /Length ${cs.length} >>\nstream\n${cs}endstream\nendobj\n`);
    const xp = pos; ps(`xref\n0 ${offs.length}\n0000000000 65535 f \n`);
    for (let i = 1; i < offs.length; i++) ps(String(offs[i]).padStart(10, '0') + ' 00000 n \n');
    ps(`trailer\n<< /Size ${offs.length} /Root 1 0 R >>\nstartxref\n${xp}\n%%EOF\n`);
    return new Blob(parts, { type: 'application/pdf' });
  }
  let toastTimer = null;
  function showToast(msg) {
    let el = document.getElementById('wsToast');
    if (!el) {
      el = document.createElement('div');
      el.id = 'wsToast';
      el.className = 'tour-status lg-popover ws-toast';
      macFrame.appendChild(el);
    }
    el.textContent = msg;
    el.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => { el.hidden = true; }, 3200);
  }

  function triggerDownload(item) {
    if (!item || !item.url) return;
    const a = document.createElement('a'); a.href = item.url; a.download = item.name; a.rel = 'noopener';
    document.body.appendChild(a); a.click(); a.remove();
    item.downloaded = true;
    renderBar(); renderShelf();
    showToast(`Downloaded ${item.name} → browser Downloads folder`);
  }

  async function startConvert(fmt) {
    if (!fmt || !fmt.available || !state.files.length) return;
    state.optionsOpen = false; state.moreOpen = false; state.hoveredId = null;
    state.activeFmt = fmt; state.cancel = false; state.mode = 'converting';
    state.progress = 0.1; state.progressLabel = state.files.length > 1 ? `0 / ${state.files.length}` : '10%'; render();
    for (let i = 0; i < state.files.length; i++) {
      if (state.cancel) { state.mode = 'ready'; render(); return; }
      const item = state.files[i]; await new Promise(r => setTimeout(r, 240));
      const { w, h } = targetSize(item.width, item.height);
      const bc = document.createElement('canvas'); bc.width = w; bc.height = h;
      bc.getContext('2d').drawImage(item.canvasSource || item.imageSource, 0, 0, w, h);
      const working = state.removeBG ? removeBackgroundCanvas(bc) : bc;
      const oc = document.createElement('canvas'); oc.width = w; oc.height = h;
      const octx = oc.getContext('2d');
      if (fmt.opaque) { octx.fillStyle = '#ffffff'; octx.fillRect(0, 0, w, h); }
      octx.drawImage(working, 0, 0);
      const q = state.quality / 100;
      const blob = fmt.id === 'bmp' ? toBMP(oc) : fmt.id === 'ico' ? await toICO(oc) : fmt.id === 'svg' ? toSVG(oc) : fmt.id === 'pdf' ? await toPDF(oc, q) : await new Promise(r => oc.toBlob(r, fmt.mime, fmt.lossy ? q : undefined));
      if (!blob) { state.mode = 'error'; state.errorMsg = `${fmt.label} unavailable`; render(); return; }
      const outName = uniqueName(sanitizeName(item.name.replace(/\.[^.]+$/, '')) + (state.removeBG ? '-nobg' : ''), fmt.ext);
      const pct = item.sizeBytes > 0 ? Math.round(((blob.size - item.sizeBytes) / item.sizeBytes) * 100) : 0;
      const deltaLabel = pct === 0 ? '' : (pct > 0 ? `+${pct}%` : `${pct}%`);
      state.savedItems.unshift({ name: outName, blob, url: URL.createObjectURL(blob), preview: working.toDataURL('image/png'), deltaPct: pct, deltaLabel, downloaded: false });
      state.progress = (i + 1) / state.files.length;
      state.progressLabel = state.files.length > 1 ? `${i + 1} / ${state.files.length}` : `${Math.round(state.progress * 100)}%`;
      render();
    }
    await new Promise(r => setTimeout(r, 150));
    state.mode = 'completed'; render();
    if (!tourActive && state.savedItems.length) {
      showToast(`Converted ${state.savedItems[0].name} — click Download File to save to Downloads`);
    }
  }

  function loadRealFile(file) {
    return new Promise((resolve, reject) => {
      if (file.size <= 0) return reject(new Error('Empty'));
      if (file.size > MAX_WEB_BYTES) return reject(new Error('Too large'));
      const url = URL.createObjectURL(file), img = new Image();
      img.onload = () => {
        if (img.naturalWidth > MAX_DIM || img.naturalHeight > MAX_DIM) { URL.revokeObjectURL(url); return reject(new Error('Too large')); }
        const ext = (file.name.split('.').pop() || 'png').toLowerCase();
        resolve({ name: file.name, ext, formatId: ext === 'jpeg' ? 'jpg' : ext, sizeBytes: file.size, thumbURL: url, imageSource: img, width: img.naturalWidth, height: img.naturalHeight });
      };
      img.onerror = () => { URL.revokeObjectURL(url); reject(new Error('Unreadable')); };
      img.src = url;
    });
  }
  async function handleRealFiles(list, immediateFmt = null) {
    const out = []; for (const f of [...list]) { try { out.push(await loadRealFile(f)); } catch {} }
    if (!out.length) { state.mode = 'error'; state.errorMsg = 'Unsupported'; render(); return; }
    stageFiles(out, immediateFmt);
  }

  // Menu Bar Dropdown Interactions
  mbOrbsBtn.addEventListener('click', e => { e.stopPropagation(); stopTour(); state.menuOpen = !state.menuOpen; render(); });
  mbDropdown.addEventListener('click', e => {
    const btn = e.target.closest('button'); if (!btn) return;
    state.menuOpen = false;
    switch (btn.dataset.action) {
      case 'toggle': state.hidden = !state.hidden; break;
      case 'open': realFileInput.click(); break;
      case 'batch': stageFiles([SAMPLES[0], SAMPLES[1], SAMPLES[2]]); return;
      case 'dest-default': state.saveFolder = 'Downloads/Orbs'; saveModeSelect.value = state.saveFolder; break;
      case 'dest-same': state.saveFolder = 'Same as Original'; saveModeSelect.value = state.saveFolder; break;
      case 'finder':
        outputShelf.style.left = '22px'; outputShelf.style.top = '48px';
        showToast('Browsers cannot open Finder directly — install Orbs.app for Show in Finder');
        break;
      case 'welcome': welcomeWin.hidden = false; break;
      case 'reset': fullReset(); return;
    }
    render();
  });

  // Preview Lightbox + Save All
  prevCloseBtn.addEventListener('click', () => { previewModal.hidden = true; });
  prevDlBtn.addEventListener('click', () => state.previewItem && triggerDownload(state.previewItem));
  saveAllBtn.addEventListener('click', async () => {
    for (const item of state.savedItems) { triggerDownload(item); await sleep(140); }
  });
  clearShelfBtn.addEventListener('click', () => { state.savedItems = []; renderShelf(); });

  // Welcome Window Setup
  document.querySelectorAll('.wel-opt').forEach(opt => {
    opt.addEventListener('click', () => {
      document.querySelectorAll('.wel-opt').forEach(o => { o.classList.remove('selected'); o.querySelector('.wel-chk').textContent = ''; });
      opt.classList.add('selected'); opt.querySelector('.wel-chk').textContent = '✓';
      state.saveFolder = opt.dataset.welDest; saveModeSelect.value = state.saveFolder; renderShelf();
    });
  });
  welContinueBtn.addEventListener('click', () => { welcomeWin.hidden = true; state.hidden = false; render(); });
  openWelcomeBtn.addEventListener('click', () => { stopTour(); welcomeWin.hidden = false; });

  // Draggable Finder Window
  let dragWin = null;
  finderBar.addEventListener('pointerdown', e => {
    const f = macFrame.getBoundingClientRect(), w = outputShelf.getBoundingClientRect();
    dragWin = { sx: e.clientX, sy: e.clientY, ox: w.left - f.left, oy: w.top - f.top };
    finderBar.setPointerCapture(e.pointerId);
  });
  finderBar.addEventListener('pointermove', e => {
    if (!dragWin) return;
    outputShelf.style.left = `${Math.min(Math.max(dragWin.ox + e.clientX - dragWin.sx, 8), macFrame.clientWidth - 264)}px`;
    outputShelf.style.top = `${Math.min(Math.max(dragWin.oy + e.clientY - dragWin.sy, 34), macFrame.clientHeight - 120)}px`;
  });
  finderBar.addEventListener('pointerup', () => { dragWin = null; });

  // Wheel & Drag-and-Drop Events
  wheelSvg.addEventListener('mousemove', e => {
    if (state.mode !== 'ready') return;
    const hit = hitTest(e.clientX, e.clientY), id = hit ? hit.id : null;
    if (id !== state.hoveredId) { state.hoveredId = id; renderWheel(); renderOrbBody(); }
  });
  wheelSvg.addEventListener('mouseleave', () => { if (state.mode === 'ready' && state.hoveredId) { state.hoveredId = null; renderWheel(); renderOrbBody(); } });
  wheelSvg.addEventListener('click', e => { if (state.mode !== 'ready') return; stopTour(); const hit = hitTest(e.clientX, e.clientY); if (hit && hit.available) startConvert(hit); });

  ['dragenter', 'dragover'].forEach(ev => {
    orbArena.addEventListener(ev, e => {
      e.preventDefault(); e.stopPropagation();
      if (state.mode === 'ready') {
        const hit = hitTest(e.clientX, e.clientY), id = hit ? hit.id : null;
        if (id !== state.hoveredId) { state.hoveredId = id; renderWheel(); renderOrbBody(); }
      } else if (state.mode === 'idle' || state.mode === 'completed' || state.mode === 'error') { state.mode = 'hovering'; render(); }
    });
  });
  orbArena.addEventListener('dragleave', e => { if (!e.relatedTarget || !orbArena.contains(e.relatedTarget)) if (state.mode === 'hovering') { state.mode = 'idle'; render(); } });
  orbArena.addEventListener('drop', e => {
    e.preventDefault(); e.stopPropagation(); stopTour();
    const target = state.mode === 'ready' ? hitTest(e.clientX, e.clientY) : null;
    const sIdx = e.dataTransfer.getData('text/orbs-sample');
    if (sIdx !== '') stageFiles([SAMPLES[Number(sIdx)]], target);
    else if (e.dataTransfer.files && e.dataTransfer.files.length) handleRealFiles(e.dataTransfer.files, target);
    else if (state.mode === 'hovering') { state.mode = 'idle'; render(); }
  });

  // Draggable Center Orb
  let dragOrb = null;
  centerOrb.addEventListener('pointerdown', e => {
    if (e.button !== 0) return; stopTour();
    const f = macFrame.getBoundingClientRect(), o = orbWindow.getBoundingClientRect();
    dragOrb = { sx: e.clientX, sy: e.clientY, ox: o.left - f.left + o.width / 2, oy: o.top - f.top + o.height / 2, moved: false };
    centerOrb.setPointerCapture(e.pointerId);
  });
  centerOrb.addEventListener('pointermove', e => {
    if (!dragOrb) return;
    const dx = e.clientX - dragOrb.sx, dy = e.clientY - dragOrb.sy;
    if (Math.hypot(dx, dy) > 4) dragOrb.moved = true;
    orbWindow.style.left = `${Math.min(Math.max(dragOrb.ox + dx, 110), macFrame.clientWidth - 110)}px`;
    orbWindow.style.top = `${Math.min(Math.max(dragOrb.oy + dy, 130), macFrame.clientHeight - 100)}px`;
  });
  centerOrb.addEventListener('pointerup', () => {
    if (!dragOrb) return; const moved = dragOrb.moved; dragOrb = null;
    if (!moved) { if (state.mode === 'idle' || state.mode === 'error') realFileInput.click(); else if (state.mode === 'converting') state.cancel = true; }
  });

  // ============================================================
  // LIVE GUIDED TOUR — Exact 6-step animated walkthrough
  // ============================================================
  let tourActive = false;
  let tourRunId = 0;

  function sleep(ms) { return new Promise(r => setTimeout(r, ms)); }
  function moveCursorToEl(el) {
    if (!el) return;
    const f = macFrame.getBoundingClientRect(), r = el.getBoundingClientRect();
    tourCursor.style.left = `${(r.left - f.left + r.width / 2).toFixed(1)}px`;
    tourCursor.style.top = `${(r.top - f.top + r.height / 2).toFixed(1)}px`;
  }
  function pulseCursorClick() { tourCursor.classList.remove('is-click'); void tourCursor.offsetWidth; tourCursor.classList.add('is-click'); }
  function stopTour() {
    tourActive = false; tourRunId++;
    tourCursor.hidden = true; tourStatus.hidden = true;
    playTourBtn.textContent = '▶ Watch Live Tour';
  }

  async function runLiveTour() {
    if (tourActive) { stopTour(); return; }
    const myRun = ++tourRunId; tourActive = true;
    playTourBtn.textContent = '■ Stop Tour';
    const alive = () => tourActive && tourRunId === myRun;

    fullReset();
    tourCursor.hidden = false; tourStatus.hidden = false;
    tourStatus.textContent = '1 / 6 · Press ⌃⌘O anywhere to summon Orbs';
    moveCursorToEl(centerOrb);
    await sleep(1050); if (!alive()) return;

    const firstFile = desktopFilesEl.querySelector('.desk-file');
    tourStatus.textContent = '2 / 6 · Drag any file onto the orb';
    moveCursorToEl(firstFile);
    await sleep(950); if (!alive()) return;
    pulseCursorClick();
    await sleep(280); if (!alive()) return;
    state.mode = 'hovering'; render();
    moveCursorToEl(centerOrb);
    await sleep(950); if (!alive()) return;

    tourStatus.textContent = '3 / 6 · Radial Liquid Glass wheel fans out';
    stageFiles([SAMPLES[0]], null, false);
    await sleep(1050); if (!alive()) return;

    tourStatus.textContent = '4 / 6 · Toggle Remove Background (Vision on-device)';
    moveCursorToEl(orbBar.querySelector('.orb-pill'));
    await sleep(900); if (!alive()) return;
    pulseCursorClick();
    state.removeBG = true; bgPopToggle.checked = true;
    refreshPreviewThumb(); renderBar();
    await sleep(1150); if (!alive()) return;

    tourStatus.textContent = '5 / 6 · Aim at WEBP slice and click (or release drag)';
    const webpFmt = WHEEL_FORMATS.find(f => f.id === 'webp');
    const targets = activeTargets();
    const tIdx = Math.max(0, targets.findIndex(f => f.id === 'webp'));
    const midDeg = -90 + (tIdx + 0.5) * (360 / targets.length);
    const midPt = polar((INNER_R + OUTER_R) / 2, midDeg);
    state.hoveredId = 'webp'; renderWheel(); renderOrbBody();
    const wRect = wheelSvg.getBoundingClientRect(), fRect = macFrame.getBoundingClientRect();
    tourCursor.style.left = `${(wRect.left - fRect.left + (midPt.x / 388) * wRect.width).toFixed(1)}px`;
    tourCursor.style.top = `${(wRect.top - fRect.top + (midPt.y / 388) * wRect.height).toFixed(1)}px`;
    await sleep(1150); if (!alive()) return;
    pulseCursorClick();
    await startConvert(webpFmt); if (!alive()) return;

    tourStatus.textContent = '6 / 6 · Saved cleanly into Downloads/Orbs — click thumbnail to preview';
    moveCursorToEl(outputShelf);
    await sleep(2000); if (!alive()) return;
    stopTour();
  }

  playTourBtn.addEventListener('click', runLiveTour);

  function fullReset() {
    state.hidden = false; state.savedItems = []; state.removeBG = false; bgPopToggle.checked = false;
    welcomeWin.hidden = true; previewModal.hidden = true; state.menuOpen = false;
    orbWindow.style.left = '50%'; orbWindow.style.top = '47%';
    outputShelf.style.left = '22px'; outputShelf.style.top = '48px';
    resetOrb();
  }

  dismissBtn.addEventListener('click', () => { stopTour(); resetOrb(); });
  browseRealBtn.addEventListener('click', () => { stopTour(); realFileInput.click(); });
  batchDemoBtn.addEventListener('click', () => { stopTour(); stageFiles([SAMPLES[0], SAMPLES[1], SAMPLES[2]]); });
  realFileInput.addEventListener('change', () => { if (realFileInput.files.length) handleRealFiles(realFileInput.files); realFileInput.value = ''; });
  quickBgDemoBtn.addEventListener('click', () => { stopTour(); stageFiles([SAMPLES[0]], null, true); });
  summonDemoBtn.addEventListener('click', () => { stopTour(); state.hidden = !state.hidden; render(); });
  resetDesktopBtn.addEventListener('click', () => { stopTour(); fullReset(); });
  qualSlider.addEventListener('input', () => { state.quality = Number(qualSlider.value); qualVal.textContent = `${state.quality}%`; });
  document.querySelectorAll('.seg').forEach(seg => seg.addEventListener('click', () => { document.querySelectorAll('.seg').forEach(s => s.classList.remove('active')); seg.classList.add('active'); state.resize = seg.dataset.resize; }));
  bgPopToggle.addEventListener('change', () => { state.removeBG = bgPopToggle.checked; refreshPreviewThumb(); renderBar(); });
  saveModeSelect.addEventListener('change', () => { state.saveFolder = saveModeSelect.value; renderShelf(); });

  document.addEventListener('click', e => {
    if (state.optionsOpen && !optionsPop.contains(e.target) && !orbBar.contains(e.target)) { state.optionsOpen = false; optionsPop.hidden = true; renderBar(); }
    if (state.moreOpen && !morePop.contains(e.target) && !orbBar.contains(e.target)) { state.moreOpen = false; morePop.hidden = true; renderBar(); }
    if (state.menuOpen && !mbDropdown.contains(e.target) && !mbOrbsBtn.contains(e.target)) { state.menuOpen = false; render(); }
  });

  document.addEventListener('keydown', e => {
    if ((e.ctrlKey && e.metaKey && e.key.toLowerCase() === 'o') || (e.ctrlKey && e.altKey && e.key.toLowerCase() === 'o')) { e.preventDefault(); stopTour(); state.hidden = !state.hidden; render(); return; }
    if (e.metaKey && !e.ctrlKey && !e.shiftKey && e.key.toLowerCase() === 'o') { e.preventDefault(); stopTour(); realFileInput.click(); return; }
    if (e.key === 'Escape') {
      if (tourActive) { stopTour(); return; }
      if (!previewModal.hidden) previewModal.hidden = true;
      else if (!welcomeWin.hidden) welcomeWin.hidden = true;
      else if (state.menuOpen) { state.menuOpen = false; render(); }
      else if (state.optionsOpen || state.moreOpen) { state.optionsOpen = false; state.moreOpen = false; optionsPop.hidden = true; morePop.hidden = true; renderBar(); }
      else if (state.mode === 'converting') state.cancel = true;
      else if (state.mode !== 'idle') resetOrb();
    }
  });

  applyCust();
  render();
})();
