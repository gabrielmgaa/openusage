
// ---------- Baturité em pixel art: a serra, o Mosteiro, a Matriz e a cidade, num só cenário ----------
// Tudo que muda (hora, estação, data, IA, queimada) acontece dentro da paisagem, não numa camada por cima.

// Cores de base, à luz do meio-dia; a luz da hora multiplica cada uma.
const BASE = {
  far: '#7d9a8f', g1: '#1f4d2c', g2: '#2f6b3a', g3: '#4f8f45', g4: '#7cb35a',
  d1: '#5e5345', d2: '#8a7a62', d3: '#ad9a78', d4: '#c9b48c',
  rock: '#8c8c86', rockL: '#b9b8ae', water: '#e9f3f6',
  roof1: '#a9472c', roof2: '#c8643c', roof3: '#e08a58', wall: '#efe6d6', wallP: '#e9a7a0', wallY: '#efcf6a', street: '#b9ad9c', plaza: '#d8d0bf', grass: '#5f9a48',
  churchY: '#f0bf33', churchYd: '#c8941f', churchW: '#fbf5e6', glass: '#4a3a30',
  stone: '#b39674', stoneD: '#8c7357', blue: '#5b9fd6', roofM: '#9a4b35', palm: '#4c7a3a', trunk: '#8f8a7c',
  coral: '#e2786a', coralD: '#b85a50', loco: '#22252b', locoR: '#a33a2e',
  charred: '#2a2421', ash: '#6f6a66', burnt: '#4a3c33',
};
// Luz por hora: multiplicador de cor e cor do céu (topo, horizonte).
const LIGHT_KEYS = [
  [0, [0.3, 0.35, 0.58], '#0b1330', '#22305a'], [5, [0.34, 0.37, 0.6], '#111a3c', '#3a3a68'],
  [6.3, [0.95, 0.78, 0.74], '#6d7fb8', '#f6c09a'], [8.5, [1.02, 0.97, 0.9], '#6aaee0', '#dceff3'],
  [15.5, [1.02, 0.99, 0.94], '#5ea6dc', '#e3efe8'], [17.6, [1.1, 0.84, 0.62], '#e88f5c', '#fcd9a0'],
  [18.9, [0.74, 0.56, 0.7], '#463a78', '#e1806c'], [20.3, [0.32, 0.36, 0.6], '#101838', '#2c2f5c'], [24, [0.3, 0.35, 0.58], '#0b1330', '#22305a'],
];
function lightAt(hour) {
  for (let i = 0; i < LIGHT_KEYS.length - 1; i++) {
    const a = LIGHT_KEYS[i]; const b = LIGHT_KEYS[i + 1];
    if (hour >= a[0] && hour <= b[0]) { const k = smooth((hour - a[0]) / (b[0] - a[0])); return { mul: mixC(a[1], b[1], k), top: mixC(hexC(a[2]), hexC(b[2]), k), hor: mixC(hexC(a[3]), hexC(b[3]), k) }; }
  }
  return { mul: LIGHT_KEYS[0][1], top: hexC(LIGHT_KEYS[0][2]), hor: hexC(LIGHT_KEYS[0][3]) };
}

// Geometria do lugar (em pontos lógicos de 372×540).
const RIDGE = (x) => 100 - 24 * Math.exp(-(((x - 255) / 115) ** 2)) - 16 * Math.exp(-(((x - 80) / 70) ** 2)) - (vnoise(x / 14, 3) - 0.5) * 6;
const FAR_RIDGE = (x) => 86 - 10 * Math.sin(x / 60 + 1) - (vnoise(x / 20, 9) - 0.5) * 5;
const SERRA_BASE = 178;
const DRY_LINE = (x) => 146 + Math.sin(x / 40) * 6;
const CROWNS = (() => { const r = rng(12); const out = []; for (let i = 0; i < 900; i++) { const x = r() * 380 - 4; const top = RIDGE(x) + 3; const y = top + r() * (SERRA_BASE - top); out.push({ x, y, s: 3.2 + r() * 4.2, c: r(), p: r() }); } return out.sort((a, b) => a.y - b.y); })();
const SLOPE_HOUSES = (() => { const r = rng(21); return Array.from({ length: 30 }, () => { const x = 8 + r() * 356; return { x, y: 158 + r() * 18, w: 6 + r() * 4, c: Math.floor(r() * 4), lit: r() }; }); })();
const ROOFS = (() => { const r = rng(33); const out = []; for (let row = 0; row < 11; row++) { const y = 176 + row * row * 0.9 + row * 8; const hgt = 5 + row * 0.9; let x = -8 + r() * 6; while (x < 380) { const w = 9 + r() * 12 + row; out.push({ x, y, w, h: hgt, c: Math.floor(r() * 3), lit: r(), street: r() < 0.12 }); x += w + (r() < 0.2 ? 6 + row : 1.5); } } return out; })();
const PALMS = [[34, 112, 30], [52, 108, 34], [122, 114, 28], [140, 110, 32], [158, 115, 26]];
const MATRIZ = { x0: 196, x1: 286, top: 150, tower: 22, towerTop: 118, dome: 96, base: 246 };
const BURN = { cx: 118, cy: 176 };
// Borda irregular da área queimada: o raio varia com o ângulo, como fogo de verdade.
const burnRadius = (a, R) => R * (0.72 + 0.55 * vnoise(a * 2.2 + 4, 1.7));

function makeBaturite(style) {
  const ukiyo = style === 'ukiyo';
  let pal = new Map();
  let L = lightAt(12);
  const reg = (c) => { const k = c.map(Math.round).join(','); if (!pal.has(k)) pal.set(k, c.map(Math.round)); return c; };
  const lit = (name, extra = 1) => reg(hexC(BASE[name]).map((v, i) => clamp(v * L.mul[i] * extra, 0, 255)));
  const C = (c, a = 1) => css(c, a);
  const rect = (ctx, x, y, w, h, c) => { ctx.fillStyle = C(c); ctx.fillRect(x, y, w, h); };
  const ink = ukiyo ? reg([40, 36, 46]) : null;
  const outline = (ctx, w = 0.9) => { if (!ink) return; ctx.lineWidth = w; ctx.strokeStyle = C(ink); ctx.stroke(); };

  function sky(ctx, w, S, night, haze) {
    let top = L.top; let hor = L.hor;
    if (S.season === 'chuva' && night < 0.6) { top = mixC(top, [150, 158, 168], 0.45); hor = mixC(hor, [205, 208, 210], 0.35); }
    if (S.burn > 0) { top = mixC(top, [120, 70, 60], S.burn * 0.35); hor = mixC(hor, [232, 128, 70], S.burn * 0.55); }
    if (S.ash > 0.5) { top = mixC(top, [110, 108, 112], 0.6); hor = mixC(hor, [160, 156, 150], 0.6); }
    if (ukiyo) {
      const paper = reg(mixC([239, 226, 198], hor, 0.35)); const prussian = reg(mixC([31, 59, 115], top, 0.35));
      rect(ctx, 0, 0, w, 150, paper);
      for (let i = 0; i < 6; i++) rect(ctx, 0, i * 9, w, 9, reg(mixC(prussian, paper, i / 6)));
      if (night > 0.3) rect(ctx, 0, 0, w, 150, reg(mixC(prussian, [14, 22, 50], 0.4)));
    } else {
      for (let i = 0; i < 8; i++) rect(ctx, 0, i * 12, w, 13, reg(mixC(top, hor, i / 7)));
      rect(ctx, 0, 96, w, 90, reg(hor));
    }
    reg(top); reg(hor);
  }

  function celestial(ctx, w, S, t, night) {
    const r = rng(4);
    if (night > 0.2) for (let i = 0; i < 40; i++) { const x = r() * w; const y = r() * 70; if (Math.sin(t * (0.6 + r()) + i) > -0.2) rect(ctx, x, y, 1.4, 1.4, reg([245, 240, 220])); }
    const k = night > 0.5 ? moonArc(S.hour) : sunArc(S.hour);
    if (k < -0.05 || k > 1.05) return;
    const x = w * (0.12 + 0.76 * k); const y = 92 - Math.sin(PI * clamp(k, 0, 1)) * 66;
    if (S.season === 'chuva' && night < 0.5 && !ukiyo) { disc(ctx, x, y, 14, C(reg(mixC(L.hor, [255, 250, 235], 0.4)))); return; }
    const c = night > 0.5 ? reg([244, 238, 214]) : ukiyo ? reg([206, 58, 44]) : reg(mixC([255, 246, 214], [255, 190, 120], clamp(1 - Math.sin(PI * k) * 1.8, 0, 1)));
    if (!ukiyo) disc(ctx, x, y, 24, C(reg(mixC(L.hor, c, 0.35))));
    disc(ctx, x, y, 13, C(c));
    if (night > 0.5) disc(ctx, x + 5, y - 3, 11, C(reg(L.top)));
  }

  function clouds(ctx, w, S, t, night) {
    const n = S.season === 'chuva' ? 5 : 2; const base = S.season === 'chuva' ? [150, 154, 160] : [250, 250, 248];
    const c1 = reg(mixC(hexC('#ffffff'), L.hor, 0.2).map((v, i) => v * Math.min(1, L.mul[i]))); const c2 = reg(mixC(base, L.top, 0.35).map((v, i) => v * Math.min(1, L.mul[i])));
    for (let i = 0; i < n; i++) {
      const len = 90 + (i * 37) % 70; const x = ((i * 97 + t * (2 + i * 0.6)) % (w + len + 40)) - len - 20; const y = 16 + (i * 23) % 40;
      ctx.beginPath(); ctx.roundRect(x, y, len, 9, 5); ctx.roundRect(x + len * 0.2, y - 7, len * 0.5, 10, 5); ctx.fillStyle = C(i % 2 ? c2 : c1); ctx.fill(); outline(ctx, 0.8);
    }
  }

  function serra(ctx, w, S, t) {
    ctx.beginPath(); ctx.moveTo(0, 200); for (let x = 0; x <= w; x += 3) ctx.lineTo(x, FAR_RIDGE(x)); ctx.lineTo(w, 200); ctx.closePath(); ctx.fillStyle = C(reg(mixC(lit('far'), L.hor, 0.35))); ctx.fill();
    ctx.beginPath(); ctx.moveTo(0, 200); for (let x = 0; x <= w; x += 2) ctx.lineTo(x, RIDGE(x)); ctx.lineTo(w, 200); ctx.closePath(); ctx.fillStyle = C(lit('g1')); ctx.fill(); outline(ctx, 1.1);
    const dry = S.season === 'seca';
    const burnR = S.burnR; const burnRy = burnR * 0.42;
    const inBurn = (x, y) => { if (burnR <= 0) return false; const a = Math.atan2((y - BURN.cy) / 0.42, x - BURN.cx); const rr = burnRadius((a + TAU) % TAU, burnR); return ((x - BURN.cx) / rr) ** 2 + ((y - BURN.cy) / (rr * 0.42)) ** 2 < 1; };
    for (const c of CROWNS) {
      const lower = c.y > DRY_LINE(c.x);
      let col;
      if (inBurn(c.x, c.y)) col = c.c < 0.6 ? lit('charred') : lit('burnt');
      else if (dry && lower) col = lit(['d1', 'd2', 'd3', 'd4'][Math.floor(c.c * 4)]);
      else col = lit(['g1', 'g2', 'g3', 'g4'][Math.min(3, Math.floor(c.c * 3.3))]);
      disc(ctx, c.x, c.y, c.s, C(col));
      if (!inBurn(c.x, c.y) && c.p > 0.6 && L.mul[0] > 0.7) disc(ctx, c.x - c.s * 0.3, c.y - c.s * 0.35, c.s * 0.45, C(dry && lower ? lit('d4') : lit('g4', 1.08)));
    }
    // Cachoeira na encosta direita: pedra clara e um fio de água que brilha.
    ctx.beginPath(); ctx.moveTo(330, 120); ctx.lineTo(346, 116); ctx.lineTo(352, 152); ctx.lineTo(326, 156); ctx.closePath(); ctx.fillStyle = C(lit('rock')); ctx.fill(); outline(ctx, 0.8);
    rect(ctx, 333, 124, 9, 28, lit('rockL'));
    for (let y = 118; y < 154; y += 3) rect(ctx, 337 + Math.round(Math.sin(y * 0.7 + t * 6) * 1.2), y, 2.4, 2.4, lit('water'));
  }

  function mosteiro(ctx, S, night) {
    const x = 32; const y = 120; const w = 92; const h = 26;
    rect(ctx, x - 6, y + 4, 14, h - 4, lit('churchY', 0.92));
    rect(ctx, x, y, w, h, lit('stone')); rect(ctx, x, y - 3, w, 3, lit('roofM'));
    if (ink) { ctx.strokeStyle = C(ink); ctx.lineWidth = 0.8; ctx.strokeRect(x, y - 3, w, h + 3); }
    for (let row = 0; row < 3; row++) for (let col = 0; col < 13; col++) {
      const wx = x + 3 + col * 7; const wy = y + 3 + row * 7;
      const glow = night > 0.5 && ((row * 13 + col) * 7919) % 10 < 4;
      rect(ctx, wx, wy, 3, 4, glow ? reg([255, 214, 120]) : lit('blue'));
    }
    for (const [px, ty, hh] of PALMS) {
      rect(ctx, px, ty, 1.6, hh + 18, lit('trunk'));
      ctx.fillStyle = C(lit('palm'));
      for (let a = 0; a < 7; a++) { const ang = PI + (a / 6) * PI; ctx.beginPath(); ctx.ellipse(px + Math.cos(ang) * 6, ty + Math.sin(ang) * 3 + 1, 7, 1.8, ang, 0, TAU); ctx.fill(); }
    }
  }

  function chapel(ctx, night) {
    const x = 176; const y = RIDGE(176) - 1;
    rect(ctx, x - 4, y - 7, 8, 8, lit('churchW')); rect(ctx, x - 1, y - 13, 2, 7, lit('churchW')); rect(ctx, x - 3, y - 11, 6, 1.6, lit('churchW'));
    if (night > 0.5) rect(ctx, x - 1, y - 5, 2, 3, reg([255, 220, 140]));
  }

  function slopeHouses(ctx, night) {
    const walls = ['wall', 'wallP', 'wallY', 'wall'];
    for (const hs of SLOPE_HOUSES) {
      rect(ctx, hs.x, hs.y, hs.w, 4.5, lit(walls[hs.c])); rect(ctx, hs.x - 1, hs.y - 2.4, hs.w + 2, 2.6, lit('roof2'));
      if (night > 0.5 && hs.lit > 0.35) rect(ctx, hs.x + 2, hs.y + 1.4, 2, 2, reg([255, 210, 120]));
    }
  }

  function town(ctx, w, night) {
    rect(ctx, 0, 172, w, 140, lit('street'));
    for (const rf of ROOFS) {
      if (rf.street) continue;
      const tone = ['roof1', 'roof2', 'roof3'][rf.c];
      rect(ctx, rf.x, rf.y, rf.w, rf.h, lit(tone)); rect(ctx, rf.x, rf.y, rf.w, Math.max(1.4, rf.h * 0.3), lit(rf.c === 2 ? 'roof3' : 'roof2', 1.1));
      if (ink && rf.w > 10) { ctx.strokeStyle = C(ink, 1); ctx.lineWidth = 0.6; ctx.strokeRect(rf.x, rf.y, rf.w, rf.h); }
      if (night > 0.5 && rf.lit > 0.55) rect(ctx, rf.x + rf.w * 0.4, rf.y + rf.h * 0.6, 2, 2, reg([255, 206, 110]));
    }
  }

  function matriz(ctx, S, night, t) {
    const M = MATRIZ; const lightOn = night > 0.5;
    const spot = lightOn ? mixC([255, 226, 160], S.accent, 0.35) : null;
    const yel = lightOn ? reg(mixC(hexC(BASE.churchY), spot, 0.35).map((v) => v * 0.92)) : lit('churchY');
    const wht = lightOn ? reg(mixC(hexC(BASE.churchW), spot, 0.3)) : lit('churchW');
    const sh = lightOn ? reg(mixC(yel, [60, 40, 30], 0.3)) : lit('churchYd');
    rect(ctx, M.x0, M.top, M.x1 - M.x0, M.base - M.top, yel);
    [M.x0, M.x1 - M.tower].forEach((tx) => {
      rect(ctx, tx, M.towerTop, M.tower, M.base - M.towerTop, yel);
      rect(ctx, tx, M.towerTop, 2.4, M.base - M.towerTop, wht); rect(ctx, tx + M.tower - 2.4, M.towerTop, 2.4, M.base - M.towerTop, wht);
      rect(ctx, tx - 1, M.towerTop - 2, M.tower + 2, 3, wht); rect(ctx, tx - 1, 168, M.tower + 2, 2.4, wht);
      rect(ctx, tx + 7, M.towerTop + 7, 8, 12, lightOn ? reg([255, 214, 130]) : lit('glass'));
      ctx.beginPath(); ctx.moveTo(tx + 1, M.towerTop - 2); ctx.quadraticCurveTo(tx + 2, M.dome + 10, tx + M.tower / 2, M.dome); ctx.quadraticCurveTo(tx + M.tower - 2, M.dome + 10, tx + M.tower - 1, M.towerTop - 2); ctx.closePath(); ctx.fillStyle = C(yel); ctx.fill(); outline(ctx);
      rect(ctx, tx + M.tower / 2 - 0.8, M.dome - 7, 1.6, 7, wht);
      ctx.beginPath(); ctx.rect(tx, M.towerTop, M.tower, M.base - M.towerTop); outline(ctx);
    });
    ctx.beginPath(); ctx.moveTo(M.x0 + M.tower, M.top); ctx.quadraticCurveTo(M.x0 + M.tower + 6, M.top - 14, (M.x0 + M.x1) / 2, M.top - 18); ctx.quadraticCurveTo(M.x1 - M.tower - 6, M.top - 14, M.x1 - M.tower, M.top); ctx.closePath(); ctx.fillStyle = C(wht); ctx.fill(); outline(ctx);
    rect(ctx, (M.x0 + M.x1) / 2 - 0.9, M.top - 28, 1.8, 10, wht); rect(ctx, (M.x0 + M.x1) / 2 - 3.5, M.top - 25, 7, 1.6, wht);
    rect(ctx, M.x0 + M.tower, 176, M.x1 - M.x0 - 2 * M.tower, 2.4, wht);
    for (let i = 0; i < 3; i++) { const wx = M.x0 + M.tower + 7 + i * 13; ctx.beginPath(); ctx.roundRect(wx, 184, 8, 14, [4, 4, 0, 0]); ctx.fillStyle = C(lightOn ? reg([255, 214, 130]) : lit('glass')); ctx.fill(); }
    disc(ctx, M.x1 - M.tower / 2, 156, 3.4, C(wht));
    rect(ctx, M.x0 + M.tower + 2, 212, M.x1 - M.x0 - 2 * M.tower - 4, 2, sh);
    ctx.beginPath(); ctx.rect(M.x0, M.towerTop, M.x1 - M.x0, M.base - M.towerTop); outline(ctx, 1);
    reg(spot || [0, 0, 0]);
  }

  function plaza(ctx, w, S, t, night) {
    rect(ctx, 150, 246, 210, 40, lit('plaza'));
    rect(ctx, 150, 286, 222, 24, lit('street'));
    ctx.beginPath(); ctx.moveTo(150, 310); ctx.lineTo(200, 310); ctx.lineTo(120, 540); ctx.lineTo(40, 540); ctx.closePath(); ctx.fillStyle = C(lit('street')); ctx.fill();
    rect(ctx, 236, 254, 6, 14, lit('churchW')); rect(ctx, 238.2, 246, 1.6, 9, lit('churchW'));
    rect(ctx, 320, 236, 1.4, 22, lit('trunk')); rect(ctx, 321.4, 236, 8, 5, reg(S.accent));
    const carX = 186 - ((t * 6) % 140); const carY = 310 + (186 - carX) * 2.9;
    rect(ctx, carX, carY, 8, 5, reg([196, 40, 40]));
    // Estação e a locomotiva preta, no canto de baixo.
    rect(ctx, 250, 330, 96, 46, lit('coral')); rect(ctx, 250, 326, 96, 5, lit('coralD'));
    for (let i = 0; i < 5; i++) { ctx.beginPath(); ctx.roundRect(256 + i * 18, 344, 10, 22, [5, 5, 0, 0]); ctx.fillStyle = C(night > 0.5 ? reg([255, 214, 130]) : lit('churchW')); ctx.fill(); }
    rect(ctx, 176, 368, 62, 10, lit('rock')); rect(ctx, 180, 350, 46, 18, lit('loco')); rect(ctx, 214, 338, 7, 14, lit('loco')); rect(ctx, 180, 362, 46, 3, lit('locoR'));
    ctx.fillStyle = C(lit('palm')); for (let a = 0; a < 9; a++) { const ang = PI * 0.9 + (a / 8) * PI * 1.2; ctx.beginPath(); ctx.ellipse(352 + Math.cos(ang) * 16, 430 + Math.sin(ang) * 8, 18, 3.5, ang, 0, TAU); ctx.fill(); }
    rect(ctx, 351, 430, 3, 110, lit('trunk'));
  }

  // Datas que viram parte do lugar.
  function festivities(ctx, w, S, t, night) {
    if (S.day === 'saojoao') {
      const colors = [[230, 57, 70], [255, 200, 40], [40, 160, 220], [60, 180, 90], [240, 120, 40]].map(reg);
      for (let line = 0; line < 3; line++) { const y0 = 222 + line * 14; for (let i = 0; i < 26; i++) { const x = 150 + i * 8.5; const y = y0 + Math.sin((i / 25) * PI) * 6 + Math.sin(t * 2 + i + line) * 0.6; ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + 6, y); ctx.lineTo(x + 3, y + 5); ctx.closePath(); ctx.fillStyle = C(colors[(i + line) % 5]); ctx.fill(); } }
      const f = Math.floor(t * 8) % 3; rect(ctx, 300, 270, 10, 3, lit('burnt')); [[255, 200, 60], [255, 130, 40], [220, 60, 30]].map(reg).forEach((c, i) => { ctx.beginPath(); ctx.moveTo(301 + i, 270); ctx.lineTo(305 + (f - 1), 258 + i * 3); ctx.lineTo(309 - i, 270); ctx.fillStyle = C(c); ctx.fill(); });
      for (let b = 0; b < 3; b++) { const by = 150 - ((t * 5 + b * 40) % 150); const bx = 60 + b * 110 + Math.sin(t + b) * 6; rect(ctx, bx, by, 5, 7, reg([255, 150, 60])); rect(ctx, bx + 1.5, by + 7, 2, 2, reg([255, 230, 120])); }
    }
    if (S.day === 'natal') {
      const M = MATRIZ; const pts = []; for (let y = M.towerTop; y < M.base; y += 6) { pts.push([M.x0 - 1, y], [M.x1, y]); } for (let x = M.x0; x < M.x1; x += 6) pts.push([x, M.top - 2]);
      const cs = [[255, 70, 70], [80, 220, 120], [255, 220, 90], [90, 160, 255]].map(reg);
      pts.forEach(([x, y], i) => { if ((i + Math.floor(t * 2)) % 3) rect(ctx, x, y, 1.8, 1.8, cs[i % 4]); });
      const sx = 255; const sy = RIDGE(255) - 10; const s = 6 + Math.sin(t * 3) * 0.6; ctx.beginPath(); for (let i = 0; i < 10; i++) { const a = -PI / 2 + i * PI / 5; const r = i % 2 ? s * 0.45 : s; ctx.lineTo(sx + Math.cos(a) * r, sy + Math.sin(a) * r); } ctx.closePath(); ctx.fillStyle = C(reg([255, 226, 110])); ctx.fill();
    }
    if (S.day === 'sexta' && night > 0.3) {
      const cs = [[255, 214, 130], [255, 180, 90]].map(reg);
      for (let line = 0; line < 2; line++) for (let i = 0; i < 24; i++) { const x = 152 + i * 9; const y = 228 + line * 16 + Math.sin((i / 23) * PI) * 5; if ((i + Math.floor(t * 3)) % 4) rect(ctx, x, y, 1.8, 1.8, cs[(i + line) % 2]); }
    }
  }

  // Neblina da manhã: faixas brancas atravessando a serra (no estilo gravura, faixas de bordas redondas).
  function mist(ctx, w, S, t) {
    const morning = clamp(1 - Math.abs(S.hour - 7) / 2.2, 0, 1) * (S.season === 'chuva' ? 1 : 0.6);
    if (morning <= 0.05 && S.season !== 'chuva') return;
    const amount = Math.max(morning, S.season === 'chuva' ? 0.35 : 0);
    const c = reg(mixC([244, 244, 240], L.hor, 0.25).map((v, i) => v * Math.min(1, L.mul[i] + 0.15)));
    [[84, 40, 180], [116, 210, 160], [142, 20, 120]].forEach(([y, x0, len], i) => {
      const x = ((x0 + t * (3 + i)) % (w + len + 40)) - len - 20;
      ctx.globalAlpha = Math.min(1, amount * 1.2); ctx.beginPath(); ctx.roundRect(x, y, len, ukiyo ? 10 : 7, 5); ctx.fillStyle = C(c); ctx.fill(); outline(ctx, 0.6); ctx.globalAlpha = 1;
    });
  }

  // Queimada: a encosta seca pega fogo de verdade; a mata vira carvão, o fogo corre na borda e a fumaça vai com o vento.
  function wildfire(ctx, w, S, t) {
    const R = S.burnR; if (R <= 0) return;
    const Ry = R * 0.42; const flames = S.heat;
    const front = [];
    for (let a = PI * 1.02; a < TAU * 0.99; a += 0.07) { const rr = burnRadius(a, R); const x = BURN.cx + Math.cos(a) * rr; const y = BURN.cy + Math.sin(a) * rr * 0.42; if (y > RIDGE(x) + 3 && y < SERRA_BASE && x > -4 && x < w + 4) front.push([x, y, a]); }
    const smokeC = reg(S.ash > 0.5 ? [120, 118, 120] : [70, 58, 60]); const smokeL = reg(mixC(smokeC, L.hor, 0.45));
    front.forEach(([x, y], i) => { if (i % 3) return; for (let k = 0; k < 6; k++) { const ph = ((t * 0.12 + k / 6 + i * 0.07) % 1); const sx = x + ph * 70 + Math.sin(t + k + i) * 4; const sy = y - ph * 110; const r = 4 + ph * 16; ctx.globalAlpha = (1 - ph) * (0.35 + flames * 0.4) * (S.ash > 0.5 ? 0.6 : 1); disc(ctx, sx, sy, r, C(ph > 0.5 ? smokeL : smokeC)); } ctx.globalAlpha = 1; });
    if (flames <= 0.01) return;
    const fc = [[150, 30, 24], [226, 82, 30], [255, 170, 50], [255, 236, 150]].map(reg);
    front.forEach((f, i) => { f[1] += (vnoise(f[2] * 9, 3.3) - 0.5) * 16; });
    front.forEach(([x, y, ang], i) => {
      const alive = vnoise(ang * 5 + 11, t * 0.25);
      if (alive < 0.5 - flames * 0.3) return;
      const hgt = (4 + flames * 18) * (0.45 + 0.55 * vnoise(i * 1.3, t * 2.2)) * (0.6 + alive * 0.6);
      fc.forEach((c, layer) => { const hh = hgt * (1 - layer * 0.24); const ww = (4 + flames * 3) * (1 - layer * 0.2); const sway = Math.sin(t * 5 + i + layer) * 1.4;
        ctx.beginPath(); ctx.moveTo(x - ww, y + 1); ctx.quadraticCurveTo(x - ww * 0.6, y - hh * 0.6, x + sway, y - hh); ctx.quadraticCurveTo(x + ww * 0.6, y - hh * 0.6, x + ww, y + 1); ctx.closePath(); ctx.fillStyle = C(c); ctx.fill(); if (layer === 0) outline(ctx, 0.7); });
    });
    const r = rng(8); for (let i = 0; i < Math.round(30 * flames); i++) { const f = front[Math.floor(r() * front.length)]; if (!f) break; const ph = (t * (0.3 + r() * 0.3) + r()) % 1; rect(ctx, f[0] + ph * 30 + Math.sin(t * 3 + i) * 3, f[1] - ph * 60, 1.6, 1.6, fc[3]); }
  }

  return {
    font: ukiyo ? "'Pixelify Sans', monospace" : "'Pixelify Sans', monospace", card: ukiyo ? 'print' : 'dark',
    heroInk(S) { return nightness(S.hour) > 0.4 || S.hour > 18.4 || (S.burn > 0.6) ? 'light' : ukiyo ? 'dark' : 'light'; },
    draw(ctx, w, h, t, S) {
      pal = new Map();
      L = lightAt(S.hour);
      if (S.ash > 0.5) L = { ...L, mul: mixC(L.mul, [0.75, 0.74, 0.74], 0.6) };
      const night = nightness(S.hour);
      // Queimada cresce com o uso; no esgotado fica o rastro queimado e a fumaça, sem chama.
      S.burnR = S.ash > 0.5 ? 150 : S.heat > 0 ? 30 + S.heat * 130 : 0;
      S.burn = S.ash > 0.5 ? 0.4 : S.heat;
      sky(ctx, w, S, night);
      celestial(ctx, w, S, t, night);
      clouds(ctx, w, S, t, night);
      serra(ctx, w, S, t);
      chapel(ctx, night);
      mosteiro(ctx, S, night);
      mist(ctx, w, S, t);
      slopeHouses(ctx, night);
      wildfire(ctx, w, S, t);
      town(ctx, w, night);
      plaza(ctx, w, S, t, night);
      matriz(ctx, S, night, t);
      festivities(ctx, w, S, t, night);
      if (ukiyo) { ctx.save(); ctx.globalCompositeOperation = 'multiply'; ctx.globalAlpha = 0.07; ctx.fillStyle = ctx.createPattern(woodGrainV5(), 'repeat'); ctx.fillRect(0, 0, w, h); ctx.restore(); }
      this.palette = [...pal.values()];
    },
  };
}
let woodTexV5 = null;
function woodGrainV5() {
  if (woodTexV5) return woodTexV5;
  const c = document.createElement('canvas'); c.width = 256; c.height = 256; const x = c.getContext('2d'); const img = x.createImageData(256, 256);
  for (let j = 0; j < 256; j++) for (let i = 0; i < 256; i++) { const v = 128 + Math.sin(j * 0.55 + vnoise(i / 40, j / 6) * 7) * 26; const k = (j * 256 + i) * 4; img.data[k] = img.data[k + 1] = img.data[k + 2] = v; img.data[k + 3] = 255; }
  x.putImageData(img, 0, 0); woodTexV5 = c; return c;
}
