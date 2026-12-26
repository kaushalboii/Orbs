(() => {
  'use strict';

  const FORMATS = [
    { id: 'png',  label: 'PNG',  sub: 'Lossless', mime: 'image/png',       ext: 'png',  available: true,  lossy: false, opaque: false },
    { id: 'jpg',  label: 'JPG',  sub: 'Compact',  mime: 'image/jpeg',      ext: 'jpg',  available: true,  lossy: true,  opaque: true  },
    { id: 'webp', label: 'WEBP', sub: 'Web',      mime: 'image/webp',      ext: 'webp', available: true,  lossy: true,  opaque: false },
    { id: 'bmp',  label: 'BMP',  sub: 'Bitmap',   mime: 'image/bmp',       ext: 'bmp',  available: true,  lossy: false, opaque: true  },
    { id: 'pdf',  label: 'PDF',  sub: 'Document', mime: 'application/pdf', ext: 'pdf',  available: true,  lossy: false, opaque: true  },
    { id: 'heic', label: 'HEIC', sub: 'macOS',    mime: 'image/heic',      ext: 'heic', available: false, lossy: true,  opaque: false },
    { id: 'tiff', label: 'TIFF', sub: 'macOS',    mime: 'image/tiff',      ext: 'tiff', available: false, lossy: false, opaque: false }
  ];

  const SAMPLES = [
    { name: 'alpine.png',  ext: 'png',  formatId: 'png',  sizeBytes: 4404019,  colors: ['#566a88', '#c8d4e8', '#222936'] },
    { name: 'studio.heic', ext: 'heic', formatId: 'heic', sizeBytes: 2936012,  colors: ['#2d3345', '#7f8ca4', '#e6ddd6'] },
    { name: 'poster.tiff', ext: 'tiff', formatId: 'tiff', sizeBytes: 12163481, colors: ['#dce6f5', '#ffffff', '#a6b7d4'] },
    { name: 'brief.pdf',   ext: 'pdf',  formatId: 'pdf',  sizeBytes: 1153433,  colors: ['#ffffff', '#e6eaf2', '#262b36'] }
  ];

  const MAX_WEB_BYTES = 100 * 1024 * 1024;
  const MAX_DIM = 16000;
  const CX = 190, CY = 190, INNER_R = 82, OUTER_R = 160, GAP_DEG = 3.2;
  const RING_C = 2 * Math.PI * 63;

  const state = {
    mode: 'idle', // idle | hovering | ready | converting | completed | error
    hidden: false,
    files: [],
    hoveredId: null,
    optionsOpen: false,
    quality: 85,
    resize: 'original',
    stripExif: true,
    saveFolder: 'Downloads / Orbs',
    progress: 0,
    progressLabel: '0%',
    activeFmt: null,
    savedItems: [],
    errorMsg: '',
    cancel: false
  };

  // Elements
  const macFrame = document.getElementById('macFrame');
  const orbWindow = document.getElementById('orbWindow');
  const orbArena = document.getElementById('orbArena');
  const wheelSvg = document.getElementById('wheelSvg');
  const centerOrb = document.getElementById('centerOrb');
  const orbBody = document.getElementById('orbBody');
  const progBar = document.getElementById('progBar');
  const dismissBtn = document.getElementById('dismissBtn');
  const orbBar = document.getElementById('orbBar');
  const optionsPop = document.getElementById('optionsPop');
  const qualSlider = document.getElementById('qualSlider');
  const qualVal = document.getElementById('qualVal');
  const stripToggle = document.getElementById('stripToggle');
  const saveModeSelect = document.getElementById('saveModeSelect');
  const shelfFolderName = document.getElementById('shelfFolderName');
  const shelfCount = document.getElementById('shelfCount');
  const shelfList = document.getElementById('shelfList');
  const realFileInput = document.getElementById('realFileInput');
  const browseRealBtn = document.getElementById('browseRealBtn');
  const summonDemoBtn = document.getElementById('summonDemoBtn');
  const resetDesktopBtn = document.getElementById('resetDesktopBtn');
  const mbOrbsBtn = document.getElementById('mbOrbsBtn');
  const mbClock = document.getElementById('mbClock');
  const deskHint = document.getElementById('deskHint');
  const themeBtn = document.getElementById('themeBtn');
  const themeLabel = document.getElementById('themeLabel');
  const copyBtn = document.getElementById('copyBtn');

  // Clock
  function tickClock() {
    const d = new Date();
    mbClock.textContent = d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
  }
  tickClock();
  setInterval(tickClock, 30000);

  // Theme (Default: crisp macOS Daylight Liquid Glass)
  function setTheme(theme) {
    document.documentElement.setAttribute('data-theme', theme);
    themeLabel.textContent = theme === 'light' ? 'Dark' : 'Light';
    try { localStorage.setItem('orbs-theme', theme); } catch {}
  }
  setTheme((() => { try { return localStorage.getItem('orbs-theme'); } catch { return null; } })() || 'light');
  themeBtn.addEventListener('click', () => {
    setTheme(document.documentElement.getAttribute('data-theme') === 'light' ? 'dark' : 'light');
  });

  // Copy button
  copyBtn.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(document.getElementById('xattrCmd').textContent.trim());
      copyBtn.textContent = 'Copied';
      setTimeout(() => { copyBtn.textContent = 'Copy'; }, 1400);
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
    const existing = new Set(state.savedItems.map(i => i.name));
    let candidate = `${base}.${ext}`;
    let n = 2;
    while (existing.has(candidate)) { candidate = `${base} ${n}.${ext}`; n++; }
    return candidate;
  }

  function makeDummyImage(sample) {
    const c = document.createElement('canvas');
    c.width = 960; c.height = 720;
    const ctx = c.getContext('2d');
    const g = ctx.createLinearGradient(0, 0, c.width, c.height);
    g.addColorStop(0, sample.colors[0]);
    g.addColorStop(0.55, sample.colors[1]);
    g.addColorStop(1, sample.colors[2]);
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, c.width, c.height);

    ctx.fillStyle = 'rgba(255,255,255,0.88)';
    ctx.beginPath(); ctx.arc(680, 210, 74, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = 'rgba(18,22,32,0.45)';
    ctx.beginPath();
    ctx.moveTo(0, 720); ctx.lineTo(290, 390); ctx.lineTo(590, 560); ctx.lineTo(960, 420); ctx.lineTo(960, 720);
    ctx.closePath(); ctx.fill();

    if (sample.ext === 'pdf') {
      ctx.fillStyle = 'rgba(255,255,255,0.92)';
      ctx.fillRect(180, 110, 600, 500);
      ctx.fillStyle = '#1b1f28';
      ctx.font = '700 44px -apple-system, sans-serif';
      ctx.fillText('Orbs Brief', 240, 230);
      ctx.fillStyle = '#6c7486';
      ctx.fillRect(240, 276, 440, 16);
      ctx.fillRect(240, 314, 360, 16);
      ctx.fillRect(240, 352, 410, 16);
    }

    return {
      name: sample.name,
      ext: sample.ext,
      formatId: sample.formatId,
      sizeBytes: sample.sizeBytes,
      thumbURL: c.toDataURL('image/png'),
      canvasSource: c,
      width: c.width,
      height: c.height
    };
  }

  // Polar Wheel Geometry
  function activeTargets() {
    if (!state.files.length) return FORMATS;
    const set = new Set(state.files.map(f => f.formatId));
    return set.size === 1 ? FORMATS.filter(f => f.id !== [...set][0]) : FORMATS;
  }
  function polar(r, deg) {
    const rad = (deg * Math.PI) / 180;
    return { x: CX + r * Math.cos(rad), y: CY + r * Math.sin(rad) };
  }
  function wedgeD(a0, a1) {
    const p1 = polar(OUTER_R, a0), p2 = polar(OUTER_R, a1);
    const p3 = polar(INNER_R, a1), p4 = polar(INNER_R, a0);
    const big = a1 - a0 > 180 ? 1 : 0;
    return `M ${p1.x.toFixed(2)} ${p1.y.toFixed(2)} A ${OUTER_R} ${OUTER_R} 0 ${big} 1 ${p2.x.toFixed(2)} ${p2.y.toFixed(2)} L ${p3.x.toFixed(2)} ${p3.y.toFixed(2)} A ${INNER_R} ${INNER_R} 0 ${big} 0 ${p4.x.toFixed(2)} ${p4.y.toFixed(2)} Z`;
  }
  function hitTest(clientX, clientY) {
    const r = wheelSvg.getBoundingClientRect();
    const x = (clientX - r.left) * (380 / r.width) - CX;
    const y = (clientY - r.top) * (380 / r.height) - CY;
    const dist = Math.hypot(x, y);
    if (dist < INNER_R - 2 || dist > OUTER_R + 10) return null;
    let deg = (Math.atan2(y, x) * 180) / Math.PI + 90;
    while (deg < 0) deg += 360;
    while (deg >= 360) deg -= 360;
    const list = activeTargets();
    const span = 360 / list.length;
    const idx = Math.floor(deg / span);
    const local = deg - idx * span;
    if (local < GAP_DEG * 0.25 || local > span - GAP_DEG * 0.25) return null;
    return list[idx] || null;
  }

  function renderWheel() {
    const list = activeTargets();
    const span = 360 / list.length;
    wheelSvg.innerHTML = '';
    list.forEach((fmt, i) => {
      const a0 = -90 + i * span + GAP_DEG / 2;
      const a1 = -90 + (i + 1) * span - GAP_DEG / 2;
      const mid = (a0 + a1) / 2;
      const rad = (mid * Math.PI) / 180;
      const hov = state.hoveredId === fmt.id && fmt.available;
      const lift = hov ? 6 : 0;

      const g = document.createElementNS('http://www.w3.org/2000/svg', 'g');
      g.classList.add('wheel-slice');
      if (hov) g.classList.add('is-hovered');
      if (!fmt.available) g.classList.add('is-disabled');
      g.style.transform = `translate(${(Math.cos(rad) * lift).toFixed(1)}px, ${(Math.sin(rad) * lift).toFixed(1)}px)`;

      const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
      path.setAttribute('d', wedgeD(a0, a1));
      path.classList.add('wheel-slice-path');
      g.appendChild(path);

      const lp = polar((INNER_R + OUTER_R) / 2, mid);
      const t = document.createElementNS('http://www.w3.org/2000/svg', 'text');
      t.setAttribute('x', lp.x.toFixed(1));
      t.setAttribute('y', (lp.y - (hov || !fmt.available ? 5 : 0)).toFixed(1));
      t.classList.add('wheel-label');
      t.textContent = fmt.label;
      g.appendChild(t);

      if (hov || !fmt.available) {
        const s = document.createElementNS('http://www.w3.org/2000/svg', 'text');
        s.setAttribute('x', lp.x.toFixed(1));
        s.setAttribute('y', (lp.y + 9).toFixed(1));
        s.classList.add('wheel-sub');
        s.textContent = fmt.available ? fmt.sub : 'N/A';
        g.appendChild(s);
      }
      wheelSvg.appendChild(g);
    });
  }

  function renderOrbBody() {
    switch (state.mode) {
      case 'idle':
        orbBody.innerHTML = `
          <div class="aperture">
            <svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.5">
              <circle cx="12" cy="12" r="9"></circle>
              <circle cx="12" cy="12" r="3.8"></circle>
            </svg>
          </div>
          <span class="orb-lbl">Drop</span>`;
        break;
      case 'hovering':
        orbBody.innerHTML = `
          <svg viewBox="0 0 24 24" width="28" height="28" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">
            <circle cx="12" cy="12" r="9.5"></circle>
            <path d="M12 8v8M8.5 12.5 12 16l3.5-3.5"></path>
          </svg>
          <span class="orb-lbl strong">Release</span>`;
        break;
      case 'ready': {
        const first = state.files[0];
        const hov = FORMATS.find(f => f.id === state.hoveredId);
        const totalSize = fmtBytes(state.files.reduce((a, b) => a + b.sizeBytes, 0));
        const caption = hov ? (hov.available ? `→ ${hov.label}` : 'macOS only') : (state.files.length > 1 ? `Mixed · ${totalSize}` : first.ext.toUpperCase());
        orbBody.innerHTML = `
          <div class="orb-thumb-box">
            <img class="orb-thumb" src="${first.thumbURL}" alt="" />
            ${state.files.length > 1 ? `<span class="orb-badge">${state.files.length}</span>` : ''}
          </div>
          <span class="orb-lbl ${hov ? 'strong' : ''}">${caption}</span>`;
        break;
      }
      case 'converting':
        orbBody.innerHTML = `
          <span class="orb-pct">${state.progressLabel}</span>
          <span class="orb-lbl">${state.activeFmt ? state.activeFmt.label : ''}</span>`;
        break;
      case 'completed':
        orbBody.innerHTML = `
          <svg viewBox="0 0 32 24" width="28" height="22" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">
            <path d="M3 13l8 8L29 3"></path>
          </svg>
          <span class="orb-lbl strong">Saved</span>`;
        break;
      case 'error':
        orbBody.innerHTML = `<span class="orb-lbl strong">${state.errorMsg || 'Retry'}</span>`;
        break;
    }
  }

  function renderBar() {
    orbBar.innerHTML = '';
    if (state.mode === 'ready') {
      const p = document.createElement('button');
      p.type = 'button';
      p.className = 'orb-pill';
      const rTxt = state.resize === 'original' ? 'Orig' : state.resize === '1080p' ? '1080p' : `${state.resize}%`;
      p.textContent = `${state.quality}% · ${rTxt} · Options`;
      p.addEventListener('click', e => {
        e.stopPropagation();
        state.optionsOpen = !state.optionsOpen;
        optionsPop.hidden = !state.optionsOpen;
      });
      orbBar.appendChild(p);
    } else if (state.mode === 'completed') {
      const latest = state.savedItems[0];
      const reveal = document.createElement('button');
      reveal.type = 'button';
      reveal.className = 'orb-pill';
      reveal.textContent = latest ? `Save ${latest.name}` : 'Save Output';
      reveal.addEventListener('click', () => latest && triggerDownload(latest));
      const done = document.createElement('button');
      done.type = 'button';
      done.className = 'orb-pill muted';
      done.textContent = 'Done';
      done.addEventListener('click', resetOrb);
      orbBar.append(reveal, done);
    } else if (state.mode === 'error') {
      const ok = document.createElement('button');
      ok.type = 'button';
      ok.className = 'orb-pill';
      ok.textContent = 'Reset';
      ok.addEventListener('click', resetOrb);
      orbBar.appendChild(ok);
    }
  }

  function renderShelf() {
    shelfFolderName.textContent = state.saveFolder;
    shelfCount.textContent = state.savedItems.length;
    if (!state.savedItems.length) {
      shelfList.innerHTML = '<div class="shelf-empty">Converted files land here</div>';
      return;
    }
    shelfList.innerHTML = '';
    state.savedItems.slice(0, 6).forEach(item => {
      const row = document.createElement('div');
      row.className = 'shelf-item';
      row.innerHTML = `<div><strong>${item.name}</strong><small>${fmtBytes(item.blob.size)}</small></div>`;
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'shelf-dl';
      btn.textContent = 'Save';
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
    progBar.style.strokeDashoffset = (RING_C * (1 - Math.max(0.04, state.progress))).toFixed(1);
    if (state.mode === 'ready') renderWheel();
    renderOrbBody();
    renderBar();
    renderShelf();
    if (deskHint) deskHint.style.opacity = state.mode === 'idle' && !state.hidden ? '0.86' : '0';
  }

  function resetOrb() {
    state.cancel = true;
    state.optionsOpen = false;
    state.hoveredId = null;
    state.progress = 0;
    state.files = [];
    state.mode = 'idle';
    render();
  }

  function stageFiles(list, immediateFmt = null) {
    state.hidden = false;
    state.files = list;
    state.hoveredId = null;
    state.optionsOpen = false;
    state.mode = 'ready';
    render();
    if (immediateFmt && immediateFmt.available) startConvert(immediateFmt);
  }

  // Real local file loader with security checks
  function loadRealFile(file) {
    return new Promise((resolve, reject) => {
      if (!file.type.startsWith('image/')) return reject(new Error('Unsupported format'));
      if (file.size <= 0) return reject(new Error('File is empty'));
      if (file.size > MAX_WEB_BYTES) return reject(new Error('File too large'));
      const url = URL.createObjectURL(file);
      const img = new Image();
      img.onload = () => {
        if (img.naturalWidth > MAX_DIM || img.naturalHeight > MAX_DIM) {
          URL.revokeObjectURL(url);
          return reject(new Error('Dimensions too large'));
        }
        const ext = (file.name.split('.').pop() || 'png').toLowerCase();
        resolve({
          name: file.name,
          ext,
          formatId: ext === 'jpeg' ? 'jpg' : ext,
          sizeBytes: file.size,
          thumbURL: url,
          imageSource: img,
          width: img.naturalWidth,
          height: img.naturalHeight
        });
      };
      img.onerror = () => { URL.revokeObjectURL(url); reject(new Error("Couldn't read file")); };
      img.src = url;
    });
  }

  async function handleRealFiles(fileList, immediateFmt = null) {
    const out = [];
    for (const f of [...fileList]) {
      try { out.push(await loadRealFile(f)); } catch {}
    }
    if (!out.length) {
      state.mode = 'error';
      state.errorMsg = 'Unsupported';
      render();
      return;
    }
    stageFiles(out, immediateFmt);
  }

  // Encoders (100% client-side, zero uploads)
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
    const { width: w, height: h } = canvas;
    const data = canvas.getContext('2d').getImageData(0, 0, w, h).data;
    const stride = Math.floor((24 * w + 31) / 32) * 4;
    const buf = new ArrayBuffer(54 + stride * h);
    const dv = new DataView(buf);
    dv.setUint8(0, 0x42); dv.setUint8(1, 0x4d);
    dv.setUint32(2, 54 + stride * h, true);
    dv.setUint32(10, 54, true); dv.setUint32(14, 40, true);
    dv.setInt32(18, w, true); dv.setInt32(22, h, true);
    dv.setUint16(26, 1, true); dv.setUint16(28, 24, true);
    dv.setUint32(34, stride * h, true);
    const out = new Uint8Array(buf);
    for (let y = 0; y < h; y++) {
      const sy = h - 1 - y;
      for (let x = 0; x < w; x++) {
        const si = (sy * w + x) * 4, di = 54 + y * stride + x * 3;
        out[di] = data[si + 2]; out[di + 1] = data[si + 1]; out[di + 2] = data[si];
      }
    }
    return new Blob([buf], { type: 'image/bmp' });
  }

  async function toPDF(canvas, q) {
    const jBlob = await new Promise(r => canvas.toBlob(r, 'image/jpeg', q));
    const jb = new Uint8Array(await jBlob.arrayBuffer());
    const iw = canvas.width, ih = canvas.height;
    const pw = iw > ih ? 792 : 612, ph = iw > ih ? 612 : 792;
    const sc = Math.min((pw - 48) / iw, (ph - 48) / ih);
    const dw = (iw * sc).toFixed(2), dh = (ih * sc).toFixed(2);
    const dx = ((pw - iw * sc) / 2).toFixed(2), dy = ((ph - ih * sc) / 2).toFixed(2);
    const enc = new TextEncoder(), parts = [], offs = [0];
    let pos = 0;
    const ps = s => { const b = enc.encode(s); parts.push(b); pos += b.length; };
    ps('%PDF-1.4\n');
    offs.push(pos); ps('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    offs.push(pos); ps('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');
    offs.push(pos); ps(`3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pw} ${ph}] /Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>\nendobj\n`);
    offs.push(pos); ps(`4 0 obj\n<< /Type /XObject /Subtype /Image /Width ${iw} /Height ${ih} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${jb.length} >>\nstream\n`);
    parts.push(jb); pos += jb.length; ps('\nendstream\nendobj\n');
    const cs = `q\n${dw} 0 0 ${dh} ${dx} ${dy} cm\n/Im0 Do\nQ\n`;
    offs.push(pos); ps(`5 0 obj\n<< /Length ${cs.length} >>\nstream\n${cs}endstream\nendobj\n`);
    const xp = pos;
    ps(`xref\n0 ${offs.length}\n0000000000 65535 f \n`);
    for (let i = 1; i < offs.length; i++) ps(String(offs[i]).padStart(10, '0') + ' 00000 n \n');
    ps(`trailer\n<< /Size ${offs.length} /Root 1 0 R >>\nstartxref\n${xp}\n%%EOF\n`);
    return new Blob(parts, { type: 'application/pdf' });
  }

  function triggerDownload(item) {
    const a = document.createElement('a');
    a.href = item.url;
    a.download = item.name;
    document.body.appendChild(a);
    a.click();
    a.remove();
  }

  async function startConvert(fmt) {
    if (!fmt || !fmt.available || !state.files.length) return;
    state.optionsOpen = false;
    state.hoveredId = null;
    state.activeFmt = fmt;
    state.cancel = false;
    state.mode = 'converting';
    state.progress = 0.08;
    state.progressLabel = '0%';
    render();

    const total = state.files.length;
    for (let i = 0; i < total; i++) {
      if (state.cancel) { state.mode = 'ready'; render(); return; }
      const item = state.files[i];
      await new Promise(r => setTimeout(r, 240));
      const { w, h } = targetSize(item.width, item.height);
      const canvas = document.createElement('canvas');
      canvas.width = w; canvas.height = h;
      const ctx = canvas.getContext('2d');
      if (fmt.opaque) { ctx.fillStyle = '#ffffff'; ctx.fillRect(0, 0, w, h); }
      ctx.drawImage(item.canvasSource || item.imageSource, 0, 0, w, h);
      const q = state.quality / 100;
      const blob = fmt.id === 'bmp' ? toBMP(canvas) : fmt.id === 'pdf' ? await toPDF(canvas, q) : await new Promise(r => canvas.toBlob(r, fmt.mime, fmt.lossy ? q : undefined));
      const base = sanitizeName(item.name.replace(/\.[^.]+$/, ''));
      const outName = uniqueName(base, fmt.ext);
      state.savedItems.unshift({ name: outName, blob, url: URL.createObjectURL(blob) });

      state.progress = (i + 1) / total;
      state.progressLabel = total > 1 ? `${i + 1} / ${total}` : `${Math.round(state.progress * 100)}%`;
      render();
    }

    await new Promise(r => setTimeout(r, 180));
    state.mode = 'completed';
    render();
  }

  // Desktop Sample Files — Click OR Drag straight onto the Liquid Glass Orb!
  document.querySelectorAll('.desk-file').forEach(btn => {
    const idx = Number(btn.dataset.sample);
    btn.addEventListener('click', () => stageFiles([makeDummyImage(SAMPLES[idx])]));
    btn.addEventListener('dragstart', e => {
      e.dataTransfer.setData('text/orbs-sample', String(idx));
      e.dataTransfer.effectAllowed = 'copy';
    });
  });

  // Wheel hover & click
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

  // Drag-and-drop onto Orb (accepts BOTH desktop dummy files AND real files from user's Mac!)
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
    const sampleIdx = e.dataTransfer.getData('text/orbs-sample');
    if (sampleIdx !== '') {
      stageFiles([makeDummyImage(SAMPLES[Number(sampleIdx)])], target);
    } else if (e.dataTransfer.files && e.dataTransfer.files.length) {
      handleRealFiles(e.dataTransfer.files, target);
    } else if (state.mode === 'hovering') {
      state.mode = 'idle'; render();
    }
  });

  // Move the floating Orb smoothly anywhere inside the macOS desktop
  let dragOrb = null;
  centerOrb.addEventListener('pointerdown', e => {
    if (e.button !== 0) return;
    const fRect = macFrame.getBoundingClientRect();
    const oRect = orbWindow.getBoundingClientRect();
    dragOrb = {
      sx: e.clientX, sy: e.clientY,
      ox: oRect.left - fRect.left + oRect.width / 2,
      oy: oRect.top - fRect.top + oRect.height / 2,
      moved: false
    };
    centerOrb.setPointerCapture(e.pointerId);
  });
  centerOrb.addEventListener('pointermove', e => {
    if (!dragOrb) return;
    const dx = e.clientX - dragOrb.sx, dy = e.clientY - dragOrb.sy;
    if (Math.hypot(dx, dy) > 4) dragOrb.moved = true;
    const nx = Math.min(Math.max(dragOrb.ox + dx, 100), macFrame.clientWidth - 100);
    const ny = Math.min(Math.max(dragOrb.oy + dy, 120), macFrame.clientHeight - 100);
    orbWindow.style.left = `${nx}px`;
    orbWindow.style.top = `${ny}px`;
  });
  centerOrb.addEventListener('pointerup', () => {
    if (!dragOrb) return;
    const moved = dragOrb.moved;
    dragOrb = null;
    if (!moved) {
      if (state.mode === 'idle' || state.mode === 'error') realFileInput.click();
      else if (state.mode === 'converting') state.cancel = true;
    }
  });

  // Buttons & Controls
  dismissBtn.addEventListener('click', resetOrb);
  browseRealBtn.addEventListener('click', () => realFileInput.click());
  realFileInput.addEventListener('change', () => {
    if (realFileInput.files.length) handleRealFiles(realFileInput.files);
    realFileInput.value = '';
  });

  function toggleOrbit() { state.hidden = !state.hidden; render(); }
  mbOrbsBtn.addEventListener('click', toggleOrbit);
  summonDemoBtn.addEventListener('click', toggleOrbit);
  resetDesktopBtn.addEventListener('click', () => {
    state.hidden = false;
    state.savedItems = [];
    orbWindow.style.left = '50%';
    orbWindow.style.top = '50%';
    resetOrb();
  });

  qualSlider.addEventListener('input', () => {
    state.quality = Number(qualSlider.value);
    qualVal.textContent = `${state.quality}%`;
    renderBar();
  });
  document.querySelectorAll('.seg').forEach(seg => {
    seg.addEventListener('click', () => {
      document.querySelectorAll('.seg').forEach(s => s.classList.remove('active'));
      seg.classList.add('active');
      state.resize = seg.dataset.resize;
      renderBar();
    });
  });
  stripToggle.addEventListener('change', () => { state.stripExif = stripToggle.checked; });
  saveModeSelect.addEventListener('change', () => {
    state.saveFolder = saveModeSelect.value;
    renderShelf();
  });

  document.addEventListener('click', e => {
    if (state.optionsOpen && !optionsPop.contains(e.target) && !orbBar.contains(e.target)) {
      state.optionsOpen = false;
      optionsPop.hidden = true;
    }
  });

  document.addEventListener('keydown', e => {
    if ((e.ctrlKey && e.metaKey && e.key.toLowerCase() === 'o') || (e.ctrlKey && e.altKey && e.key.toLowerCase() === 'o')) {
      e.preventDefault();
      toggleOrbit();
      return;
    }
    if (e.key === 'Escape') {
      if (state.optionsOpen) { state.optionsOpen = false; optionsPop.hidden = true; }
      else if (state.mode === 'converting') state.cancel = true;
      else if (state.mode !== 'idle') resetOrb();
    }
  });

  render();
})();
