(() => {
  'use strict';

  /**
   * Orbs 3D Scroll-Driven Liquid Glass Film Engine
   * ---------------------------------------------
   * Zero-dependency, 60-120fps perspective 3D renderer with:
   * - True extruded 3D beveled annular glass wedges (top/bottom/inner/outer/side walls)
   * - Real Z-depth painter sorting & interactive camera orbit (scroll + mouse parallax)
   * - Multi-layer refractive glass sphere with Fresnel chromatic dispersion & caustic highlights
   * - Recessed 3D macOS App plane, flying source file cards, 3D progress ring, checkmark & output tray
   * - Smooth damped inertial scrubbing matching Apple keynote scroll films
   */

  const canvas = document.getElementById('scene3d');
  if (!canvas) return;
  const ctx = canvas.getContext('2d');

  const scrollTrack = document.getElementById('filmTrack');
  const chapterIndexEl = document.getElementById('chapterIndex');
  const chapterTitleEl = document.getElementById('chapterTitle');
  const chapterDescEl = document.getElementById('chapterDesc');
  const progressFillEl = document.getElementById('filmProgressFill');
  const chapterDots = [...document.querySelectorAll('.chapter-btn')];

  const CHAPTERS = [
    {
      range: [0.00, 0.20],
      num: '01',
      title: 'Weightless Optical Core',
      desc: 'A single sculpted sphere of Liquid Glass floats silently over your desktop — zero toolbars, zero clutter.'
    },
    {
      range: [0.20, 0.40],
      num: '02',
      title: 'Summon Anywhere · ⌃⌘O',
      desc: 'Press Control + Command + O over any active or full-screen app. Orbs lifts forward in Z-space right at your cursor.'
    },
    {
      range: [0.40, 0.65],
      num: '03',
      title: '3D Radial Glass Unfold',
      desc: 'Drop a single photo or a batch. Thick beveled annular slices fan outward in polar space with exact atan2 hit-testing.'
    },
    {
      range: [0.65, 0.84],
      num: '04',
      title: 'Target Lock & Convert',
      desc: 'Aim onto HEIC, JPG, PNG, TIFF, BMP, GIF, or PDF. Slices retract into the lens while a parallel TaskGroup encodes offline.'
    },
    {
      range: [0.84, 1.01],
      num: '05',
      title: 'Saved to Your Folder',
      desc: 'Converted output glides straight into your allotted folder (~/Downloads/Orbs) with collision-safe naming — never overwriting.'
    }
  ];

  const FORMATS = [
    { label: 'PNG',  available: true },
    { label: 'JPG',  available: true },
    { label: 'WEBP', available: false },
    { label: 'HEIC', available: true },
    { label: 'TIFF', available: true },
    { label: 'BMP',  available: true },
    { label: 'GIF',  available: true },
    { label: 'PDF',  available: true }
  ];

  // Utility math
  const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
  const lerp = (a, b, t) => a + (b - a) * t;
  const smoothstep = (e0, e1, x) => {
    const t = clamp((x - e0) / (e1 - e0), 0, 1);
    return t * t * (3 - 2 * t);
  };
  const easeOutCubic = x => 1 - Math.pow(1 - clamp(x), 3);

  // Camera & animation state
  let width = 1280, height = 720, dpr = 1;
  let targetScroll = 0;
  let currentScroll = 0;
  let pointerX = 0, pointerY = 0;
  let smoothPX = 0, smoothPY = 0;
  let time = 0;
  let activeChapter = -1;

  // Ambient 3D floating light motes
  const motes = Array.from({ length: 48 }, (_, i) => ({
    x: (Math.sin(i * 78.233) * 0.5) * 920,
    y: (Math.cos(i * 45.164) * 0.5) * 580,
    z: ((i * 19.7) % 520) - 260,
    r: 1.0 + (i % 4) * 0.55,
    speed: 0.35 + (i % 5) * 0.14,
    phase: i * 1.1
  }));

  function resize() {
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    width = window.innerWidth;
    height = window.innerHeight;
    canvas.width = Math.round(width * dpr);
    canvas.height = Math.round(height * dpr);
    canvas.style.width = `${width}px`;
    canvas.style.height = `${height}px`;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }
  resize();
  window.addEventListener('resize', resize);

  // Scroll reading (manual scrubbing)
  function updateTargetScroll() {
    if (!scrollTrack) return;
    const rect = scrollTrack.getBoundingClientRect();
    const total = Math.max(1, scrollTrack.offsetHeight - window.innerHeight);
    targetScroll = clamp(-rect.top / total, 0, 1);
  }
  window.addEventListener('scroll', updateTargetScroll, { passive: true });
  updateTargetScroll();

  // Interactive mouse parallax
  window.addEventListener('pointermove', e => {
    pointerX = (e.clientX / Math.max(1, width) - 0.5) * 2;
    pointerY = (e.clientY / Math.max(1, height) - 0.5) * 2;
  }, { passive: true });

  // Chapter button jump
  chapterDots.forEach((btn, idx) => {
    btn.addEventListener('click', () => {
      if (!scrollTrack) return;
      const mid = [0.06, 0.30, 0.54, 0.74, 0.94][idx];
      const total = Math.max(1, scrollTrack.offsetHeight - window.innerHeight);
      const top = scrollTrack.getBoundingClientRect().top + window.scrollY + mid * total;
      window.scrollTo({ top, behavior: 'smooth' });
    });
  });

  // 3D Transform & Perspective Projection
  function rotatePoint(p, rx, ry, rz = 0) {
    // Rotate Z
    let x = p.x, y = p.y, z = p.z;
    if (rz) {
      const cz = Math.cos(rz), sz = Math.sin(rz);
      [x, y] = [x * cz - y * sz, x * sz + y * cz];
    }
    // Rotate Y
    const cy = Math.cos(ry), sy = Math.sin(ry);
    const x1 = x * cy + z * sy;
    const z1 = -x * sy + z * cy;
    // Rotate X
    const cx = Math.cos(rx), sx = Math.sin(rx);
    const y2 = y * cx - z1 * sx;
    const z2 = y * sx + z1 * cx;
    return { x: x1, y: y2, z: z2 };
  }

  function project(p, cam) {
    const r = rotatePoint(p, cam.rx, cam.ry, cam.rz);
    const pz = r.z + cam.dist;
    const scale = cam.fov / Math.max(80, pz);
    return {
      x: cam.cx + r.x * scale,
      y: cam.cy + r.y * scale,
      z: r.z,
      s: scale
    };
  }

  function drawPoly(pts, fill, stroke, lineWidth = 1) {
    if (pts.length < 3) return;
    ctx.beginPath();
    ctx.moveTo(pts[0].x, pts[0].y);
    for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i].x, pts[i].y);
    ctx.closePath();
    if (fill) { ctx.fillStyle = fill; ctx.fill(); }
    if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = lineWidth; ctx.stroke(); }
  }

  function drawRoundedCard3D(center, w, h, rx, ry, rz, cam, opts) {
    const hw = w / 2, hh = h / 2, cr = opts.radius || 18;
    const seg = 4;
    const local = [];
    const corners = [
      { cx: hw - cr, cy: -hh + cr, a0: -Math.PI / 2, a1: 0 },
      { cx: hw - cr, cy: hh - cr,  a0: 0,            a1: Math.PI / 2 },
      { cx: -hw + cr, cy: hh - cr, a0: Math.PI / 2,  a1: Math.PI },
      { cx: -hw + cr, cy: -hh + cr,a0: Math.PI,      a1: Math.PI * 1.5 }
    ];
    for (const c of corners) {
      for (let i = 0; i <= seg; i++) {
        const a = lerp(c.a0, c.a1, i / seg);
        let p = rotatePoint({ x: c.cx + Math.cos(a) * cr, y: c.cy + Math.sin(a) * cr, z: 0 }, rx, ry, rz);
        local.push({ x: p.x + center.x, y: p.y + center.y, z: p.z + center.z });
      }
    }
    const pts = local.map(p => project(p, cam));
    ctx.save();
    ctx.globalAlpha = opts.alpha ?? 1;
    drawPoly(pts, opts.fill, opts.stroke, opts.lineWidth || 1);

    // Optional specular top glint line
    if (opts.glint) {
      const pL = project({ ...rotatePoint({ x: -hw + cr, y: -hh + 8, z: 1 }, rx, ry, rz) }, cam);
      const pR = project({ ...rotatePoint({ x: hw - cr, y: -hh + 8, z: 1 }, rx, ry, rz) }, cam);
      ctx.beginPath();
      ctx.moveTo(pL.x + center.x * 0, pL.y);
      ctx.restore();
      ctx.save();
      ctx.globalAlpha = opts.alpha ?? 1;
    }

    // Center label
    if (opts.title) {
      const cProj = project(center, cam);
      ctx.fillStyle = opts.textColor;
      ctx.font = `600 ${Math.max(9, Math.round((opts.fontSize || 14) * cProj.s))}px -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(opts.title, cProj.x, cProj.y + (opts.subtitle ? -8 * cProj.s : 0));
      if (opts.subtitle) {
        ctx.fillStyle = opts.subColor || opts.textColor;
        ctx.globalAlpha = (opts.alpha ?? 1) * 0.65;
        ctx.font = `500 ${Math.max(8, Math.round((opts.subSize || 10) * cProj.s))}px -apple-system, BlinkMacSystemFont, sans-serif`;
        ctx.fillText(opts.subtitle, cProj.x, cProj.y + 10 * cProj.s);
      }
    }
    ctx.restore();
  }

  // Draw a true extruded 3D beveled annular glass wedge
  function drawGlassWedge(sliceIdx, count, innerR, outerR, thickness, zOffset, lift, alpha, highlighted, available, cam, isDark) {
    const gap = 0.068;
    const span = (Math.PI * 2) / count;
    const a0 = -Math.PI / 2 + sliceIdx * span + gap / 2;
    const a1 = -Math.PI / 2 + (sliceIdx + 1) * span - gap / 2;
    const aMid = (a0 + a1) / 2;
    const steps = 8;

    const offX = Math.cos(aMid) * lift;
    const offY = Math.sin(aMid) * lift;
    const zFront = zOffset + thickness / 2;
    const zBack = zOffset - thickness / 2;

    const topOuter = [], topInner = [], botOuter = [], botInner = [];
    for (let i = 0; i <= steps; i++) {
      const a = lerp(a0, a1, i / steps);
      const ca = Math.cos(a), sa = Math.sin(a);
      topOuter.push(project({ x: offX + ca * outerR, y: offY + sa * outerR, z: zFront }, cam));
      topInner.push(project({ x: offX + ca * innerR, y: offY + sa * innerR, z: zFront }, cam));
      botOuter.push(project({ x: offX + ca * outerR, y: offY + sa * outerR, z: zBack }, cam));
      botInner.push(project({ x: offX + ca * innerR, y: offY + sa * innerR, z: zBack }, cam));
    }

    const backPoly = [...botOuter, ...botInner.slice().reverse()];
    const frontPoly = [...topOuter, ...topInner.slice().reverse()];

    // Side thickness colors (creates crisp optical glass slab edges!)
    const edgeFill = isDark
      ? (highlighted ? 'rgba(220,234,255,0.22)' : 'rgba(255,255,255,0.08)')
      : (highlighted ? 'rgba(255,255,255,0.78)' : 'rgba(224,232,244,0.52)');
    const rimStroke = isDark
      ? (highlighted ? 'rgba(255,255,255,0.78)' : 'rgba(255,255,255,0.24)')
      : (highlighted ? 'rgba(255,255,255,0.96)' : 'rgba(20,28,45,0.14)');

    const frontGrad = ctx.createLinearGradient(
      frontPoly[0].x, frontPoly[0].y,
      frontPoly[steps].x, frontPoly[steps].y
    );
    if (isDark) {
      if (highlighted) {
        frontGrad.addColorStop(0, 'rgba(255,255,255,0.34)');
        frontGrad.addColorStop(0.5, 'rgba(210,226,255,0.18)');
        frontGrad.addColorStop(1, 'rgba(255,255,255,0.26)');
      } else {
        frontGrad.addColorStop(0, 'rgba(255,255,255,0.15)');
        frontGrad.addColorStop(0.55, 'rgba(255,255,255,0.05)');
        frontGrad.addColorStop(1, 'rgba(200,220,255,0.10)');
      }
    } else {
      if (highlighted) {
        frontGrad.addColorStop(0, 'rgba(255,255,255,0.96)');
        frontGrad.addColorStop(0.55, 'rgba(238,244,255,0.82)');
        frontGrad.addColorStop(1, 'rgba(255,255,255,0.90)');
      } else {
        frontGrad.addColorStop(0, 'rgba(255,255,255,0.78)');
        frontGrad.addColorStop(0.55, 'rgba(240,245,252,0.52)');
        frontGrad.addColorStop(1, 'rgba(255,255,255,0.68)');
      }
    }

    ctx.save();
    ctx.globalAlpha = alpha * (available ? 1 : 0.42);

    // 1. Back face
    drawPoly(backPoly, isDark ? 'rgba(255,255,255,0.03)' : 'rgba(180,194,216,0.22)', rimStroke, 0.55);

    // 2. Curved outer wall
    for (let i = 0; i < steps; i++) {
      drawPoly([topOuter[i], topOuter[i + 1], botOuter[i + 1], botOuter[i]], edgeFill, null);
    }
    // 3. Curved inner wall
    for (let i = 0; i < steps; i++) {
      drawPoly([topInner[i], topInner[i + 1], botInner[i + 1], botInner[i]], edgeFill, null);
    }
    // 4. Flat radial end caps
    drawPoly([topOuter[0], topInner[0], botInner[0], botOuter[0]], edgeFill, rimStroke, 0.5);
    drawPoly([topOuter[steps], topInner[steps], botInner[steps], botOuter[steps]], edgeFill, rimStroke, 0.5);

    // 5. Front sculpted glass face
    if (highlighted) {
      ctx.shadowColor = isDark ? 'rgba(220,235,255,0.38)' : 'rgba(40,58,92,0.22)';
      ctx.shadowBlur = 24;
    }
    drawPoly(frontPoly, frontGrad, rimStroke, highlighted ? 1.35 : 0.85);
    ctx.shadowBlur = 0;

    // 6. Projected crisp format label
    const lblR = (innerR + outerR) / 2;
    const lblPos = project({ x: offX + Math.cos(aMid) * lblR, y: offY + Math.sin(aMid) * lblR, z: zFront + 2 }, cam);
    ctx.fillStyle = isDark
      ? (highlighted ? '#ffffff' : 'rgba(244,246,250,0.88)')
      : (highlighted ? '#0c0f16' : 'rgba(17,20,28,0.84)');
    ctx.font = `${highlighted ? 700 : 600} ${Math.max(9, Math.round(13 * lblPos.s))}px -apple-system, BlinkMacSystemFont, "SF Pro Rounded", sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(FORMATS[sliceIdx].label, lblPos.x, lblPos.y - (available ? 0 : 4 * lblPos.s));
    if (!available) {
      ctx.font = `600 ${Math.max(7, Math.round(8 * lblPos.s))}px -apple-system, sans-serif`;
      ctx.globalAlpha *= 0.65;
      ctx.fillText('N/A', lblPos.x, lblPos.y + 8 * lblPos.s);
    }

    ctx.restore();
  }

  // Sculpted 3D Liquid Glass Core Sphere
  function drawCenterGlassSphere(radius, zOffset, cam, isDark, t, progressVal, showCheck, showDrop, showThumb) {
    const c = project({ x: 0, y: 0, z: zOffset }, cam);
    const r = radius * c.s;

    // Ambient ground/back cast halo
    const halo = ctx.createRadialGradient(c.x, c.y + r * 0.25, r * 0.2, c.x, c.y + r * 0.25, r * 2.15);
    if (isDark) {
      halo.addColorStop(0, 'rgba(195,214,255,0.22)');
      halo.addColorStop(0.5, 'rgba(140,165,215,0.08)');
      halo.addColorStop(1, 'rgba(0,0,0,0)');
    } else {
      halo.addColorStop(0, 'rgba(120,145,190,0.22)');
      halo.addColorStop(0.5, 'rgba(180,196,224,0.12)');
      halo.addColorStop(1, 'rgba(255,255,255,0)');
    }
    ctx.fillStyle = halo;
    ctx.beginPath();
    ctx.arc(c.x, c.y + r * 0.25, r * 2.15, 0, Math.PI * 2);
    ctx.fill();

    // Outer optical shock/orbit ring
    ctx.save();
    ctx.beginPath();
    ctx.arc(c.x, c.y, r * 1.12, 0, Math.PI * 2);
    ctx.strokeStyle = isDark ? 'rgba(255,255,255,0.16)' : 'rgba(255,255,255,0.72)';
    ctx.lineWidth = 1;
    ctx.stroke();
    ctx.restore();

    // Main spherical glass lens fill
    ctx.save();
    ctx.shadowColor = isDark ? 'rgba(0,0,0,0.65)' : 'rgba(30,44,72,0.20)';
    ctx.shadowBlur = r * 0.55;
    ctx.shadowOffsetY = r * 0.2;

    const sph = ctx.createRadialGradient(
      c.x - r * 0.28, c.y - r * 0.34, r * 0.06,
      c.x, c.y, r * 1.04
    );
    if (isDark) {
      sph.addColorStop(0, 'rgba(255,255,255,0.34)');
      sph.addColorStop(0.32, 'rgba(195,212,240,0.14)');
      sph.addColorStop(0.76, 'rgba(32,38,52,0.36)');
      sph.addColorStop(1, 'rgba(210,226,255,0.22)');
    } else {
      sph.addColorStop(0, 'rgba(255,255,255,0.96)');
      sph.addColorStop(0.38, 'rgba(244,248,255,0.66)');
      sph.addColorStop(0.82, 'rgba(206,216,232,0.52)');
      sph.addColorStop(1, 'rgba(255,255,255,0.88)');
    }
    ctx.fillStyle = sph;
    ctx.beginPath();
    ctx.arc(c.x, c.y, r, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();

    // Chromatic Fresnel edge dispersion rim
    ctx.save();
    ctx.beginPath();
    ctx.arc(c.x, c.y, r - 0.75, 0, Math.PI * 2);
    const rim = ctx.createLinearGradient(c.x - r, c.y - r, c.x + r, c.y + r);
    rim.addColorStop(0, isDark ? 'rgba(255,255,255,0.88)' : 'rgba(255,255,255,1)');
    rim.addColorStop(0.35, isDark ? 'rgba(182,222,255,0.48)' : 'rgba(160,198,255,0.55)');
    rim.addColorStop(0.7, isDark ? 'rgba(255,255,255,0.12)' : 'rgba(20,30,50,0.12)');
    rim.addColorStop(1, isDark ? 'rgba(218,198,255,0.46)' : 'rgba(210,198,245,0.45)');
    ctx.strokeStyle = rim;
    ctx.lineWidth = 1.6;
    ctx.stroke();
    ctx.restore();

    // Curved specular caustic lens sheen (top-left sweeping softly with time)
    ctx.save();
    ctx.translate(c.x - r * 0.16 + Math.sin(t * 0.7) * 4, c.y - r * 0.42);
    ctx.rotate(-0.34);
    const caustic = ctx.createRadialGradient(0, 0, 1, 0, 0, r * 0.56);
    caustic.addColorStop(0, isDark ? 'rgba(255,255,255,0.56)' : 'rgba(255,255,255,0.96)');
    caustic.addColorStop(0.45, isDark ? 'rgba(255,255,255,0.14)' : 'rgba(255,255,255,0.38)');
    caustic.addColorStop(1, 'rgba(255,255,255,0)');
    ctx.fillStyle = caustic;
    ctx.beginPath();
    ctx.ellipse(0, 0, r * 0.56, r * 0.24, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();

    // Inner state glyphs inside the glass lens
    const ink = isDark ? 'rgba(246,248,252,0.95)' : 'rgba(15,18,26,0.90)';
    const mutedInk = isDark ? 'rgba(220,228,240,0.68)' : 'rgba(30,38,52,0.56)';

    if (showThumb > 0.05) {
      ctx.save();
      ctx.globalAlpha = showThumb;
      const tw = r * 0.78, th = r * 0.62;
      const tx = c.x - tw / 2, ty = c.y - th / 2 - r * 0.10;
      const tr = Math.max(6, r * 0.14);
      ctx.beginPath();
      ctx.roundRect(tx, ty, tw, th, tr);
      const photo = ctx.createLinearGradient(tx, ty, tx, ty + th);
      photo.addColorStop(0, '#72829c');
      photo.addColorStop(0.55, '#c9d2e2');
      photo.addColorStop(1, '#262d3a');
      ctx.fillStyle = photo;
      ctx.fill();
      ctx.clip();
      ctx.fillStyle = 'rgba(255,255,255,0.92)';
      ctx.beginPath(); ctx.arc(tx + tw * 0.72, ty + th * 0.30, th * 0.14, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#333b4c';
      ctx.beginPath(); ctx.moveTo(tx, ty + th); ctx.lineTo(tx + tw * 0.34, ty + th * 0.44); ctx.lineTo(tx + tw * 0.70, ty + th); ctx.fill();
      ctx.fillStyle = '#181d26';
      ctx.beginPath(); ctx.moveTo(tx + tw * 0.38, ty + th); ctx.lineTo(tx + tw * 0.74, ty + th * 0.50); ctx.lineTo(tx + tw, ty + th); ctx.fill();
      ctx.restore();

      ctx.save();
      ctx.globalAlpha = showThumb;
      ctx.strokeStyle = isDark ? 'rgba(255,255,255,0.52)' : 'rgba(255,255,255,0.92)';
      ctx.lineWidth = 1;
      ctx.beginPath(); ctx.roundRect(tx, ty, tw, th, tr); ctx.stroke();
      ctx.fillStyle = mutedInk;
      ctx.font = `600 ${Math.max(9, Math.round(r * 0.16))}px -apple-system, sans-serif`;
      ctx.textAlign = 'center';
      ctx.fillText('HEIC →', c.x, c.y + r * 0.44);
      ctx.restore();
    } else if (progressVal > 0 && !showCheck) {
      // Glowing spherical progress arc around the glass orb
      ctx.save();
      ctx.beginPath();
      ctx.arc(c.x, c.y, r * 0.94, 0, Math.PI * 2);
      ctx.strokeStyle = isDark ? 'rgba(255,255,255,0.16)' : 'rgba(17,20,28,0.10)';
      ctx.lineWidth = Math.max(2.5, r * 0.048);
      ctx.stroke();

      ctx.beginPath();
      ctx.arc(c.x, c.y, r * 0.94, -Math.PI / 2, -Math.PI / 2 + progressVal * Math.PI * 2);
      ctx.strokeStyle = ink;
      ctx.lineCap = 'round';
      ctx.shadowColor = isDark ? 'rgba(255,255,255,0.45)' : 'rgba(20,30,50,0.22)';
      ctx.shadowBlur = 10;
      ctx.stroke();
      ctx.shadowBlur = 0;

      ctx.fillStyle = ink;
      ctx.font = `300 ${Math.max(14, Math.round(r * 0.34))}px -apple-system, "SF Pro Rounded", sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(`${Math.round(progressVal * 100)}%`, c.x, c.y - r * 0.06);
      ctx.fillStyle = mutedInk;
      ctx.font = `600 ${Math.max(8, Math.round(r * 0.15))}px -apple-system, sans-serif`;
      ctx.fillText('HEIC', c.x, c.y + r * 0.24);
      ctx.restore();
    } else if (showCheck > 0.05) {
      ctx.save();
      ctx.globalAlpha = showCheck;
      ctx.strokeStyle = ink;
      ctx.lineWidth = Math.max(2.5, r * 0.055);
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      ctx.beginPath();
      ctx.moveTo(c.x - r * 0.26, c.y - r * 0.02);
      ctx.lineTo(c.x - r * 0.06, c.y + r * 0.18);
      ctx.lineTo(c.x + r * 0.28, c.y - r * 0.20);
      ctx.stroke();
      ctx.fillStyle = mutedInk;
      ctx.font = `600 ${Math.max(9, Math.round(r * 0.16))}px -apple-system, sans-serif`;
      ctx.textAlign = 'center';
      ctx.fillText('SAVED', c.x, c.y + r * 0.44);
      ctx.restore();
    } else if (showDrop > 0.05) {
      ctx.save();
      ctx.globalAlpha = showDrop;
      ctx.strokeStyle = ink;
      ctx.lineWidth = Math.max(1.8, r * 0.032);
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      ctx.beginPath();
      ctx.moveTo(c.x, c.y - r * 0.22);
      ctx.lineTo(c.x, c.y + r * 0.16);
      ctx.moveTo(c.x - r * 0.14, c.y + r * 0.02);
      ctx.lineTo(c.x, c.y + r * 0.16);
      ctx.lineTo(c.x + r * 0.14, c.y + r * 0.02);
      ctx.stroke();
      ctx.fillStyle = ink;
      ctx.font = `600 ${Math.max(9, Math.round(r * 0.16))}px -apple-system, sans-serif`;
      ctx.textAlign = 'center';
      ctx.fillText('DROP', c.x, c.y + r * 0.44);
      ctx.restore();
    } else {
      // Crisp sculptural aperture iris
      ctx.save();
      ctx.strokeStyle = mutedInk;
      ctx.lineWidth = Math.max(1.2, r * 0.022);
      ctx.beginPath(); ctx.arc(c.x, c.y - r * 0.06, r * 0.34, 0, Math.PI * 2); ctx.stroke();
      ctx.strokeStyle = ink;
      ctx.lineWidth = Math.max(1.6, r * 0.030);
      ctx.beginPath(); ctx.arc(c.x, c.y - r * 0.06, r * 0.16, 0, Math.PI * 2); ctx.stroke();
      ctx.fillStyle = mutedInk;
      ctx.font = `500 ${Math.max(9, Math.round(r * 0.16))}px -apple-system, "SF Pro Rounded", sans-serif`;
      ctx.textAlign = 'center';
      ctx.fillText('Orbs', c.x, c.y + r * 0.46);
      ctx.restore();
    }
  }

  function renderFrame() {
    time += 0.016;
    // Smooth inertial scrubbing (feels like scrubbing a Cinema 4D / Apple product film!)
    currentScroll = lerp(currentScroll, targetScroll, 0.085);
    smoothPX = lerp(smoothPX, pointerX, 0.07);
    smoothPY = lerp(smoothPY, pointerY, 0.07);

    const p = currentScroll;
    const isDark = document.documentElement.getAttribute('data-theme') === 'dark';

    // Clear with clean spatial backdrop
    ctx.clearRect(0, 0, width, height);

    // Chapter UI sync
    const chIdx = CHAPTERS.findIndex(ch => p >= ch.range[0] && p < ch.range[1]);
    const idx = chIdx === -1 ? CHAPTERS.length - 1 : chIdx;
    if (idx !== activeChapter) {
      activeChapter = idx;
      const ch = CHAPTERS[idx];
      if (chapterIndexEl) chapterIndexEl.textContent = ch.num;
      if (chapterTitleEl) chapterTitleEl.textContent = ch.title;
      if (chapterDescEl) chapterDescEl.textContent = ch.desc;
      chapterDots.forEach((b, i) => b.classList.toggle('active', i === idx));
    }
    if (progressFillEl) progressFillEl.style.width = `${(p * 100).toFixed(1)}%`;

    // Continuous 3D Camera Orbit driven by manual scroll + pointer parallax
    const camYaw = lerp(-0.18, 0.46, smoothstep(0.14, 0.56, p))
                 - 0.62 * smoothstep(0.60, 0.88, p)
                 + 0.16 * smoothstep(0.88, 1.0, p)
                 + smoothPX * 0.18;
    const camPitch = lerp(0.12, -0.34, smoothstep(0.32, 0.62, p))
                   + 0.24 * smoothstep(0.68, 0.96, p)
                   - smoothPY * 0.14;
    const camDist = lerp(690, 580, smoothstep(0.34, 0.58, p))
                  + 110 * smoothstep(0.80, 1.0, p);

    const cam = {
      rx: camPitch,
      ry: camYaw,
      rz: Math.sin(time * 0.32) * 0.018,
      dist: camDist,
      fov: Math.min(width, height) * 0.92,
      cx: width * (width > 900 ? 0.56 : 0.5),
      cy: height * 0.50
    };

    // 1. Subtle 3D floating light motes
    ctx.save();
    for (const m of motes) {
      const mp = project({
        x: m.x,
        y: m.y + Math.sin(time * m.speed + m.phase) * 18,
        z: m.z
      }, cam);
      if (mp.s <= 0) continue;
      ctx.fillStyle = isDark
        ? `rgba(220,234,255,${clamp(0.14 * mp.s, 0.04, 0.24)})`
        : `rgba(255,255,255,${clamp(0.62 * mp.s, 0.18, 0.82)})`;
      ctx.beginPath();
      ctx.arc(mp.x, mp.y, m.r * mp.s, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();

    // 2. Recessed 3D macOS App Glass Window plane (Chapter 2 shows Orbit floating above ANY app!)
    const appAlpha = smoothstep(0.14, 0.28, p) * (1 - smoothstep(0.56, 0.72, p));
    if (appAlpha > 0.01) {
      drawRoundedCard3D(
        { x: -18, y: 8, z: lerp(-40, -145, smoothstep(0.18, 0.42, p)) },
        490, 310, 0.04, 0, 0, cam,
        {
          radius: 26,
          alpha: appAlpha * 0.72,
          fill: isDark ? 'rgba(255,255,255,0.035)' : 'rgba(255,255,255,0.34)',
          stroke: isDark ? 'rgba(255,255,255,0.16)' : 'rgba(20,30,50,0.10)',
          title: 'Active macOS App · Full-Screen Space',
          subtitle: '⌃⌘O summons Orbit above everything',
          textColor: isDark ? 'rgba(255,255,255,0.34)' : 'rgba(17,20,28,0.28)',
          fontSize: 13
        }
      );
    }

    // 3. Flying source glass file cards (Chapter 2 → 3)
    const fileFlyIn = smoothstep(0.22, 0.42, p) * (1 - smoothstep(0.46, 0.56, p));
    if (fileFlyIn > 0.01) {
      const fDist = lerp(240, 28, easeOutCubic(smoothstep(0.24, 0.44, p)));
      drawRoundedCard3D(
        { x: -fDist * 0.85, y: -fDist * 0.45, z: 70 },
        118, 86, 0.08, 0.22, -0.14, cam,
        {
          radius: 16,
          alpha: fileFlyIn,
          fill: isDark ? 'rgba(255,255,255,0.14)' : 'rgba(255,255,255,0.82)',
          stroke: isDark ? 'rgba(255,255,255,0.42)' : 'rgba(255,255,255,0.96)',
          title: 'photo.png',
          subtitle: '4.2 MB · P3',
          textColor: isDark ? '#fff' : '#11141c',
          fontSize: 12
        }
      );
      drawRoundedCard3D(
        { x: fDist * 0.72, y: -fDist * 0.52, z: 54 },
        104, 76, -0.06, -0.24, 0.12, cam,
        {
          radius: 14,
          alpha: fileFlyIn * 0.84,
          fill: isDark ? 'rgba(255,255,255,0.10)' : 'rgba(255,255,255,0.68)',
          stroke: isDark ? 'rgba(255,255,255,0.32)' : 'rgba(255,255,255,0.90)',
          title: 'raw_02.tiff',
          subtitle: '18.4 MB',
          textColor: isDark ? '#fff' : '#11141c',
          fontSize: 11
        }
      );
    }

    // 4. Radial 3D Glass Annular Wedges (Unfold in Chapter 3, Lock HEIC in Ch 4, Retract)
    const wheelExpand = smoothstep(0.36, 0.52, p) * (1 - smoothstep(0.68, 0.80, p));
    const heicLock = smoothstep(0.54, 0.66, p) * (1 - smoothstep(0.74, 0.82, p));

    if (wheelExpand > 0.01) {
      const innerR = lerp(52, 86, easeOutCubic(wheelExpand));
      const outerR = lerp(74, 174, easeOutCubic(wheelExpand));
      const thickness = 18 * wheelExpand;

      // Sort slices back-to-front by real rotated Z coordinate (true 3D occlusion!)
      const order = FORMATS.map((f, i) => {
        const a = -Math.PI / 2 + ((i + 0.5) / FORMATS.length) * Math.PI * 2;
        const midPt = rotatePoint({ x: Math.cos(a) * 128, y: Math.sin(a) * 128, z: 0 }, cam.rx, cam.ry, cam.rz);
        return { i, z: midPt.z };
      }).sort((a, b) => a.z - b.z);

      for (const item of order) {
        const isHeic = (item.i === 3);
        const lift = isHeic ? 16 * heicLock : 0;
        const zOff = (isHeic ? 34 * heicLock : 0) + (item.i % 2 === 0 ? 4 : -4) * wheelExpand;
        drawGlassWedge(
          item.i,
          FORMATS.length,
          innerR,
          outerR,
          thickness,
          zOff,
          lift,
          wheelExpand,
          isHeic && heicLock > 0.1,
          FORMATS[item.i].available,
          cam,
          isDark
        );
      }
    }

    // 5. Center Sculpted 3D Liquid Glass Orb Sphere
    const orbZ = lerp(0, 32, smoothstep(0.18, 0.38, p)) - 12 * smoothstep(0.84, 1.0, p);
    const orbFloatY = Math.sin(time * 1.4) * 5;
    const orbShowDrop = smoothstep(0.22, 0.34, p) * (1 - smoothstep(0.40, 0.46, p));
    const orbShowThumb = smoothstep(0.44, 0.54, p) * (1 - smoothstep(0.64, 0.70, p));
    const convertProg = p >= 0.66 && p < 0.86 ? smoothstep(0.66, 0.84, p) : 0;
    const showCheck = smoothstep(0.83, 0.90, p);

    ctx.save();
    ctx.translate(0, orbFloatY);
    drawCenterGlassSphere(68, orbZ, cam, isDark, time, convertProg, showCheck, orbShowDrop, orbShowThumb);
    ctx.restore();

    // 6. Allotted Output Glass Folder Tray + Ejected Converted File (Chapter 5)
    const outAlpha = smoothstep(0.82, 0.93, p);
    if (outAlpha > 0.01) {
      const trayZ = lerp(120, 42, easeOutCubic(outAlpha));
      drawRoundedCard3D(
        { x: 0, y: 128, z: trayZ },
        244, 68, -0.18, 0, 0, cam,
        {
          radius: 20,
          alpha: outAlpha,
          fill: isDark ? 'rgba(255,255,255,0.14)' : 'rgba(255,255,255,0.84)',
          stroke: isDark ? 'rgba(255,255,255,0.48)' : 'rgba(255,255,255,0.98)',
          title: '~/Downloads / Orbs',
          subtitle: 'photo.heic saved · collision-safe',
          textColor: isDark ? '#fff' : '#10141c',
          fontSize: 13
        }
      );
    }

    requestAnimationFrame(renderFrame);
  }

  requestAnimationFrame(renderFrame);
})();
