import { ANATOMY_ATLAS } from './anatomyData.js';
import { MUSCLE_GROUPS } from './constants.js';

const FRONT_MUSCLES = ['frontDelts', 'sideDelts', 'chest', 'biceps', 'forearms', 'abs', 'core', 'quads'];
const BACK_MUSCLES = ['rearDelts', 'upperBack', 'lats', 'triceps', 'glutes', 'hamstrings', 'calves'];

let anatomyUid = 0;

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
  clickAction = 'select-muscle',
  gender = 'male'
}) {
  const isBack = side === 'back';
  const list = isBack ? BACK_MUSCLES : FRONT_MUSCLES;
  const atlasGender = gender === 'female' ? ANATOMY_ATLAS.female : ANATOMY_ATLAS.male;
  const viewData = isBack ? atlasGender.back : atlasGender.front;
  const uid = `anat_${++anatomyUid}`;

  const isHighlighted = (m) => {
    if (mode === 'exercise') return m === primary || secondary.includes(m);
    if (mode === 'explorer') return m === selectedMuscle;
    return m === selectedMuscle || (volumeMap[m] || 0) > 0;
  };

  const isActiveFocal = (m) => {
    if (mode === 'exercise') return m === primary;
    return m === selectedMuscle;
  };

  const fillFor = (m) => {
    if (mode === 'exercise') {
      if (m === primary) return '#F43F5E';
      if (secondary.includes(m)) return '#FB923C';
      return 'var(--anat-muscle-idle)';
    }
    if (mode === 'explorer') {
      if (m === selectedMuscle) return '#F43F5E';
      return 'var(--anat-muscle-idle)';
    }
    const sets = volumeMap[m] || 0;
    if (m === selectedMuscle) return '#2563EB';
    if (sets <= 0) return 'var(--anat-muscle-idle)';
    const ratio = Math.min(1, Math.max(0.35, sets / 12));
    return `rgba(244, 63, 94, ${ratio.toFixed(2)})`;
  };

  const legendDotFor = (m) => {
    if (mode === 'volume' && (volumeMap[m] || 0) <= 0 && m !== selectedMuscle) {
      return 'var(--surface-2)';
    }
    return fillFor(m);
  };

  const strokeFor = (m) => {
    if (isActiveFocal(m)) return 'rgba(255, 255, 255, 0.72)';
    if (mode === 'exercise' && secondary.includes(m)) return 'rgba(255, 237, 213, 0.55)';
    return 'var(--anat-crevice)';
  };

  const interactiveAttr = (m) =>
    mode === 'exercise'
      ? ''
      : `class="muscle-path${isActiveFocal(m) ? ' is-selected' : ''}" data-action="${clickAction}" data-muscle="${m}" role="button" tabindex="0" aria-label="${escapeHTML(MUSCLE_GROUPS[m]?.name || m)}"`;

  const neutralFillFor = (role) => {
    if (role === 'hair') return 'var(--anat-hair)';
    if (role === 'tendon') return 'var(--anat-tendon)';
    if (role === 'stabilizer') return 'var(--anat-neutral)';
    return 'var(--anat-skin-bot)';
  };

  // Collect clip paths for split deltoids (or any clipPoly items)
  const clipDefs = [];
  let clipCounter = 0;
  const muscleEntries = Object.entries(viewData.muscles || {});
  // Sort so active/selected muscles render on top of neighbors cleanly
  muscleEntries.sort(([a], [b]) => {
    const sa = isActiveFocal(a) ? 2 : isHighlighted(a) ? 1 : 0;
    const sb = isActiveFocal(b) ? 2 : isHighlighted(b) ? 1 : 0;
    return sa - sb;
  });

  const muscleGroupsHTML = muscleEntries
    .map(([m, items]) => {
      if (!items?.length) return '';
      const active = isActiveFocal(m);
      const hi = isHighlighted(m);
      const fill = fillFor(m);
      const stroke = strokeFor(m);
      const glow = active ? ` filter="url(#${uid}_glow)"` : '';

      const renderedItems = items
        .map((it) => {
          let clipAttr = '';
          if (it.clipPoly) {
            const cid = `${uid}_clip_${++clipCounter}`;
            clipDefs.push(`<clipPath id="${cid}"><polygon points="${it.clipPoly}"/></clipPath>`);
            clipAttr = ` clip-path="url(#${cid})"`;
          }
          const inner = `
            <path d="${it.d}" fill="${fill}" stroke="${stroke}" stroke-width="${active ? 3.0 : 2.1}" stroke-linejoin="round"/>
            <path d="${it.d}" fill="url(#${uid}_fibers)" opacity="${hi ? 0.42 : 0.24}" pointer-events="none"/>
            <path d="${it.d}" fill="url(#${uid}_muscle3D)" opacity="${hi ? 0.44 : 0.30}" pointer-events="none"/>
          `;
          return clipAttr ? `<g${clipAttr}>${inner}</g>` : inner;
        })
        .join('');

      return `<g ${interactiveAttr(m)}${glow}>${renderedItems}</g>`;
    })
    .join('');

  const neutralHTML = (viewData.neutral || [])
    .map(
      (n) =>
        `<path d="${n.d}" fill="${neutralFillFor(n.role)}" stroke="var(--anat-crevice)" stroke-width="1.3" stroke-linejoin="round" pointer-events="none"/>`
    )
    .join('');

  const anatomySVG = `
    <svg class="anatomy-svg" viewBox="${viewData.viewBox}" role="img" aria-label="${isBack ? 'Анатомия сзади' : 'Анатомия спереди'}">
      <defs>
        <linearGradient id="${uid}_bodyGrad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="var(--anat-skin-top)" />
          <stop offset="100%" stop-color="var(--anat-skin-bot)" />
        </linearGradient>
        <linearGradient id="${uid}_muscle3D" x1="0.15" y1="0" x2="0.85" y2="1">
          <stop offset="0%" stop-color="#ffffff" stop-opacity="0.34" />
          <stop offset="48%" stop-color="#ffffff" stop-opacity="0.02" />
          <stop offset="100%" stop-color="#000000" stop-opacity="0.28" />
        </linearGradient>
        <pattern id="${uid}_fibers" width="14" height="14" patternUnits="userSpaceOnUse" patternTransform="rotate(28)">
          <line x1="0" y1="0" x2="0" y2="14" stroke="var(--anat-fiber)" stroke-width="2.1" />
        </pattern>
        <filter id="${uid}_glow" x="-18%" y="-18%" width="136%" height="136%">
          <feDropShadow dx="0" dy="0" stdDeviation="8" flood-color="#FF3B30" flood-opacity="0.45" />
        </filter>
        ${clipDefs.join('')}
      </defs>

      <!-- Anatomical Body Contour -->
      <path d="${viewData.outline}" fill="url(#${uid}_bodyGrad)" stroke="var(--anat-outline)" stroke-width="3.2" stroke-linejoin="round" pointer-events="none"/>

      <!-- Neutral Anatomy (head, tendons, stabilizers) -->
      ${neutralHTML}

      <!-- Striated Interactive Muscle Groups -->
      ${muscleGroupsHTML}
    </svg>
  `;

  const legendHTML = list
    .map((m) => {
      const name = MUSCLE_GROUPS[m]?.short || m;
      const dotColor = legendDotFor(m);
      const count = mode === 'volume' ? `<span class="mono xs bold">${Math.round(volumeMap[m] || 0)}</span>` : '';
      const activeCls = m === selectedMuscle || m === primary ? 'bold' : 'muted';
      const click = mode === 'exercise' ? '' : `data-action="${clickAction}" data-muscle="${m}" style="cursor:pointer"`;
      return `
        <div class="muscle-legend-item" style="${m === selectedMuscle ? 'background:var(--accent-soft)' : ''}" ${click}>
          <span class="muscle-legend-left">
            <span class="muscle-legend-dot" style="background:${dotColor}"></span>
            <span class="muscle-legend-name ${activeCls}">${escapeHTML(name)}</span>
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
        <div class="muscle-figure-stage">${anatomySVG}</div>
        <div class="stack-sm" style="gap:3px">${legendHTML}</div>
      </div>
      ${
        mode === 'exercise'
          ? '<div class="row-wrap xs muted"><span class="row-wrap" style="gap:4px"><span style="width:9px;height:9px;border-radius:99px;background:#F43F5E;display:inline-block"></span>Основная</span><span class="row-wrap" style="gap:4px"><span style="width:9px;height:9px;border-radius:99px;background:#FB923C;display:inline-block"></span>Второстепенная</span></div>'
          : mode === 'explorer'
          ? '<div class="xs muted">Нажмите на любую мышцу на модели или в списке, чтобы отфильтровать упражнения.</div>'
          : '<div class="xs muted">Нажмите на мышцу для деталей. Показаны выполненные подходы за 7 дней (основная = 1, доп. = 0.5) — объём стимула, а не измерение роста.</div>'
      }
    </div>
  `;
}

export function renderProgressRingSVG(value, max, { color = 'var(--accent)', size = 52, label = '', sublabel = '' } = {}) {
  const r = (size - 9) / 2;
  const circ = 2 * Math.PI * r;
  const pct = Math.min(1, Math.max(0, (Number(value) || 0) / Math.max(1, Number(max) || 1)));
  const offset = circ * (1 - pct);
  return `
    <div style="display:flex;align-items:center;gap:8px;min-width:0">
      <svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" style="flex-shrink:0">
        <circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="var(--surface-2)" stroke-width="5.5" />
        <circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="${color}" stroke-width="5.5" stroke-linecap="round"
          stroke-dasharray="${circ.toFixed(1)}" stroke-dashoffset="${offset.toFixed(1)}"
          transform="rotate(-90 ${size / 2} ${size / 2})" />
        <text x="50%" y="53%" dominant-baseline="middle" text-anchor="middle" font-size="11.5" font-weight="800" fill="var(--text)">${Math.round(pct * 100)}%</text>
      </svg>
      <div style="min-width:0;line-height:1.25">
        <div class="bold" style="font-size:12.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(label)}</div>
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
