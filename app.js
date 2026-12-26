(() => {
  'use strict';

  // Primary 8 radial-wheel formats (all work 100% offline in browser except HEIC/AVIF/ICNS which note macOS native)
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
    removeBG: false,
    quality: 85,
    resize: 'original',
    saveFolder: 'Downloads/Orbs',
    progress: 0,
    progressLabel: '0%',
    activeFmt: null,
    savedItems: [],
    errorMsg: '',
    cancel: false
  };

  // Elements
  const macFrame = document.getElementById('macFrame');
  const desktopFilesEl = document.getElementById('desktopFiles');
  const orbWindow = document.getElementById('orbWindow');
  const orbArena = document.getElementById('orbArena');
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
  const shelfFolderName = document.getElementById('shelfFolderName');
  const shelfCount = document.getElementById('shelfCount');
  const shelfList = document.getElementById('shelfList');
  const realFileInput = document.getElementById('realFileInput');
  const browseRealBtn = document.getElementById('browseRealBtn');
  const quickBgDemoBtn = document.getElementById('quickBgDemoBtn');
  const summonDemoBtn = document.getElementById('summonDemoBtn');
  const resetDesktopBtn = document.getElementById('resetDesktopBtn');
  const mbOrbsBtn = document.getElementById('mbOrbsBtn');
  const mbClock = document.getElementById('mbClock');
  const themeBtn = document.getElementById('themeBtn');
  const copyBtn = document.getElementById('copyBtn');

  // Generate crisp photographic canvas sample files (including a bold object on a solid backdrop for instant BG removal!)
  function createSampleCanvas(kind) {
    const c = document.createElement('canvas');
    c.width = 720; c.height = 540;
    const ctx = c.getContext('2d');

    if (kind === 'object') {
      // Crisp monochrome sculpted sphere/camera subject on clean solid backdrop (ideal for live BG removal!)
      ctx.fillStyle = '#e7edf5';
      ctx.fillRect(0, 0, 720, 540);
      ctx.fillStyle = '#181c26';
      ctx.beginPath(); ctx.arc(360, 270, 148, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#cfd8e8';
      ctx.beginPath(); ctx.arc(360, 270, 96, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#10141c';
      ctx.beginPath(); ctx.arc(360, 270, 52, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#ffffff';
      ctx.beginPath(); ctx.arc(336, 246, 14, 0, Math.PI * 2); ctx.fill();
    } else if (kind === 'alpine') {
      const g = ctx.createLinearGradient(0, 0, 0, 380);
      g.addColorStop(0, '#3a5680'); g.addColorStop(0.55, '#a8bdd8'); g.addColorStop(1, '#f4e8de');
      ctx.fillStyle = g; ctx.fillRect(0, 0, 720, 540);
      ctx.fillStyle = '#fff'; ctx.beginPath(); ctx.arc(520, 150, 52, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#40526c';
      ctx.beginPath(); ctx.moveTo(0, 540); ctx.lineTo(0, 320); ctx.lineTo(220, 200); ctx.lineTo(440, 310); ctx.lineTo(610, 225); ctx.lineTo(720, 290); ctx.lineTo(720, 540); ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#161f2e';
      ctx.beginPath(); ctx.moveTo(0, 540); ctx.lineTo(140, 380); ctx.lineTo(350, 440); ctx.lineTo(540, 325); ctx.lineTo(720, 405); ctx.lineTo(720, 540); ctx.closePath(); ctx.fill();
    } else if (kind === 'logo') {
      ctx.fillStyle = '#f8f9fb';
      ctx.fillRect(0, 0, 720, 540);
      ctx.fillStyle = '#111318';
      ctx.beginPath(); ctx.roundRect(210, 120, 300, 300, 72); ctx.fill();
      ctx.strokeStyle = '#ffffff'; ctx.lineWidth = 20;
      ctx.beginPath(); ctx.arc(360, 270, 88, 0, Math.PI * 2); ctx.stroke();
      ctx.fillStyle = '#ffffff';
      ctx.beginPath(); ctx.arc(360, 270, 30, 0, Math.PI * 2); ctx.fill();
    } else {
      ctx.fillStyle = '#dce3ee';
      ctx.fillRect(0, 0, 720, 540);
      ctx.fillStyle = '#fff';
      ctx.beginPath(); ctx.roundRect(150, 70, 420, 400, 20); ctx.fill();
      ctx.fillStyle = '#111318';
      ctx.font = '700 42px -apple-system, sans-serif';
      ctx.fillText('Orbs Spec', 200, 165);
      ctx.fillStyle = '#9aa4b5';
      for (let i = 0; i < 6; i++) ctx.fillRect(200, 210 + i * 32, i % 2 === 0 ? 310 : 240, 13);
    }
    return c;
  }

  const SAMPLES = [
    { name: 'camera.png',  ext: 'png', formatId: 'png', sizeBytes: 1840200, kind: 'object' },
    { name: 'alpine.jpg',  ext: 'jpg', formatId: 'jpg', sizeBytes: 4210800, kind: 'alpine' },
    { name: 'mark.png',    ext: 'png', formatId: 'png', sizeBytes: 420100,  kind: 'logo' },
    { name: 'spec.pdf',    ext: 'pdf', formatId: 'pdf', sizeBytes: 980400,  kind: 'doc' }
  ].map(s => {
    const canvas = createSampleCanvas(s.kind);
    return { ...s, canvasSource: canvas, thumbURL: canvas.toDataURL('image/png'), width: canvas.width, height: canvas.height };
  });

  // Render desktop sample icons
  SAMPLES.forEach((s, idx) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'desk-file';
    btn.draggable = true;
    btn.innerHTML = `<img src="${s.thumbURL}" alt="${s.name}" /><span class="f-name">${s.name}</span><span class="f-meta">${fmtBytes(s.sizeBytes)}</span>`;
    btn.addEventListener('click', () => stageFiles([s]));
    btn.addEventListener('dragstart', e => {
      e.dataTransfer.setData('text/orbs-sample', String(idx));
      e.dataTransfer.effectAllowed = 'copy';
    });
    desktopFilesEl.appendChild(btn);
  });

  // Populate More formats menu
  EXTRA_FORMATS.forEach(fmt => {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'more-item';
    b.textContent = `${fmt.label} · ${fmt.sub}`;
    b.disabled = !fmt.available;
    morePop.appendChild(b);
  });

  // Clock
  function tickClock() {
    mbClock.textContent = new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
  }
  tickClock(); setInterval(tickClock, 30000);

  // Live cursor specular lighting tracking on the Liquid Glass Orb
  macFrame.addEventListener('pointermove', e => {
    const r = centerOrb.getBoundingClientRect();
    const lx = (((e.clientX - r.left) / Math.max(1, r.width)) * 100).toFixed(1);
    const ly = (((e.clientY - r.top) / Math.max(1, r.height)) * 100).toFixed(1);
    document.documentElement.style.setProperty('--lx', `${Math.min(95, Math.max(5, lx))}%`);
    document.documentElement.style.setProperty('--ly', `${Math.min(95, Math.max(5, ly))}%`);
  });

  // Theme toggle
  function setTheme(theme) {
    document.documentElement.setAttribute('data-theme', theme);
    themeBtn.textContent = theme === 'light' ? 'Dark Wallpaper' : 'Light Wallpaper';
    try { localStorage.setItem('orbs-theme', theme); } catch {}
  }
  setTheme((() => { try { return localStorage.getItem('orbs-theme'); } catch { return null; } })() || 'light');
  themeBtn.addEventListener('click', () => setTheme(document.documentElement.getAttribute('data-theme') === 'light' ? 'dark' : 'light'));

  // Copy
  copyBtn.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(document.getElementById('xattrCmd').textContent.trim());
      copyBtn.textContent = 'Copied'; setTimeout(() => { copyBtn.textContent = 'Copy'; }, 1400);
    } catch {}
  });

  // Helpers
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

  // Real client-side border-seeded background remover (flood fill + smooth feathered alpha!)
  function removeBackgroundCanvas(srcCanvas) {
    const w = srcCanvas.width, h = srcCanvas.height;
    const out = document.createElement('canvas');
    out.width = w; out.height = h;
    const ctx = out.getContext('2d');
    ctx.drawImage(srcCanvas, 0, 0);
    const img = ctx.getImageData(0, 0, w, h);
    const d = img.data;

    // Sample average background color from the 4 corners
    const corners = [0, (w - 1) * 4, ((h - 1) * w) * 4, ((h - 1) * w + (w - 1)) * 4];
    let br = 0, bg = 0, bb = 0;
    for (const idx of corners) { br += d[idx]; bg += d[idx + 1]; bb += d[idx + 2]; }
    br /= 4; bg /= 4; bb /= 4;

    const tol = 58;
    const visited = new Uint8Array(w * h);
    const queue = [];

    function push(x, y) {
      if (x < 0 || y < 0 || x >= w || y >= h) return;
      const p = y * w + x;
      if (visited[p]) return;
      visited[p] = 1;
      const i = p * 4;
      const dist = Math.hypot(d[i] - br, d[i + 1] - bg, d[i + 2] - bb);
      if (dist < tol) {
        queue.push(p);
      } else if (dist < tol + 24) {
        // Soft anti-aliased edge feather
        const alphaScale = (dist - tol) / 24;
        d[i + 3] = Math.round(d[i + 3] * alphaScale);
      }
    }

    for (let x = 0; x < w; x++) { push(x, 0); push(x, h - 1); }
    for (let y = 0; y < h; y++) { push(0, y); push(w - 1, y); }

    let head = 0;
    while (head < queue.length) {
      const p = queue[head++];
      d[p * 4 + 3] = 0;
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
        const c = document.createElement('canvas');
        c.width = f.width; c.height = f.height;
        c.getContext('2d').drawImage(f.imageSource, 0, 0);
        return c;
      })();
      f.bgPreviewURL = removeBackgroundCanvas(src).toDataURL('image/png');
    } else {
      f.bgPreviewURL = null;
    }
    renderOrbBody();
  }

  // Polar Wheel
  function activeTargets() {
    if (!state.files.length) return WHEEL_FORMATS;
    const set = new Set(state.files.map(f => f.formatId));
    return set.size === 1 ? WHEEL_FORMATS.filter(f => f.id !== [...set][0]) : WHEEL_FORMATS;
  }
  function polar(r, deg) {
    const rad = (deg * Math.PI) / 180;
    return { x: CX + r * Math.cos(rad), y: CY + r * Math.sin(rad) };
  }
  function wedgeD(a0, a1) {
    const p1 = polar(OUTER_R, a0), p2 = polar(OUTER_R, a1), p3 = polar(INNER_R, a1), p4 = polar(INNER_R, a0);
    const big = a1 - a0 > 180 ? 1 : 0;
    return `M ${p1.x.toFixed(2)} ${p1.y.toFixed(2)} A ${OUTER_R} ${OUTER_R} 0 ${big} 1 ${p2.x.toFixed(2)} ${p2.y.toFixed(2)} L ${p3.x.toFixed(2)} ${p3.y.toFixed(2)} A ${INNER_R} ${INNER_R} 0 ${big} 0 ${p4.x.toFixed(2)} ${p4.y.toFixed(2)} Z`;
  }
  function hitTest(clientX, clientY) {
    const r = wheelSvg.getBoundingClientRect();
    const x = (clientX - r.left) * (388 / r.width) - CX;
    const y = (clientY - r.top) * (388 / r.height) - CY;
    const dist = Math.hypot(x, y);
    if (dist < INNER_R - 2 || dist > OUTER_R + 10) return null;
    let deg = (Math.atan2(y, x) * 180) / Math.PI + 90;
    while (deg < 0) deg += 360;
    while (deg >= 360) deg -= 360;
    const list = activeTargets(), span = 360 / list.length, idx = Math.floor(deg / span);
    const local = deg - idx * span;
    if (local < GAP_DEG * 0.25 || local > span - GAP_DEG * 0.25) return null;
    return list[idx] || null;
  }

  function renderWheel() {
    const list = activeTargets(), span = 360 / list.length;
    wheelSvg.innerHTML = '';
    list.forEach((fmt, i) => {
      const a0 = -90 + i * span + GAP_DEG / 2, a1 = -90 + (i + 1) * span - GAP_DEG / 2;
      const mid = (a0 + a1) / 2, rad = (mid * Math.PI) / 180;
      const hov = state.hoveredId === fmt.id && fmt.available;
      const lift = hov ? 7 : 0;

      const g = document.createElementNS('http://www.w3.org/2000/svg', 'g');
      g.classList.add('wheel-slice');
      if (hov) g.classList.add('is-hovered');
      if (!fmt.available) g.classList.add('is-disabled');
      g.style.transform = `translate(${(Math.cos(rad) * lift).toFixed(1)}px, ${(Math.sin(rad) * lift).toFixed(1)}px)`;

      const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
      path.setAttribute('d', wedgeD(a0, a1)); path.classList.add('wheel-slice-path');
      g.appendChild(path);

      const lp = polar((INNER_R + OUTER_R) / 2, mid);
      const t = document.createElementNS('http://www.w3.org/2000/svg', 'text');
      t.setAttribute('x', lp.x.toFixed(1));
      t.setAttribute('y', (lp.y - (hov || !fmt.available ? 5 : 0)).toFixed(1));
      t.classList.add('wheel-label'); t.textContent = fmt.label;
      g.appendChild(t);

      if (hov || !fmt.available) {
        const s = document.createElementNS('http://www.w3.org/2000/svg', 'text');
        s.setAttribute('x', lp.x.toFixed(1)); s.setAttribute('y', (lp.y + 9).toFixed(1));
        s.classList.add('wheel-sub'); s.textContent = fmt.available ? fmt.sub : 'macOS';
        g.appendChild(s);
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
        const first = state.files[0];
        const hov = WHEEL_FORMATS.find(f => f.id === state.hoveredId);
        const preview = state.removeBG && first.bgPreviewURL ? first.bgPreviewURL : first.thumbURL;
        const caption = hov ? (hov.available ? `→ ${hov.label}` : 'Unavailable') : (state.removeBG ? 'Background Removed' : first.ext.toUpperCase());
        orbBody.innerHTML = `<div class="orb-thumb-box"><img class="orb-thumb" src="${preview}" alt="" />${state.files.length > 1 ? `<span class="orb-badge">${state.files.length}</span>` : ''}</div><span class="orb-lbl">${caption}</span>`;
        break;
      }
      case 'converting':
        orbBody.innerHTML = `<span class="orb-pct">${state.progressLabel}</span><span class="orb-lbl">${state.activeFmt ? state.activeFmt.label : ''}</span>`;
        break;
      case 'completed':
        orbBody.innerHTML = `<svg viewBox="0 0 32 24" width="28" height="22" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M3 13l8 8L29 3"/></svg><span class="orb-lbl">Saved</span>`;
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
      bgBtn.type = 'button';
      bgBtn.className = `orb-pill${state.removeBG ? ' active' : ''}`;
      bgBtn.textContent = state.removeBG ? 'Background Removed' : 'Remove Background';
      bgBtn.addEventListener('click', e => {
        e.stopPropagation();
        state.removeBG = !state.removeBG;
        bgPopToggle.checked = state.removeBG;
        refreshPreviewThumb();
        renderBar();
      });

      const moreBtn = document.createElement('button');
      moreBtn.type = 'button';
      moreBtn.className = 'orb-pill';
      moreBtn.textContent = 'More…';
      moreBtn.addEventListener('click', e => {
        e.stopPropagation();
        state.optionsOpen = false; optionsPop.hidden = true;
        state.moreOpen = !state.moreOpen; morePop.hidden = !state.moreOpen;
      });

      const optBtn = document.createElement('button');
      optBtn.type = 'button';
      optBtn.className = 'orb-pill';
      optBtn.textContent = 'Options…';
      optBtn.addEventListener('click', e => {
        e.stopPropagation();
        state.moreOpen = false; morePop.hidden = true;
        state.optionsOpen = !state.optionsOpen; optionsPop.hidden = !state.optionsOpen;
      });

      orbBar.append(bgBtn, moreBtn, optBtn);
    } else if (state.mode === 'completed') {
      const latest = state.savedItems[0];
      const saveBtn = document.createElement('button');
      saveBtn.type = 'button'; saveBtn.className = 'orb-pill active';
      saveBtn.textContent = latest ? 'Show in Finder' : 'Done';
      saveBtn.addEventListener('click', () => latest && triggerDownload(latest));
      const doneBtn = document.createElement('button');
      doneBtn.type = 'button'; doneBtn.className = 'orb-pill'; doneBtn.textContent = 'Done';
      doneBtn.addEventListener('click', resetOrb);
      orbBar.append(saveBtn, doneBtn);
    }
  }

  function renderShelf() {
    shelfFolderName.textContent = state.saveFolder;
    shelfCount.textContent = state.savedItems.length;
    if (!state.savedItems.length) {
      shelfList.innerHTML = '<div class="shelf-empty">Drop any file onto the orb</div>';
      return;
    }
    shelfList.innerHTML = '';
    state.savedItems.slice(0, 6).forEach(item => {
      const row = document.createElement('div');
      row.className = 'shelf-item';
      row.innerHTML = `<img class="shelf-mini-thumb" src="${item.preview}" alt="" /><div class="shelf-info"><strong>${item.name}</strong><small>${fmtBytes(item.blob.size)}</small></div>`;
      const btn = document.createElement('button');
      btn.type = 'button'; btn.className = 'shelf-dl'; btn.textContent = 'Save';
      btn.addEventListener('click', () => triggerDownload(item));
      row.appendChild(btn);
      shelfList.appendChild(row);
    });
  }

  function render() {
    orbWindow.classList.toggle('is-hidden', state.hidden);
    orbWindow.classList.toggle('is-hovering', state.mode === 'hovering');
    orbWindow.classList.toggle('is-ready', state.mode === 'ready');
    orbWindow.classList.toggle('is-converting', state.mode === 'converting');
    optionsPop.hidden = !state.optionsOpen || state.mode !== 'ready';
    morePop.hidden = !state.moreOpen || state.mode !== 'ready';
    progBar.style.strokeDashoffset = (RING_C * (1 - Math.max(0.04, state.progress))).toFixed(1);
    if (state.mode === 'ready') renderWheel();
    renderOrbBody();
    renderBar();
    renderShelf();
  }

  function resetOrb() {
    state.cancel = true; state.optionsOpen = false; state.moreOpen = false;
    state.hoveredId = null; state.progress = 0; state.files = []; state.mode = 'idle';
    render();
  }

  function stageFiles(list, immediateFmt = null, autoBG = false) {
    state.hidden = false; state.files = list; state.hoveredId = null;
    state.optionsOpen = false; state.moreOpen = false; state.mode = 'ready';
    if (autoBG) { state.removeBG = true; bgPopToggle.checked = true; }
    render();
    if (state.removeBG) refreshPreviewThumb();
    if (immediateFmt && immediateFmt.available) startConvert(immediateFmt);
  }

  // Real client-side encoders (PNG, JPG, WEBP, SVG, ICO, BMP, PDF — zero uploads!)
  function targetSize(w, h) {
    if (state.resize === '75') return { w: Math.max(1, Math.round(w * 0.75)), h: Math.max(1, Math.round(h * 0.75)) };
    if (state.resize === '50') return { w: Math.max(1, Math.round(w * 0.50)), h: Math.max(1, Math.round(h * 0.50)) };
    if (state.resize === '1080p') {
      const s = Math.min(1, 1920 / Math.max(w, h), 1080 / Math.min(w, h));
      return { w: Math.max(1, Math.round(w * s)), h: Math.max(1, Math.round(h * s)) };
    }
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
    const ictx = ic.getContext('2d');
    const sc = Math.min(256 / canvas.width, 256 / canvas.height);
    const dw = canvas.width * sc, dh = canvas.height * sc;
    ictx.drawImage(canvas, (256 - dw) / 2, (256 - dh) / 2, dw, dh);
    const pngBlob = await new Promise(r => ic.toBlob(r, 'image/png'));
    const pb = new Uint8Array(await pngBlob.arrayBuffer());
    const header = new ArrayBuffer(22), dv = new DataView(header);
    dv.setUint16(0, 0, true); dv.setUint16(2, 1, true); dv.setUint16(4, 1, true);
    dv.setUint8(6, 0); dv.setUint8(7, 0); dv.setUint8(8, 0); dv.setUint8(9, 0);
    dv.setUint16(10, 1, true); dv.setUint16(12, 32, true);
    dv.setUint32(14, pb.length, true); dv.setUint32(18, 22, true);
    return new Blob([header, pb], { type: 'image/x-icon' });
  }

  function toSVG(canvas) {
    const dataURL = canvas.toDataURL('image/png');
    const svg = `<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${canvas.width} ${canvas.height}" width="${canvas.width}" height="${canvas.height}">\n  <image width="${canvas.width}" height="${canvas.height}" href="${dataURL}" />\n</svg>`;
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

  function triggerDownload(item) {
    const a = document.createElement('a'); a.href = item.url; a.download = item.name;
    document.body.appendChild(a); a.click(); a.remove();
  }

  async function startConvert(fmt) {
    if (!fmt || !fmt.available || !state.files.length) return;
    state.optionsOpen = false; state.moreOpen = false; state.hoveredId = null;
    state.activeFmt = fmt; state.cancel = false; state.mode = 'converting';
    state.progress = 0.1; state.progressLabel = '10%'; render();

    for (let i = 0; i < state.files.length; i++) {
      if (state.cancel) { state.mode = 'ready'; render(); return; }
      const item = state.files[i];
      await new Promise(r => setTimeout(r, 220));
      const { w, h } = targetSize(item.width, item.height);
      const baseCanvas = document.createElement('canvas');
      baseCanvas.width = w; baseCanvas.height = h;
      baseCanvas.getContext('2d').drawImage(item.canvasSource || item.imageSource, 0, 0, w, h);

      const working = state.removeBG ? removeBackgroundCanvas(baseCanvas) : baseCanvas;
      const outCanvas = document.createElement('canvas');
      outCanvas.width = w; outCanvas.height = h;
      const octx = outCanvas.getContext('2d');
      if (fmt.opaque) { octx.fillStyle = '#ffffff'; octx.fillRect(0, 0, w, h); }
      octx.drawImage(working, 0, 0);

      const q = state.quality / 100;
      const blob = fmt.id === 'bmp' ? toBMP(outCanvas)
        : fmt.id === 'ico' ? await toICO(outCanvas)
        : fmt.id === 'svg' ? toSVG(outCanvas)
        : fmt.id === 'pdf' ? await toPDF(outCanvas, q)
        : await new Promise(r => outCanvas.toBlob(r, fmt.mime, fmt.lossy ? q : undefined));

      const outName = uniqueName(sanitizeName(item.name.replace(/\.[^.]+$/, '')) + (state.removeBG ? '-nobg' : ''), fmt.ext);
      state.savedItems.unshift({ name: outName, blob, url: URL.createObjectURL(blob), preview: working.toDataURL('image/png') });
      state.progress = (i + 1) / state.files.length;
      state.progressLabel = state.files.length > 1 ? `${i + 1} / ${state.files.length}` : `${Math.round(state.progress * 100)}%`;
      render();
    }
    await new Promise(r => setTimeout(r, 150));
    state.mode = 'completed'; render();
  }

  // Real user file loader
  function loadRealFile(file) {
    return new Promise((resolve, reject) => {
      if (file.size <= 0) return reject(new Error('Empty'));
      if (file.size > MAX_WEB_BYTES) return reject(new Error('Too large'));
      const url = URL.createObjectURL(file);
      const img = new Image();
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
    const out = [];
    for (const f of [...list]) { try { out.push(await loadRealFile(f)); } catch {} }
    if (!out.length) { state.mode = 'error'; state.errorMsg = 'Unsupported'; render(); return; }
    stageFiles(out, immediateFmt);
  }

  // Events
  wheelSvg.addEventListener('mousemove', e => {
    if (state.mode !== 'ready') return;
    const hit = hitTest(e.clientX, e.clientY);
    const id = hit ? hit.id : null;
    if (id !== state.hoveredId) { state.hoveredId = id; renderWheel(); renderOrbBody(); }
  });
  wheelSvg.addEventListener('mouseleave', () => {
    if (state.mode !== 'ready' || !state.hoveredId) return;
    state.hoveredId = null; renderWheel(); renderOrbBody();
  });
  wheelSvg.addEventListener('click', e => {
    if (state.mode !== 'ready') return;
    const hit = hitTest(e.clientX, e.clientY);
    if (hit && hit.available) startConvert(hit);
  });

  ['dragenter', 'dragover'].forEach(ev => {
    orbArena.addEventListener(ev, e => {
      e.preventDefault(); e.stopPropagation();
      if (state.mode === 'ready') {
        const hit = hitTest(e.clientX, e.clientY);
        const id = hit ? hit.id : null;
        if (id !== state.hoveredId) { state.hoveredId = id; renderWheel(); renderOrbBody(); }
      } else if (state.mode === 'idle' || state.mode === 'completed' || state.mode === 'error') {
        state.mode = 'hovering'; render();
      }
    });
  });
  orbArena.addEventListener('dragleave', e => {
    if (e.relatedTarget && orbArena.contains(e.relatedTarget)) return;
    if (state.mode === 'hovering') { state.mode = 'idle'; render(); }
  });
  orbArena.addEventListener('drop', e => {
    e.preventDefault(); e.stopPropagation();
    const target = state.mode === 'ready' ? hitTest(e.clientX, e.clientY) : null;
    const sIdx = e.dataTransfer.getData('text/orbs-sample');
    if (sIdx !== '') stageFiles([SAMPLES[Number(sIdx)]], target);
    else if (e.dataTransfer.files && e.dataTransfer.files.length) handleRealFiles(e.dataTransfer.files, target);
    else if (state.mode === 'hovering') { state.mode = 'idle'; render(); }
  });

  // Drag the orb smoothly around the desktop
  let dragOrb = null;
  centerOrb.addEventListener('pointerdown', e => {
    if (e.button !== 0) return;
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
    if (!dragOrb) return;
    const moved = dragOrb.moved; dragOrb = null;
    if (!moved) {
      if (state.mode === 'idle' || state.mode === 'error') realFileInput.click();
      else if (state.mode === 'converting') state.cancel = true;
    }
  });

  dismissBtn.addEventListener('click', resetOrb);
  browseRealBtn.addEventListener('click', () => realFileInput.click());
  realFileInput.addEventListener('change', () => { if (realFileInput.files.length) handleRealFiles(realFileInput.files); realFileInput.value = ''; });
  quickBgDemoBtn.addEventListener('click', () => stageFiles([SAMPLES[0]], null, true));
  const toggleOrbit = () => { state.hidden = !state.hidden; render(); };
  mbOrbsBtn.addEventListener('click', toggleOrbit);
  summonDemoBtn.addEventListener('click', toggleOrbit);
  resetDesktopBtn.addEventListener('click', () => {
    state.hidden = false; state.savedItems = []; state.removeBG = false; bgPopToggle.checked = false;
    orbWindow.style.left = '50%'; orbWindow.style.top = '50%'; resetOrb();
  });

  qualSlider.addEventListener('input', () => { state.quality = Number(qualSlider.value); qualVal.textContent = `${state.quality}%`; renderBar(); });
  document.querySelectorAll('.seg').forEach(seg => {
    seg.addEventListener('click', () => {
      document.querySelectorAll('.seg').forEach(s => s.classList.remove('active'));
      seg.classList.add('active'); state.resize = seg.dataset.resize;
    });
  });
  bgPopToggle.addEventListener('change', () => { state.removeBG = bgPopToggle.checked; refreshPreviewThumb(); renderBar(); });
  saveModeSelect.addEventListener('change', () => { state.saveFolder = saveModeSelect.value; renderShelf(); });

  document.addEventListener('click', e => {
    if (state.optionsOpen && !optionsPop.contains(e.target) && !orbBar.contains(e.target)) { state.optionsOpen = false; optionsPop.hidden = true; }
    if (state.moreOpen && !morePop.contains(e.target) && !orbBar.contains(e.target)) { state.moreOpen = false; morePop.hidden = true; }
  });
  document.addEventListener('keydown', e => {
    if ((e.ctrlKey && e.metaKey && e.key.toLowerCase() === 'o') || (e.ctrlKey && e.altKey && e.key.toLowerCase() === 'o')) { e.preventDefault(); toggleOrbit(); return; }
    if (e.key === 'Escape') {
      if (state.optionsOpen || state.moreOpen) { state.optionsOpen = false; state.moreOpen = false; optionsPop.hidden = true; morePop.hidden = true; }
      else if (state.mode === 'converting') state.cancel = true;
      else if (state.mode !== 'idle') resetOrb();
    }
  });

  render();
})();
