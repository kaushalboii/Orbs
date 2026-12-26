(() => {
  'use strict';

  // Supported browser-side offline targets (100% client-side, zero uploads).
  const WEB_FORMATS = [
    { id: 'png',  label: 'PNG',  sub: 'Lossless',       mime: 'image/png',        ext: 'png',  available: true,  lossy: false, opaque: false },
    { id: 'jpg',  label: 'JPG',  sub: 'Compact photo',  mime: 'image/jpeg',       ext: 'jpg',  available: true,  lossy: true,  opaque: true  },
    { id: 'webp', label: 'WEBP', sub: 'Web image',      mime: 'image/webp',       ext: 'webp', available: true,  lossy: true,  opaque: false },
    { id: 'bmp',  label: 'BMP',  sub: 'Bitmap',         mime: 'image/bmp',        ext: 'bmp',  available: true,  lossy: false, opaque: true  },
    { id: 'pdf',  label: 'PDF',  sub: 'Document',       mime: 'application/pdf',  ext: 'pdf',  available: true,  lossy: false, opaque: true  },
    { id: 'heic', label: 'HEIC', sub: 'macOS app',      mime: 'image/heic',       ext: 'heic', available: false, lossy: true,  opaque: false },
    { id: 'tiff', label: 'TIFF', sub: 'macOS app',      mime: 'image/tiff',       ext: 'tiff', available: false, lossy: false, opaque: false }
  ];

  const CX = 190;
  const CY = 190;
  const INNER_R = 82;
  const OUTER_R = 160;
  const GAP_DEG = 3.2;
  const CIRCUMFERENCE = 2 * Math.PI * 63;

  const state = {
    mode: 'idle', // idle | hovering | ready | converting | completed | error
    files: [],    // { name, ext, formatId, thumbURL, image, width, height }
    hoveredId: null,
    optionsOpen: false,
    quality: 85,
    resize: 'original',
    progress: 0,
    progressLabel: '0%',
    activeTarget: null,
    results: [],  // { name, blob, url, size, targetLabel }
    errorMsg: '',
    cancelFlag: false
  };

  // Elements
  const stage = document.getElementById('orbStage');
  const arena = document.getElementById('orbArena');
  const wheelSvg = document.getElementById('wheelSvg');
  const centerOrb = document.getElementById('centerOrb');
  const orbInner = document.getElementById('orbInner');
  const progressArc = document.getElementById('progressArc');
  const dismissBtn = document.getElementById('dismissBtn');
  const orbFooter = document.getElementById('orbFooter');
  const fileInput = document.getElementById('fileInput');
  const trySampleBtn = document.getElementById('trySampleBtn');
  const optionsPopover = document.getElementById('optionsPopover');
  const qualityRange = document.getElementById('qualityRange');
  const qualityVal = document.getElementById('qualityVal');
  const metaToggle = document.getElementById('metaToggle');
  const metaLabel = document.getElementById('metaLabel');
  const themeToggle = document.getElementById('themeToggle');
  const sunIcon = document.getElementById('themeIconSun');
  const moonIcon = document.getElementById('themeIconMoon');
  const heroImg = document.getElementById('heroImg');
  const statesImg = document.getElementById('statesImg');

  // Theme management
  function applyTheme(theme) {
    document.documentElement.setAttribute('data-theme', theme);
    sunIcon.style.display = theme === 'dark' ? 'block' : 'none';
    moonIcon.style.display = theme === 'light' ? 'block' : 'none';
    heroImg.src = theme === 'dark' ? 'assets/orbs-hero-dark.png' : 'assets/orbs-hero-light.png';
    statesImg.src = theme === 'dark' ? 'assets/orbs-states-dark.png' : 'assets/orbs-states-light.png';
    try { localStorage.setItem('orbs-theme', theme); } catch {}
  }

  const savedTheme = (() => {
    try { return localStorage.getItem('orbs-theme'); } catch { return null; }
  })();
  applyTheme(savedTheme || 'dark');

  themeToggle.addEventListener('click', () => {
    const next = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
    applyTheme(next);
  });

  // Copy buttons
  document.querySelectorAll('.copy-btn').forEach(btn => {
    btn.addEventListener('click', async () => {
      const target = document.getElementById(btn.dataset.copy);
      if (!target) return;
      try {
        await navigator.clipboard.writeText(target.textContent.trim());
        const prev = btn.textContent;
        btn.textContent = 'Copied';
        setTimeout(() => { btn.textContent = prev; }, 1400);
      } catch {}
    });
  });

  // Polar geometry helpers (exact match to Swift RadialWheelView)
  function activeTargets() {
    if (!state.files.length) return WEB_FORMATS;
    const uniqueExts = new Set(state.files.map(f => f.formatId));
    if (uniqueExts.size === 1) {
      const only = [...uniqueExts][0];
      return WEB_FORMATS.filter(f => f.id !== only);
    }
    return WEB_FORMATS;
  }

  function polarToCartesian(cx, cy, r, deg) {
    const rad = (deg * Math.PI) / 180;
    return { x: cx + r * Math.cos(rad), y: cy + r * Math.sin(rad) };
  }

  function slicePathD(startDeg, endDeg, rIn, rOut) {
    const p1 = polarToCartesian(CX, CY, rOut, startDeg);
    const p2 = polarToCartesian(CX, CY, rOut, endDeg);
    const p3 = polarToCartesian(CX, CY, rIn, endDeg);
    const p4 = polarToCartesian(CX, CY, rIn, startDeg);
    const largeArc = endDeg - startDeg > 180 ? 1 : 0;
    return [
      `M ${p1.x.toFixed(2)} ${p1.y.toFixed(2)}`,
      `A ${rOut} ${rOut} 0 ${largeArc} 1 ${p2.x.toFixed(2)} ${p2.y.toFixed(2)}`,
      `L ${p3.x.toFixed(2)} ${p3.y.toFixed(2)}`,
      `A ${rIn} ${rIn} 0 ${largeArc} 0 ${p4.x.toFixed(2)} ${p4.y.toFixed(2)}`,
      'Z'
    ].join(' ');
  }

  function hitTestWheel(clientX, clientY) {
    const rect = wheelSvg.getBoundingClientRect();
    const scaleX = 380 / rect.width;
    const scaleY = 380 / rect.height;
    const x = (clientX - rect.left) * scaleX - CX;
    const y = (clientY - rect.top) * scaleY - CY;
    const dist = Math.hypot(x, y);
    if (dist < INNER_R - 2 || dist > OUTER_R + 10) return null;

    let deg = (Math.atan2(y, x) * 180) / Math.PI + 90;
    while (deg < 0) deg += 360;
    while (deg >= 360) deg -= 360;

    const list = activeTargets();
    const span = 360 / list.length;
    const idx = Math.floor(deg / span);
    if (idx < 0 || idx >= list.length) return null;
    const local = deg - idx * span;
    if (local < GAP_DEG * 0.25 || local > span - GAP_DEG * 0.25) return null;
    return list[idx];
  }

  function buildWheel() {
    const list = activeTargets();
    const span = 360 / list.length;
    wheelSvg.innerHTML = '';

    list.forEach((fmt, idx) => {
      const startDeg = -90 + idx * span + GAP_DEG / 2;
      const endDeg = -90 + (idx + 1) * span - GAP_DEG / 2;
      const midDeg = (startDeg + endDeg) / 2;
      const midRad = (midDeg * Math.PI) / 180;
      const isHovered = state.hoveredId === fmt.id && fmt.available;
      const lift = isHovered ? 6 : 0;

      const g = document.createElementNS('http://www.w3.org/2000/svg', 'g');
      g.classList.add('wheel-slice');
      if (isHovered) g.classList.add('is-hovered');
      if (!fmt.available) g.classList.add('is-disabled');
      g.dataset.format = fmt.id;
      g.style.transform = `translate(${(Math.cos(midRad) * lift).toFixed(2)}px, ${(Math.sin(midRad) * lift).toFixed(2)}px)`;

      const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
      path.setAttribute('d', slicePathD(startDeg, endDeg, INNER_R, OUTER_R));
      path.classList.add('wheel-slice-path');
      g.appendChild(path);

      const labelPos = polarToCartesian(CX, CY, (INNER_R + OUTER_R) / 2, midDeg);
      const label = document.createElementNS('http://www.w3.org/2000/svg', 'text');
      label.setAttribute('x', labelPos.x.toFixed(1));
      label.setAttribute('y', (labelPos.y - (isHovered || !fmt.available ? 5 : 0)).toFixed(1));
      label.classList.add('wheel-label');
      label.textContent = fmt.label;
      g.appendChild(label);

      if (isHovered || !fmt.available) {
        const sub = document.createElementNS('http://www.w3.org/2000/svg', 'text');
        sub.setAttribute('x', labelPos.x.toFixed(1));
        sub.setAttribute('y', (labelPos.y + 9).toFixed(1));
        sub.classList.add('wheel-sub');
        sub.textContent = fmt.available ? fmt.sub : 'N/A';
        g.appendChild(sub);
      }

      wheelSvg.appendChild(g);
    });
  }

  function renderOrbInner() {
    switch (state.mode) {
      case 'idle':
        orbInner.innerHTML = `
          <div class="orb-aperture">
            <svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.3">
              <circle cx="12" cy="12" r="9"></circle>
              <circle cx="12" cy="12" r="4"></circle>
              <path d="M12 3v5M19.8 7.5l-4.3 2.5M19.8 16.5l-4.3-2.5M12 21v-5M4.2 16.5l4.3-2.5M4.2 7.5l4.3 2.5" opacity="0.55"></path>
            </svg>
          </div>
          <span class="orb-caption">Orbs</span>`;
        break;
      case 'hovering':
        orbInner.innerHTML = `
          <svg viewBox="0 0 24 24" width="28" height="28" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">
            <circle cx="12" cy="12" r="9.5"></circle>
            <path d="M12 8v8M8.5 12.5 12 16l3.5-3.5"></path>
          </svg>
          <span class="orb-caption strong">Drop</span>`;
        break;
      case 'ready': {
        const first = state.files[0];
        const count = state.files.length;
        const hoveredFmt = WEB_FORMATS.find(f => f.id === state.hoveredId);
        const unique = new Set(state.files.map(f => f.ext.toUpperCase()));
        const detected = unique.size === 1 ? [...unique][0] : 'Mixed';
        const caption = hoveredFmt ? (hoveredFmt.available ? `→ ${hoveredFmt.label}` : 'macOS only') : detected;
        orbInner.innerHTML = `
          <div class="thumb-wrap">
            ${count > 1 ? '<div class="thumb-stack-back"></div>' : ''}
            <img class="thumb-img" src="${first.thumbURL}" alt="Preview" />
            ${count > 1 ? `<span class="count-badge">${count}</span>` : ''}
          </div>
          <span class="orb-caption ${hoveredFmt ? 'strong' : ''}">${caption}</span>`;
        break;
      }
      case 'converting':
        orbInner.innerHTML = `
          <span class="orb-percent">${state.progressLabel}</span>
          <span class="orb-caption">${state.activeTarget ? state.activeTarget.label : ''}</span>`;
        break;
      case 'completed':
        orbInner.innerHTML = `
          <svg viewBox="0 0 32 24" width="28" height="22" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">
            <path d="M3 13l8 8L29 3"></path>
          </svg>
          <span class="orb-caption">${state.results.length === 1 ? state.results[0].targetLabel : `${state.results.length} Saved`}</span>`;
        break;
      case 'error':
        orbInner.innerHTML = `
          <svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="currentColor" stroke-width="1.6">
            <circle cx="12" cy="12" r="9.5"></circle>
            <path d="M12 8v5M12 16h.01" stroke-linecap="round"></path>
          </svg>
          <span class="orb-caption">Retry</span>`;
        break;
    }
  }

  function renderFooter() {
    orbFooter.innerHTML = '';
    if (state.mode === 'ready') {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'footer-pill';
      const rLabel = state.resize === 'original' ? 'Original' : state.resize === '1080p' ? '1080p' : `${state.resize}%`;
      btn.innerHTML = `
        <svg viewBox="0 0 24 24" width="12" height="12" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round">
          <line x1="4" y1="7" x2="20" y2="7"></line>
          <line x1="4" y1="17" x2="20" y2="17"></line>
          <circle cx="9" cy="7" r="2.2" fill="currentColor"></circle>
          <circle cx="15" cy="17" r="2.2" fill="currentColor"></circle>
        </svg>
        <span>${state.quality}% · ${rLabel}</span>`;
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        state.optionsOpen = !state.optionsOpen;
        optionsPopover.hidden = !state.optionsOpen;
      });
      orbFooter.appendChild(btn);
    } else if (state.mode === 'completed') {
      const dlBtn = document.createElement('button');
      dlBtn.type = 'button';
      dlBtn.className = 'footer-pill';
      dlBtn.textContent = state.results.length === 1
        ? `Download ${state.results[0].name}`
        : `Download All (${state.results.length})`;
      dlBtn.addEventListener('click', () => triggerDownloads(state.results));

      const doneBtn = document.createElement('button');
      doneBtn.type = 'button';
      doneBtn.className = 'footer-pill muted';
      doneBtn.textContent = 'Done';
      doneBtn.addEventListener('click', resetOrb);

      orbFooter.append(dlBtn, doneBtn);
    } else if (state.mode === 'error') {
      const errPill = document.createElement('button');
      errPill.type = 'button';
      errPill.className = 'footer-pill';
      errPill.textContent = state.errorMsg || "Couldn't read file";
      errPill.addEventListener('click', resetOrb);
      orbFooter.appendChild(errPill);
    }
  }

  function render() {
    stage.classList.toggle('is-hovering', state.mode === 'hovering');
    stage.classList.toggle('is-ready', state.mode === 'ready');
    stage.classList.toggle('is-converting', state.mode === 'converting');
    optionsPopover.hidden = !state.optionsOpen || state.mode !== 'ready';

    const offset = CIRCUMFERENCE * (1 - Math.max(0.04, state.progress));
    progressArc.style.strokeDashoffset = offset.toFixed(1);

    if (state.mode === 'ready') buildWheel();
    renderOrbInner();
    renderFooter();
  }

  function cleanupResultURLs() {
    state.results.forEach(r => URL.revokeObjectURL(r.url));
    state.results = [];
  }

  function resetOrb() {
    state.cancelFlag = true;
    state.optionsOpen = false;
    state.hoveredId = null;
    state.progress = 0;
    state.files.forEach(f => {
      if (f.thumbURL && f.thumbURL.startsWith('blob:')) URL.revokeObjectURL(f.thumbURL);
    });
    state.files = [];
    cleanupResultURLs();
    state.mode = 'idle';
    render();
  }

  // Real offline image ingestion
  function loadFileObject(file) {
    return new Promise((resolve, reject) => {
      if (!file.type.startsWith('image/')) {
        reject(new Error('Unsupported format'));
        return;
      }
      const url = URL.createObjectURL(file);
      const img = new Image();
      img.onload = () => {
        const ext = (file.name.split('.').pop() || 'png').toLowerCase();
        const formatId = ext === 'jpeg' ? 'jpg' : ext;
        resolve({
          name: file.name,
          ext,
          formatId,
          thumbURL: url,
          image: img,
          width: img.naturalWidth,
          height: img.naturalHeight
        });
      };
      img.onerror = () => {
        URL.revokeObjectURL(url);
        reject(new Error("Couldn't read file"));
      };
      img.src = url;
    });
  }

  async function ingestFiles(fileList, immediateFormat = null) {
    const incoming = [...fileList];
    if (!incoming.length) return;
    try {
      const loaded = [];
      for (const f of incoming) {
        try { loaded.push(await loadFileObject(f)); } catch {}
      }
      if (!loaded.length) {
        state.mode = 'error';
        state.errorMsg = 'Unsupported format';
        render();
        return;
      }
      cleanupResultURLs();
      state.files = loaded;
      state.hoveredId = null;
      state.optionsOpen = false;
      state.mode = 'ready';
      render();
      if (immediateFormat && immediateFormat.available) {
        startConversion(immediateFormat);
      }
    } catch (e) {
      state.mode = 'error';
      state.errorMsg = e.message || "Couldn't read file";
      render();
    }
  }

  function computeTargetSize(w, h) {
    if (state.resize === '75') return { w: Math.max(1, Math.round(w * 0.75)), h: Math.max(1, Math.round(h * 0.75)) };
    if (state.resize === '50') return { w: Math.max(1, Math.round(w * 0.50)), h: Math.max(1, Math.round(h * 0.50)) };
    if (state.resize === '1080p') {
      const s = Math.min(1, 1920 / Math.max(w, h), 1080 / Math.min(w, h));
      return { w: Math.max(1, Math.round(w * s)), h: Math.max(1, Math.round(h * s)) };
    }
    return { w, h };
  }

  // Pure JS 24-bit BMP encoder (zero dependencies)
  function canvasToBMPBlob(canvas) {
    const ctx = canvas.getContext('2d');
    const { width: w, height: h } = canvas;
    const imgData = ctx.getImageData(0, 0, w, h).data;
    const rowStride = Math.floor((24 * w + 31) / 32) * 4;
    const pixelSize = rowStride * h;
    const buf = new ArrayBuffer(54 + pixelSize);
    const dv = new DataView(buf);
    dv.setUint8(0, 0x42); dv.setUint8(1, 0x4d);
    dv.setUint32(2, 54 + pixelSize, true);
    dv.setUint32(10, 54, true);
    dv.setUint32(14, 40, true);
    dv.setInt32(18, w, true);
    dv.setInt32(22, h, true);
    dv.setUint16(26, 1, true);
    dv.setUint16(28, 24, true);
    dv.setUint32(34, pixelSize, true);

    const bytes = new Uint8Array(buf);
    for (let y = 0; y < h; y++) {
      const srcY = h - 1 - y;
      for (let x = 0; x < w; x++) {
        const si = (srcY * w + x) * 4;
        const di = 54 + y * rowStride + x * 3;
        bytes[di] = imgData[si + 2];
        bytes[di + 1] = imgData[si + 1];
        bytes[di + 2] = imgData[si];
      }
    }
    return new Blob([buf], { type: 'image/bmp' });
  }

  // Minimal pure JS PDF 1.4 writer wrapping JPEG DCTDecode bytes (zero dependencies)
  async function canvasToPDFBlob(canvas, quality) {
    const jpegBlob = await new Promise(res => canvas.toBlob(res, 'image/jpeg', quality));
    const jpegBytes = new Uint8Array(await jpegBlob.arrayBuffer());
    const iw = canvas.width;
    const ih = canvas.height;
    const landscape = iw > ih;
    const pw = landscape ? 792 : 612;
    const ph = landscape ? 612 : 792;
    const margin = 24;
    const scale = Math.min((pw - margin * 2) / iw, (ph - margin * 2) / ih);
    const dw = (iw * scale).toFixed(2);
    const dh = (ih * scale).toFixed(2);
    const dx = ((pw - iw * scale) / 2).toFixed(2);
    const dy = ((ph - ih * scale) / 2).toFixed(2);

    const enc = new TextEncoder();
    const parts = [];
    const offsets = [0];
    let pos = 0;

    function pushStr(s) {
      const b = enc.encode(s);
      parts.push(b);
      pos += b.length;
    }
    function pushBytes(b) {
      parts.push(b);
      pos += b.length;
    }

    pushStr('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
    offsets.push(pos);
    pushStr('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    offsets.push(pos);
    pushStr('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');
    offsets.push(pos);
    pushStr(`3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pw} ${ph}] /Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>\nendobj\n`);
    offsets.push(pos);
    pushStr(`4 0 obj\n<< /Type /XObject /Subtype /Image /Width ${iw} /Height ${ih} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${jpegBytes.length} >>\nstream\n`);
    pushBytes(jpegBytes);
    pushStr('\nendstream\nendobj\n');
    const contentStream = `q\n${dw} 0 0 ${dh} ${dx} ${dy} cm\n/Im0 Do\nQ\n`;
    offsets.push(pos);
    pushStr(`5 0 obj\n<< /Length ${contentStream.length} >>\nstream\n${contentStream}endstream\nendobj\n`);

    const xrefPos = pos;
    pushStr(`xref\n0 ${offsets.length}\n0000000000 65535 f \n`);
    for (let i = 1; i < offsets.length; i++) {
      pushStr(String(offsets[i]).padStart(10, '0') + ' 00000 n \n');
    }
    pushStr(`trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\nstartxref\n${xrefPos}\n%%EOF\n`);

    return new Blob(parts, { type: 'application/pdf' });
  }

  async function convertOne(item, fmt) {
    const { w, h } = computeTargetSize(item.width, item.height);
    const canvas = document.createElement('canvas');
    canvas.width = w;
    canvas.height = h;
    const ctx = canvas.getContext('2d');
    if (fmt.opaque) {
      ctx.fillStyle = '#ffffff';
      ctx.fillRect(0, 0, w, h);
    }
    ctx.drawImage(item.image, 0, 0, w, h);

    const q = state.quality / 100;
    let blob;
    if (fmt.id === 'bmp') {
      blob = canvasToBMPBlob(canvas);
    } else if (fmt.id === 'pdf') {
      blob = await canvasToPDFBlob(canvas, q);
    } else {
      blob = await new Promise(resolve => {
        canvas.toBlob(resolve, fmt.mime, fmt.lossy ? q : undefined);
      });
    }
    const baseName = item.name.replace(/\.[^.]+$/, '');
    const outName = `${baseName}.${fmt.ext}`;
    return {
      name: outName,
      blob,
      url: URL.createObjectURL(blob),
      size: blob.size,
      targetLabel: fmt.label
    };
  }

  async function startConversion(fmt) {
    if (!fmt || !fmt.available || !state.files.length) return;
    state.optionsOpen = false;
    state.hoveredId = null;
    state.activeTarget = fmt;
    state.cancelFlag = false;
    state.mode = 'converting';
    state.progress = 0.08;
    state.progressLabel = state.files.length > 1 ? `0 / ${state.files.length}` : '0%';
    render();

    const results = [];
    const total = state.files.length;

    for (let i = 0; i < total; i++) {
      if (state.cancelFlag) {
        state.mode = 'ready';
        render();
        return;
      }
      await new Promise(r => setTimeout(r, total === 1 ? 260 : 180));
      const res = await convertOne(state.files[i], fmt);
      results.push(res);
      state.progress = (i + 1) / total;
      state.progressLabel = total > 1 ? `${i + 1} / ${total}` : `${Math.round(state.progress * 100)}%`;
      render();
    }

    await new Promise(r => setTimeout(r, 180));
    state.results = results;
    state.mode = 'completed';
    render();
    triggerDownloads(results);
  }

  function triggerDownloads(results) {
    results.forEach((res, idx) => {
      setTimeout(() => {
        const a = document.createElement('a');
        a.href = res.url;
        a.download = res.name;
        document.body.appendChild(a);
        a.click();
        a.remove();
      }, idx * 140);
    });
  }

  // Generate sample monochrome alpine PNG for instant one-click demo
  function loadSampleImage() {
    const c = document.createElement('canvas');
    c.width = 1280;
    c.height = 960;
    const ctx = c.getContext('2d');
    const sky = ctx.createLinearGradient(0, 0, 0, 720);
    sky.addColorStop(0, '#363b45');
    sky.addColorStop(0.55, '#8f949e');
    sky.addColorStop(1, '#e1e2e5');
    ctx.fillStyle = sky;
    ctx.fillRect(0, 0, 1280, 960);

    ctx.fillStyle = 'rgba(255,255,255,0.92)';
    ctx.beginPath();
    ctx.arc(880, 290, 92, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = '#42464f';
    ctx.beginPath();
    ctx.moveTo(0, 960); ctx.lineTo(0, 560); ctx.lineTo(350, 390);
    ctx.lineTo(710, 540); ctx.lineTo(1060, 410); ctx.lineTo(1280, 580); ctx.lineTo(1280, 960);
    ctx.closePath(); ctx.fill();

    ctx.fillStyle = '#1b1d22';
    ctx.beginPath();
    ctx.moveTo(0, 960); ctx.lineTo(0, 680); ctx.lineTo(440, 520);
    ctx.lineTo(860, 690); ctx.lineTo(1280, 560); ctx.lineTo(1280, 960);
    ctx.closePath(); ctx.fill();

    c.toBlob(blob => {
      const sampleFile = new File([blob], 'alpine-sample.png', { type: 'image/png' });
      ingestFiles([sampleFile]);
    }, 'image/png');
  }

  // Event listeners
  centerOrb.addEventListener('click', () => {
    if (state.mode === 'idle' || state.mode === 'error') {
      fileInput.click();
    } else if (state.mode === 'converting') {
      state.cancelFlag = true;
    }
  });

  dismissBtn.addEventListener('click', resetOrb);

  fileInput.addEventListener('change', () => {
    if (fileInput.files.length) ingestFiles(fileInput.files);
    fileInput.value = '';
  });

  trySampleBtn.addEventListener('click', loadSampleImage);

  // Polar hover & click on radial wheel
  wheelSvg.addEventListener('mousemove', e => {
    if (state.mode !== 'ready') return;
    const hit = hitTestWheel(e.clientX, e.clientY);
    const nextId = hit ? hit.id : null;
    if (nextId !== state.hoveredId) {
      state.hoveredId = nextId;
      buildWheel();
      renderOrbInner();
    }
  });

  wheelSvg.addEventListener('mouseleave', () => {
    if (state.mode !== 'ready' || !state.hoveredId) return;
    state.hoveredId = null;
    buildWheel();
    renderOrbInner();
  });

  wheelSvg.addEventListener('click', e => {
    if (state.mode !== 'ready') return;
    const hit = hitTestWheel(e.clientX, e.clientY);
    if (hit && hit.available) {
      startConversion(hit);
    }
  });

  // Drag & Drop (supports both drop-to-open AND drag-to-slice-and-release!)
  ['dragenter', 'dragover'].forEach(evtName => {
    arena.addEventListener(evtName, e => {
      e.preventDefault();
      e.stopPropagation();
      if (state.mode === 'ready') {
        const hit = hitTestWheel(e.clientX, e.clientY);
        const nextId = hit ? hit.id : null;
        if (nextId !== state.hoveredId) {
          state.hoveredId = nextId;
          buildWheel();
          renderOrbInner();
        }
      } else if (state.mode !== 'hovering' && state.mode !== 'converting') {
        state.mode = 'hovering';
        render();
      }
    });
  });

  arena.addEventListener('dragleave', e => {
    if (e.relatedTarget && arena.contains(e.relatedTarget)) return;
    if (state.mode === 'hovering') {
      state.mode = 'idle';
      render();
    }
  });

  arena.addEventListener('drop', e => {
    e.preventDefault();
    e.stopPropagation();
    const targetSlice = state.mode === 'ready' ? hitTestWheel(e.clientX, e.clientY) : null;
    if (e.dataTransfer.files && e.dataTransfer.files.length) {
      ingestFiles(e.dataTransfer.files, targetSlice);
    } else if (state.mode === 'hovering') {
      state.mode = 'idle';
      render();
    }
  });

  // Options controls
  qualityRange.addEventListener('input', () => {
    state.quality = Number(qualityRange.value);
    qualityVal.textContent = `${state.quality}%`;
    renderFooter();
  });

  document.querySelectorAll('.seg').forEach(seg => {
    seg.addEventListener('click', () => {
      document.querySelectorAll('.seg').forEach(s => s.classList.remove('active'));
      seg.classList.add('active');
      state.resize = seg.dataset.resize;
      renderFooter();
    });
  });

  metaToggle.addEventListener('change', () => {
    metaLabel.textContent = metaToggle.checked ? 'Keep EXIF (macOS app)' : 'Strip EXIF (Canvas)';
  });

  document.addEventListener('click', e => {
    if (state.optionsOpen && !optionsPopover.contains(e.target) && !orbFooter.contains(e.target)) {
      state.optionsOpen = false;
      optionsPopover.hidden = true;
    }
  });

  document.addEventListener('keydown', e => {
    if (e.key === 'Escape') {
      if (state.optionsOpen) {
        state.optionsOpen = false;
        optionsPopover.hidden = true;
      } else if (state.mode === 'converting') {
        state.cancelFlag = true;
      } else if (state.mode !== 'idle') {
        resetOrb();
      }
    }
  });

  render();
})();
