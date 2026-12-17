import { MUSCLE_GROUPS } from './constants.js';

const FRONT_MUSCLES = ['frontDelts', 'sideDelts', 'chest', 'biceps', 'forearms', 'abs', 'core', 'quads'];
const BACK_MUSCLES = ['rearDelts', 'upperBack', 'lats', 'triceps', 'glutes', 'hamstrings', 'calves'];

export function escapeHTML(str) {
  return String(str ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

export function renderMuscleMap({
  mode = 'exercise', // 'exercise' | 'volume' | 'explorer'
  primary = null,
  secondary = [],
  volumeMap = {},
  selectedMuscle = null,
  side = 'front',
  clickAction = 'select-muscle'
}) {
  const isBack = side === 'back';
  const list = isBack ? BACK_MUSCLES : FRONT_MUSCLES;

  const fillFor = (m) => {
    if (mode === 'exercise') {
      if (m === primary) return '#FF3B30';
      if (secondary.includes(m)) return 'rgba(255, 138, 61, 0.62)';
      return 'rgba(130, 140, 160, 0.20)';
    }
    if (mode === 'explorer') {
      if (m === selectedMuscle) return '#FF3B30';
      return 'rgba(130, 140, 160, 0.28)';
    }
    const sets = volumeMap[m] || 0;
    if (m === selectedMuscle) return '#3B82F6';
    if (sets <= 0) return 'rgba(130, 140, 160, 0.20)';
    const alpha = Math.min(1, Math.max(0.36, sets / 14));
    return `rgba(255, 59, 48, ${alpha.toFixed(2)})`;
  };

  const strokeFor = (m) => {
    if (mode === 'exercise' && m === primary) return 'rgba(255, 90, 80, 0.9)';
    if ((mode === 'volume' || mode === 'explorer') && m === selectedMuscle) return '#fff';
    return 'rgba(255, 255, 255, 0.10)';
  };

  const interactiveAttr = (m) =>
    mode === 'exercise'
      ? ''
      : `class="muscle-path" data-action="${clickAction}" data-muscle="${m}"`;

  const frontSVG = `
    <svg viewBox="0 0 200 340" width="166" height="282" role="img" aria-label="Анатомия спереди">
      <defs>
        <linearGradient id="bodyBaseF" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="rgba(145,152,168,0.22)" />
          <stop offset="100%" stop-color="rgba(105,112,128,0.12)" />
        </linearGradient>
        <filter id="crimsonGlow" x="-20%" y="-20%" width="140%" height="140%">
          <feGaussianBlur stdDeviation="2.5" result="blur"/>
          <feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge>
        </filter>
      </defs>

      <!-- Anatomical Head & Neck -->
      <path d="M100 10 C89 10 83 18 83 28 C83 37 89 44 100 44 C111 44 117 37 117 28 C117 18 111 10 100 10 Z" fill="url(#bodyBaseF)" stroke="rgba(255,255,255,0.12)" stroke-width="0.8"/>
      <path d="M90 43 L87 54 L66 61 L55 72 L46 105 L36 146 L27 175 L35 178 L47 148 L56 112 L62 88 L64 140 L61 178 L58 242 L65 292 L63 324 L76 326 L82 288 L88 238 L95 184 L105 184 L112 238 L118 288 L124 326 L137 324 L135 292 L142 242 L139 178 L136 140 L138 88 L144 112 L153 148 L165 178 L173 175 L164 146 L154 105 L145 72 L134 61 L113 54 L110 43 Z" fill="url(#bodyBaseF)" stroke="rgba(255,255,255,0.10)" stroke-width="0.9"/>

      <!-- Front Delts -->
      <path ${interactiveAttr('frontDelts')} d="M64 62 C55 63 51 70 52 81 C57 83 64 81 67 73 Z" fill="${fillFor('frontDelts')}" stroke="${strokeFor('frontDelts')}" stroke-width="0.8"/>
      <path ${interactiveAttr('frontDelts')} d="M136 62 C145 63 149 70 148 81 C143 83 136 81 133 73 Z" fill="${fillFor('frontDelts')}" stroke="${strokeFor('frontDelts')}" stroke-width="0.8"/>

      <!-- Side Delts -->
      <path ${interactiveAttr('sideDelts')} d="M51 67 C44 71 42 82 46 90 C50 88 53 84 53 77 Z" fill="${fillFor('sideDelts')}" stroke="${strokeFor('sideDelts')}" stroke-width="0.8"/>
      <path ${interactiveAttr('sideDelts')} d="M149 67 C156 71 158 82 154 90 C150 88 147 84 147 77 Z" fill="${fillFor('sideDelts')}" stroke="${strokeFor('sideDelts')}" stroke-width="0.8"/>

      <!-- Pectorals (Chest) -->
      <path ${interactiveAttr('chest')} d="M67 66 C76 64 90 66 98 73 L98 96 C88 100 72 98 64 91 C63 82 64 73 67 66 Z" fill="${fillFor('chest')}" stroke="${strokeFor('chest')}" stroke-width="0.9"/>
      <path ${interactiveAttr('chest')} d="M133 66 C124 64 110 66 102 73 L102 96 C112 100 128 98 136 91 C137 82 136 73 133 66 Z" fill="${fillFor('chest')}" stroke="${strokeFor('chest')}" stroke-width="0.9"/>

      <!-- Biceps -->
      <path ${interactiveAttr('biceps')} d="M47 92 C41 102 39 116 42 128 L52 127 C55 116 56 103 54 93 Z" fill="${fillFor('biceps')}" stroke="${strokeFor('biceps')}" stroke-width="0.8"/>
      <path ${interactiveAttr('biceps')} d="M153 92 C159 102 161 116 158 128 L148 127 C145 116 144 103 146 93 Z" fill="${fillFor('biceps')}" stroke="${strokeFor('biceps')}" stroke-width="0.8"/>

      <!-- Forearms -->
      <path ${interactiveAttr('forearms')} d="M40 132 C34 146 30 160 28 172 L36 174 C41 162 46 147 49 133 Z" fill="${fillFor('forearms')}" stroke="${strokeFor('forearms')}" stroke-width="0.8"/>
      <path ${interactiveAttr('forearms')} d="M160 132 C166 146 170 160 172 172 L164 174 C159 162 154 147 151 133 Z" fill="${fillFor('forearms')}" stroke="${strokeFor('forearms')}" stroke-width="0.8"/>

      <!-- Rectus Abdominis (Abs - 6-pack blocks) -->
      <g ${interactiveAttr('abs')}>
        <rect x="83" y="102" width="15" height="14" rx="4" fill="${fillFor('abs')}" stroke="${strokeFor('abs')}" stroke-width="0.7"/>
        <rect x="102" y="102" width="15" height="14" rx="4" fill="${fillFor('abs')}" stroke="${strokeFor('abs')}" stroke-width="0.7"/>
        <rect x="84" y="119" width="14" height="14" rx="4" fill="${fillFor('abs')}" stroke="${strokeFor('abs')}" stroke-width="0.7"/>
        <rect x="102" y="119" width="14" height="14" rx="4" fill="${fillFor('abs')}" stroke="${strokeFor('abs')}" stroke-width="0.7"/>
        <path d="M85 136 L98 136 L98 159 C91 157 86 148 85 136 Z" fill="${fillFor('abs')}" stroke="${strokeFor('abs')}" stroke-width="0.7"/>
        <path d="M115 136 L102 136 L102 159 C109 157 114 148 115 136 Z" fill="${fillFor('abs')}" stroke="${strokeFor('abs')}" stroke-width="0.7"/>
      </g>

      <!-- Obliques / Core -->
      <path ${interactiveAttr('core')} d="M67 100 L80 105 L81 148 L67 142 C65 127 65 113 67 100 Z" fill="${fillFor('core')}" stroke="${strokeFor('core')}" stroke-width="0.8"/>
      <path ${interactiveAttr('core')} d="M133 100 L120 105 L119 148 L133 142 C135 127 135 113 133 100 Z" fill="${fillFor('core')}" stroke="${strokeFor('core')}" stroke-width="0.8"/>

      <!-- Quadriceps -->
      <path ${interactiveAttr('quads')} d="M63 176 C60 202 62 228 68 248 L88 246 C93 224 94 198 92 178 Z" fill="${fillFor('quads')}" stroke="${strokeFor('quads')}" stroke-width="0.9"/>
      <path ${interactiveAttr('quads')} d="M137 176 C140 202 138 228 132 248 L112 246 C107 224 106 198 108 178 Z" fill="${fillFor('quads')}" stroke="${strokeFor('quads')}" stroke-width="0.9"/>
    </svg>
  `;

  const backSVG = `
    <svg viewBox="0 0 200 340" width="166" height="282" role="img" aria-label="Анатомия сзади">
      <defs>
        <linearGradient id="bodyBaseB" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="rgba(145,152,168,0.22)" />
          <stop offset="100%" stop-color="rgba(105,112,128,0.12)" />
        </linearGradient>
      </defs>

      <!-- Head & Silhouette -->
      <path d="M100 10 C89 10 83 18 83 28 C83 37 89 44 100 44 C111 44 117 37 117 28 C117 18 111 10 100 10 Z" fill="url(#bodyBaseB)" stroke="rgba(255,255,255,0.12)" stroke-width="0.8"/>
      <path d="M90 43 L87 54 L66 61 L55 72 L46 105 L36 146 L27 175 L35 178 L47 148 L56 112 L62 88 L64 140 L61 178 L58 242 L65 292 L63 324 L76 326 L82 288 L88 238 L95 184 L105 184 L112 238 L118 288 L124 326 L137 324 L135 292 L142 242 L139 178 L136 140 L138 88 L144 112 L153 148 L165 178 L173 175 L164 146 L154 105 L145 72 L134 61 L113 54 L110 43 Z" fill="url(#bodyBaseB)" stroke="rgba(255,255,255,0.10)" stroke-width="0.9"/>

      <!-- Upper Back & Traps -->
      <path ${interactiveAttr('upperBack')} d="M88 47 L112 47 L126 65 L112 96 L100 106 L88 96 L74 65 Z" fill="${fillFor('upperBack')}" stroke="${strokeFor('upperBack')}" stroke-width="0.9"/>

      <!-- Rear Delts -->
      <path ${interactiveAttr('rearDelts')} d="M64 63 C53 64 49 74 52 84 C58 84 65 80 68 72 Z" fill="${fillFor('rearDelts')}" stroke="${strokeFor('rearDelts')}" stroke-width="0.8"/>
      <path ${interactiveAttr('rearDelts')} d="M136 63 C147 64 151 74 148 84 C142 84 135 80 132 72 Z" fill="${fillFor('rearDelts')}" stroke="${strokeFor('rearDelts')}" stroke-width="0.8"/>

      <!-- Lats (Latissimus Dorsi) -->
      <path ${interactiveAttr('lats')} d="M65 86 L85 98 L93 136 L70 132 C64 118 62 101 65 86 Z" fill="${fillFor('lats')}" stroke="${strokeFor('lats')}" stroke-width="0.9"/>
      <path ${interactiveAttr('lats')} d="M135 86 L115 98 L107 136 L130 132 C136 118 138 101 135 86 Z" fill="${fillFor('lats')}" stroke="${strokeFor('lats')}" stroke-width="0.9"/>

      <!-- Triceps -->
      <path ${interactiveAttr('triceps')} d="M47 91 C41 102 39 118 42 130 L53 128 C56 117 57 104 54 92 Z" fill="${fillFor('triceps')}" stroke="${strokeFor('triceps')}" stroke-width="0.8"/>
      <path ${interactiveAttr('triceps')} d="M153 91 C159 102 161 118 158 130 L147 128 C144 117 143 104 146 92 Z" fill="${fillFor('triceps')}" stroke="${strokeFor('triceps')}" stroke-width="0.8"/>

      <!-- Glutes -->
      <path ${interactiveAttr('glutes')} d="M65 148 C62 166 66 184 82 187 L98 182 L98 148 Z" fill="${fillFor('glutes')}" stroke="${strokeFor('glutes')}" stroke-width="0.9"/>
      <path ${interactiveAttr('glutes')} d="M135 148 C138 166 134 184 118 187 L102 182 L102 148 Z" fill="${fillFor('glutes')}" stroke="${strokeFor('glutes')}" stroke-width="0.9"/>

      <!-- Hamstrings -->
      <path ${interactiveAttr('hamstrings')} d="M64 191 C61 215 63 236 69 252 L88 250 C92 230 93 208 91 190 Z" fill="${fillFor('hamstrings')}" stroke="${strokeFor('hamstrings')}" stroke-width="0.9"/>
      <path ${interactiveAttr('hamstrings')} d="M136 191 C139 215 137 236 131 252 L112 250 C108 230 107 208 109 190 Z" fill="${fillFor('hamstrings')}" stroke="${strokeFor('hamstrings')}" stroke-width="0.9"/>

      <!-- Calves -->
      <path ${interactiveAttr('calves')} d="M65 258 C60 274 62 292 68 304 L81 304 C85 288 86 270 83 258 Z" fill="${fillFor('calves')}" stroke="${strokeFor('calves')}" stroke-width="0.8"/>
      <path ${interactiveAttr('calves')} d="M135 258 C140 274 138 292 132 304 L119 304 C115 288 114 270 117 258 Z" fill="${fillFor('calves')}" stroke="${strokeFor('calves')}" stroke-width="0.8"/>
    </svg>
  `;

  const legendHTML = list
    .map((m) => {
      const name = MUSCLE_GROUPS[m]?.short || m;
      const dotColor = fillFor(m);
      const count = mode === 'volume' ? `<span class="mono small bold">${Math.round(volumeMap[m] || 0)}</span>` : '';
      const activeCls = m === selectedMuscle || m === primary ? 'bold' : 'muted';
      const click = mode === 'exercise' ? '' : `data-action="${clickAction}" data-muscle="${m}" style="cursor:pointer"`;
      return `
        <div class="row-between" style="padding:4px 6px;border-radius:8px;${m === selectedMuscle ? 'background:var(--accent-soft)' : ''}" ${click}>
          <span class="row-wrap" style="gap:7px">
            <span style="width:10px;height:10px;border-radius:99px;background:${dotColor};display:inline-block"></span>
            <span class="small ${activeCls}">${escapeHTML(name)}</span>
          </span>
          ${count}
        </div>
      `;
    })
    .join('');

  return `
    <div class="stack-sm">
      <div class="segmented">
        <button type="button" class="${!isBack ? 'active' : ''}" data-action="set-map-side" data-side="front">Спереди</button>
        <button type="button" class="${isBack ? 'active' : ''}" data-action="set-map-side" data-side="back">Сзади</button>
      </div>
      <div class="muscle-map-wrap">
        <div style="display:flex;justify-content:center">${isBack ? backSVG : frontSVG}</div>
        <div class="stack-sm" style="gap:3px">${legendHTML}</div>
      </div>
      ${
        mode === 'exercise'
          ? '<div class="row-wrap xs muted"><span class="row-wrap" style="gap:4px"><span style="width:9px;height:9px;border-radius:99px;background:#FF3B30;display:inline-block"></span>Основная</span><span class="row-wrap" style="gap:4px"><span style="width:9px;height:9px;border-radius:99px;background:rgba(255,138,61,0.62);display:inline-block"></span>Второстепенная</span></div>'
          : mode === 'explorer'
          ? '<div class="xs muted">Нажмите на любую мышцу на схеме или в списке, чтобы отфильтровать упражнения.</div>'
          : '<div class="xs muted">Нажмите на мышцу для деталей. Показаны выполненные подходы за 7 дней (основная = 1, доп. = 0.5) — объём стимула, а не измерение роста.</div>'
      }
    </div>
  `;
}

export function renderProgressRingSVG(value, max, { color = 'var(--accent)', size = 68, label = '', sublabel = '' } = {}) {
  const r = (size - 10) / 2;
  const circ = 2 * Math.PI * r;
  const pct = Math.min(1, Math.max(0, (Number(value) || 0) / Math.max(1, Number(max) || 1)));
  const offset = circ * (1 - pct);
  return `
    <div style="display:flex;align-items:center;gap:10px">
      <svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" style="flex-shrink:0">
        <circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="var(--surface-2)" stroke-width="6.5" />
        <circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="${color}" stroke-width="6.5" stroke-linecap="round"
          stroke-dasharray="${circ.toFixed(1)}" stroke-dashoffset="${offset.toFixed(1)}"
          transform="rotate(-90 ${size / 2} ${size / 2})" />
        <text x="50%" y="53%" dominant-baseline="middle" text-anchor="middle" font-size="13" font-weight="800" fill="var(--text)">${Math.round(pct * 100)}%</text>
      </svg>
      <div>
        <div class="bold small">${escapeHTML(label)}</div>
        <div class="xs muted">${escapeHTML(sublabel)}</div>
      </div>
    </div>
  `;
}

export function renderMacroDonutSVG({ protein = 0, fat = 0, carbs = 0, kcal = 0, targetKcal = null, isMinor = false }) {
  const pCal = Math.max(0, protein * 4);
  const fCal = Math.max(0, fat * 9);
  const cCal = Math.max(0, carbs * 4);
  const sum = pCal + fCal + cCal;
  const r = 42;
  const circ = 2 * Math.PI * r;

  let pLen = 0, fLen = 0, cLen = 0;
  if (sum > 0) {
    pLen = (pCal / sum) * circ;
    fLen = (fCal / sum) * circ;
    cLen = (cCal / sum) * circ;
  }

  return `
    <div style="display:flex;align-items:center;gap:16px">
      <svg width="106" height="106" viewBox="0 0 106 106" style="flex-shrink:0">
        <circle cx="53" cy="53" r="${r}" fill="none" stroke="var(--surface-2)" stroke-width="11" />
        ${
          sum > 0
            ? `
          <circle cx="53" cy="53" r="${r}" fill="none" stroke="var(--success)" stroke-width="11"
            stroke-dasharray="${pLen.toFixed(1)} ${circ.toFixed(1)}" stroke-dashoffset="0" transform="rotate(-90 53 53)" />
          <circle cx="53" cy="53" r="${r}" fill="none" stroke="var(--warning)" stroke-width="11"
            stroke-dasharray="${fLen.toFixed(1)} ${circ.toFixed(1)}" stroke-dashoffset="${(-pLen).toFixed(1)}" transform="rotate(-90 53 53)" />
          <circle cx="53" cy="53" r="${r}" fill="none" stroke="var(--info)" stroke-width="11"
            stroke-dasharray="${cLen.toFixed(1)} ${circ.toFixed(1)}" stroke-dashoffset="${(-(pLen + fLen)).toFixed(1)}" transform="rotate(-90 53 53)" />
        `
            : ''
        }
        <text x="53" y="50" text-anchor="middle" font-size="15" font-weight="800" fill="var(--text)">${isMinor ? `${Math.round(protein)}г` : Math.round(kcal)}</text>
        <text x="53" y="65" text-anchor="middle" font-size="9.5" fill="var(--text-muted)">${isMinor ? 'белок' : (targetKcal ? `/ ${targetKcal}` : 'ккал')}</text>
      </svg>
      <div class="stack-sm" style="flex:1;gap:5px">
        <div class="row-between xs"><span class="row-wrap" style="gap:5px"><span style="width:8px;height:8px;border-radius:99px;background:var(--success);display:inline-block"></span>Белки</span><span class="bold mono">${Math.round(protein)} г</span></div>
        <div class="row-between xs"><span class="row-wrap" style="gap:5px"><span style="width:8px;height:8px;border-radius:99px;background:var(--warning);display:inline-block"></span>Жиры</span><span class="bold mono">${Math.round(fat)} г</span></div>
        <div class="row-between xs"><span class="row-wrap" style="gap:5px"><span style="width:8px;height:8px;border-radius:99px;background:var(--info);display:inline-block"></span>Углеводы</span><span class="bold mono">${Math.round(carbs)} г</span></div>
      </div>
    </div>
  `;
}

export function renderProgramVolumeChartSVG(days, exById) {
  const counts = {};
  for (const d of days || []) {
    for (const ex of d.exercises || []) {
      const m = exById[ex.exerciseId]?.primaryMuscle || ex.primaryMuscle;
      if (!m) continue;
      counts[m] = (counts[m] || 0) + (Number(ex.workingSets) || 0);
    }
  }
  const sorted = Object.entries(counts).sort((a, b) => b[1] - a[1]).slice(0, 7);
  if (!sorted.length) return '<div class="xs muted">Добавьте упражнения для расчёта объёма.</div>';
  const maxV = Math.max(1, ...sorted.map((x) => x[1]));
  return `
    <div class="stack-sm" style="gap:6px">
      ${sorted
        .map(([m, sets]) => {
          const pct = Math.round((sets / maxV) * 100);
          return `
          <div>
            <div class="row-between xs"><span class="bold">${escapeHTML(MUSCLE_GROUPS[m]?.short || m)}</span><span class="mono muted">${sets} подх./нед</span></div>
            <div class="progress-track" style="height:6px"><div class="progress-fill" style="width:${pct}%"></div></div>
          </div>
        `;
        })
        .join('')}
    </div>
  `;
}

export function renderLineChartSVG(points, { color = 'var(--accent)', unit = 'кг', height = 155 } = {}) {
  if (!points || points.length < 2) {
    return '<p class="small muted">Нужно минимум 2 точки для построения графика.</p>';
  }
  const w = 320;
  const h = height;
  const padL = 38;
  const padR = 12;
  const padT = 14;
  const padB = 24;
  const vals = points.map((p) => Number(p.value) || 0);
  const minV = Math.min(...vals);
  const maxV = Math.max(...vals);
  const span = Math.max(1, maxV - minV);

  const coords = points.map((p, idx) => {
    const x = padL + (idx / (points.length - 1)) * (w - padL - padR);
    const y = padT + (1 - (p.value - minV) / span) * (h - padT - padB);
    return { x, y, label: p.label, value: p.value };
  });

  const pathD = coords.map((c, i) => `${i === 0 ? 'M' : 'L'} ${c.x.toFixed(1)} ${c.y.toFixed(1)}`).join(' ');
  const areaD = `${pathD} L ${coords[coords.length - 1].x.toFixed(1)} ${h - padB} L ${coords[0].x.toFixed(1)} ${h - padB} Z`;
  const dots = coords
    .map((c) => `<circle cx="${c.x.toFixed(1)}" cy="${c.y.toFixed(1)}" r="4" fill="var(--surface)" stroke="${color}" stroke-width="2.2" />`)
    .join('');

  return `
    <svg viewBox="0 0 ${w} ${h}" width="100%" height="${h}" role="img">
      <defs>
        <linearGradient id="lineAreaGrad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="${color}" stop-opacity="0.28" />
          <stop offset="100%" stop-color="${color}" stop-opacity="0.01" />
        </linearGradient>
      </defs>
      <line x1="${padL}" y1="${padT}" x2="${padL}" y2="${h - padB}" stroke="var(--border)" />
      <line x1="${padL}" y1="${h - padB}" x2="${w - padR}" y2="${h - padB}" stroke="var(--border)" />
      <text x="2" y="${padT + 8}" font-size="10" fill="var(--text-muted)">${Math.round(maxV)} ${escapeHTML(unit)}</text>
      <text x="2" y="${h - padB}" font-size="10" fill="var(--text-muted)">${Math.round(minV)}</text>
      <path d="${areaD}" fill="url(#lineAreaGrad)" />
      <path d="${pathD}" fill="none" stroke="${color}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" />
      ${dots}
      <text x="${padL}" y="${h - 6}" font-size="9" fill="var(--text-muted)">${escapeHTML(coords[0].label)}</text>
      <text x="${w - padR - 44}" y="${h - 6}" font-size="9" fill="var(--text-muted)">${escapeHTML(coords[coords.length - 1].label)}</text>
    </svg>
  `;
}

export function renderBarChartSVG(points, { color = 'var(--accent)', unit = 'кг', height = 155 } = {}) {
  if (!points || points.length < 2) {
    return '<p class="small muted">Нужно минимум 2 тренировки для отображения графика.</p>';
  }
  const w = 320;
  const h = height;
  const padL = 42;
  const padR = 10;
  const padT = 14;
  const padB = 22;
  const maxV = Math.max(1, ...points.map((p) => Number(p.value) || 0));
  const chartW = w - padL - padR;
  const barW = Math.max(8, Math.min(26, chartW / points.length - 5));

  const bars = points
    .map((p, idx) => {
      const val = Number(p.value) || 0;
      const bh = Math.max(3, (val / maxV) * (h - padT - padB));
      const x = padL + idx * (chartW / points.length) + 2;
      const y = h - padB - bh;
      return `<rect x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${barW.toFixed(1)}" height="${bh.toFixed(1)}" rx="5" fill="${color}" />`;
    })
    .join('');

  return `
    <svg viewBox="0 0 ${w} ${h}" width="100%" height="${h}" role="img">
      <line x1="${padL}" y1="${h - padB}" x2="${w - padR}" y2="${h - padB}" stroke="var(--border)" />
      <text x="2" y="${padT + 8}" font-size="10" fill="var(--text-muted)">${Math.round(maxV)} ${escapeHTML(unit)}</text>
      <text x="2" y="${h - padB}" font-size="10" fill="var(--text-muted)">0</text>
      ${bars}
    </svg>
  `;
}
