import {
  ALLERGENS,
  APP_VERSION,
  BUDGET_TIERS,
  DAYS_OF_WEEK,
  EQUIPMENT_LIST,
  EXPERIENCE_LEVELS,
  FEATURED_RECIPE_CATEGORIES,
  GENDERS,
  INJURY_LIMITATIONS,
  MEAL_SLOTS,
  MUSCLE_GROUPS,
  PROGRESSION_MODES,
  RECIPE_CATEGORIES,
  SPLIT_TYPES,
  TRAINING_GOALS,
  availableGoalsForAge
} from './constants.js';
import { AVATAR_COLORS } from './profileStore.js';
import {
  COOKING_METHOD_LABELS,
  PantryRecipeMatcher,
  PopularFoodsTracker,
  calculateWithUncertainty,
  parseStepTimerMinutes
} from './foodVision.js';
import {
  NutritionCalculator,
  PeriodizationEngine,
  StrengthMetricsCalculator,
  dayKeyForDate,
  formatWeight
} from './engines.js';
import {
  escapeHTML,
  renderBarChartSVG,
  renderLineChartSVG,
  renderMacroDonutSVG,
  renderMuscleMap,
  renderProgramVolumeChartSVG,
  renderProgressRingSVG
} from './charts.js';

export function renderOnboarding(ui, state) {
  const ob = ui.onboarding;
  const step = ob.step;
  const total = 6;
  const pct = Math.round(((step + 1) / total) * 100);
  const goals = availableGoalsForAge(ob.age);

  let bodyHTML = '';
  if (step === 0) {
    bodyHTML = `
      <div class="stack-sm">
        ${
          ob.creatingAdditional
            ? '<button type="button" class="btn btn-sm btn-neutral" style="align-self:flex-start" data-action="cancel-new-profile">← Вернуться к текущему профилю</button>'
            : ''
        }
        <h2 style="margin:0;font-size:24px;font-weight:900">${ob.creatingAdditional ? 'Новый профиль в «Атлет»' : 'Добро пожаловать в «Атлет»'}</h2>
        <p class="small muted" style="margin:0">Создайте локальный профиль — прогресс сохраняется в 3 независимых хранилищах устройства и не пропадает при обновлении версии.</p>
      </div>
      <div class="card profile-shield-card row-between" style="gap:10px;padding:12px">
        <div style="min-width:0">
          <div class="bold small">Уже есть профиль или код?</div>
          <div class="xs muted">Войдите в аккаунт на устройстве или восстановите по коду / файлу / облаку.</div>
        </div>
        <button type="button" class="btn btn-sm btn-secondary" style="flex-shrink:0" data-action="open-modal" data-modal="profiles">Войти</button>
      </div>
      <div class="card stack-sm">
        <div class="grid-2">
          <div class="field"><label>Ваше имя</label><input class="input" type="text" data-ob-field="name" value="${escapeHTML(ob.name)}" placeholder="Атлет" /></div>
          <div class="field"><label>Логин @ (опц.)</label><input class="input" type="text" data-ob-field="username" value="${escapeHTML(ob.username || '')}" placeholder="artem" /></div>
        </div>
        <div class="grid-2">
          <div class="field"><label>PIN-код (4 цифры, опц.)</label><input class="input" type="password" inputmode="numeric" maxlength="4" data-ob-field="pin" value="${escapeHTML(ob.pin || '')}" placeholder="Без PIN" /></div>
          <div class="field"><label>Цвет аватара</label>
            <div class="profile-color-row">
              ${AVATAR_COLORS.map((col) => `<button type="button" class="profile-color-dot ${(ob.avatarColor || '#FF4528') === col ? 'active' : ''}" style="background:${col}" data-action="ob-pick-color" data-val="${col}" aria-label="Цвет ${col}"></button>`).join('')}
            </div>
          </div>
        </div>
        <div class="grid-2">
          <div class="field"><label>Возраст (лет)</label><input class="input" type="number" min="13" max="85" data-ob-field="age" value="${ob.age}" /></div>
          <div class="field"><label>Пол (опц.)</label>
            <select class="select" data-ob-field="gender">
              ${Object.entries(GENDERS).map(([k, v]) => `<option value="${k}" ${ob.gender === k ? 'selected' : ''}>${v}</option>`).join('')}
            </select>
          </div>
        </div>
        ${
          ob.age < 18
            ? '<div class="banner banner-info"><div class="banner-title">Безопасный режим (&lt;18 лет)</div><div class="banner-body">Отключены дефицит калорий, ограничительные диеты и предельные одноповторные попытки.</div></div>'
            : ''
        }
        <div class="grid-2">
          <div class="field"><label>Рост (см)</label><input class="input" type="number" min="130" max="225" data-ob-field="heightCm" value="${ob.heightCm}" /></div>
          <div class="field"><label>Вес (кг)</label><input class="input" type="number" min="35" max="190" data-ob-field="weightKg" value="${ob.weightKg}" /></div>
        </div>
      </div>
    `;
  } else if (step === 1) {
    bodyHTML = `
      <h2 style="margin:0">Опыт и главная цель</h2>
      <div class="card stack-sm">
        <div class="bold small">Опыт силовых тренировок</div>
        ${Object.entries(EXPERIENCE_LEVELS)
          .map(
            ([k, v]) => `
          <div class="list-row" data-action="ob-pick" data-key="experienceLevel" data-val="${k}">
            <div><div class="bold small">${v.name}</div><div class="xs muted">${v.desc}</div></div>
            <span class="badge ${ob.experienceLevel === k ? 'badge-accent' : ''}">${ob.experienceLevel === k ? '✓' : ''}</span>
          </div>
        `
          )
          .join('')}
        <div class="field" style="margin-top:6px"><label>Общая физическая подготовка</label>
          <select class="select" data-ob-field="fitnessLevel">
            ${Object.entries(EXPERIENCE_LEVELS).map(([k, v]) => `<option value="${k}" ${ob.fitnessLevel === k ? 'selected' : ''}>${v.name}</option>`).join('')}
          </select>
        </div>
      </div>
      <div class="card stack-sm">
        <div class="bold small">Основная тренировочная цель</div>
        ${goals
          .map(
            (g) => `
          <div class="list-row" data-action="ob-pick" data-key="primaryGoal" data-val="${g}">
            <span class="small">${TRAINING_GOALS[g]}</span>
            <span class="badge ${ob.primaryGoal === g ? 'badge-accent' : ''}">${ob.primaryGoal === g ? '✓' : ''}</span>
          </div>
        `
          )
          .join('')}
      </div>
    `;
  } else if (step === 2) {
    bodyHTML = `
      <h2 style="margin:0">График тренировок</h2>
      <div class="card stack-md">
        <div class="field"><label>Тренировок в неделю (2–6)</label>
          <div class="row-wrap">
            ${[2, 3, 4, 5, 6].map((d) => `<button type="button" class="chip ${ob.trainingDaysPerWeek === d ? 'active' : ''}" data-action="ob-pick-num" data-key="trainingDaysPerWeek" data-val="${d}">${d} дн.</button>`).join('')}
          </div>
        </div>
        <div class="field"><label>Продолжительность одной тренировки</label>
          <div class="row-wrap">
            ${[40, 50, 60, 75, 90].map((m) => `<button type="button" class="chip ${ob.sessionDurationMinutes === m ? 'active' : ''}" data-action="ob-pick-num" data-key="sessionDurationMinutes" data-val="${m}">${m} мин</button>`).join('')}
          </div>
        </div>
        <div class="field"><label>Предпочтительные дни</label>
          <div class="row-wrap">
            ${DAYS_OF_WEEK.map((d) => `<button type="button" class="chip ${ob.preferredDays.includes(d.id) ? 'active' : ''}" data-action="ob-toggle-arr" data-key="preferredDays" data-val="${d.id}">${d.short}</button>`).join('')}
          </div>
        </div>
      </div>
    `;
  } else if (step === 3) {
    bodyHTML = `
      <h2 style="margin:0">Инвентарь и рабочие веса</h2>
      <div class="card stack-sm">
        <div class="bold small">Доступное оборудование</div>
        <div class="row-wrap">
          ${Object.entries(EQUIPMENT_LIST).map(([k, v]) => `<button type="button" class="chip ${ob.availableEquipment.includes(k) ? 'active' : ''}" data-action="ob-toggle-arr" data-key="availableEquipment" data-val="${k}">${v.name}</button>`).join('')}
        </div>
      </div>
      <div class="card stack-sm">
        <div class="bold small">Текущие рабочие веса (опционально, кг)</div>
        <div class="grid-3">
          <div class="field"><label>Жим лёжа</label><input class="input" type="number" placeholder="60" data-ob-lift="bench_press_barbell" value="${ob.lifts.bench_press_barbell || ''}" /></div>
          <div class="field"><label>Присед</label><input class="input" type="number" placeholder="80" data-ob-lift="back_squat_barbell" value="${ob.lifts.back_squat_barbell || ''}" /></div>
          <div class="field"><label>Тяга</label><input class="input" type="number" placeholder="90" data-ob-lift="conventional_deadlift" value="${ob.lifts.conventional_deadlift || ''}" /></div>
        </div>
      </div>
    `;
  } else if (step === 4) {
    bodyHTML = `
      <h2 style="margin:0">Индивидуальные ограничения</h2>
      <p class="small muted" style="margin:0">Отметьте зоны дискомфорта или перенесённые травмы, чтобы алгоритм исключил избыточную нагрузку.</p>
      <div class="card stack-sm">
        ${Object.entries(INJURY_LIMITATIONS)
          .map(
            ([k, v]) => `
          <div class="list-row" data-action="ob-toggle-arr" data-key="limitations" data-val="${k}">
            <span class="small">${v}</span>
            <span class="badge ${ob.limitations.includes(k) ? 'badge-warning' : ''}">${ob.limitations.includes(k) ? 'Учтено' : 'Нет'}</span>
          </div>
        `
          )
          .join('')}
      </div>
    `;
  } else {
    const p = ob.previewProgram;
    bodyHTML = `
      <h2 style="margin:0">Персональная программа готова</h2>
      ${
        p
          ? `<div class="hero-cover-card" style="min-height:175px">
               <img class="hero-cover-bg" src="${escapeHTML(p.coverImage || './media/programs/cover_fullbody.jpg')}" alt="" />
               <div class="hero-cover-scrim"></div>
               <div class="hero-cover-content">
                 <span class="glass-pill">${p.daysPerWeek} дн/нед • ${p.durationWeeks} недель</span>
                 <div class="bold" style="font-size:19px">${escapeHTML(p.name)}</div>
               </div>
             </div>
             <div class="card small muted">${escapeHTML(p.rationale)}</div>
             ${p.days
               .map(
                 (d) => `
               <div class="card stack-sm">
                 <div class="bold small">${escapeHTML(d.name)}</div>
                 ${d.exercises.map((ex) => `<div class="xs muted">• ${escapeHTML(ex.exerciseName)} — ${ex.workingSets}×${ex.repMin}–${ex.repMax}</div>`).join('')}
               </div>
             `
               )
               .join('')}`
          : ''
      }
    `;
  }

  return `
    <header class="top-header">
      <div>
        <h1 class="top-header-title">Настройка «Атлет»</h1>
        <div class="top-header-sub">Шаг ${step + 1} из ${total}</div>
      </div>
    </header>
    <div style="padding:8px 16px 0;max-width:740px;width:100%;margin:0 auto">
      <div class="progress-track"><div class="progress-fill" style="width:${pct}%"></div></div>
    </div>
    <main class="main-scroll">
      ${bodyHTML}
      <div class="row-between" style="gap:10px;margin-top:6px">
        ${step > 0 ? '<button type="button" class="btn btn-neutral" style="flex:1" data-action="ob-prev">Назад</button>' : ''}
        ${
          step < total - 1
            ? `<button type="button" class="btn btn-primary" style="flex:2" data-action="ob-next">${step === total - 2 ? 'Составить план' : 'Далее'}</button>`
            : '<button type="button" class="btn btn-success" style="flex:2" data-action="ob-finish">Начать тренировки</button>'
        }
      </div>
    </main>
  `;
}

const TAB_ORDER = ['home', 'workouts', 'nutrition', 'progress', 'profile'];

export function getMainHeaderMeta(tab) {
  const titles = {
    home: 'Атлет',
    workouts: 'Тренировки',
    nutrition: 'Питание',
    progress: 'Прогресс',
    profile: 'Профиль'
  };
  const actions = {
    home: '<button type="button" class="lg-pill-btn" data-action="open-modal" data-modal="ai">ИИ-тренер</button>',
    workouts: '<button type="button" class="lg-pill-btn" data-action="open-modal" data-modal="exercises">Упражнения</button>',
    nutrition: '<button type="button" class="lg-pill-btn" data-action="open-modal" data-modal="shopping">Покупки</button>'
  };
  return {
    title: titles[tab] || 'Атлет',
    actionHTML: actions[tab] || '',
    tabIdx: Math.max(0, TAB_ORDER.indexOf(tab))
  };
}

export function renderMainTabContent(ui, state, seed, activeWorkout) {
  const allPrograms = [...state.customPrograms, ...seed.programs];
  const activeProgram = allPrograms.find((p) => p.id === state.activeProgramId) || null;
  const allExercises = [...seed.exercises, ...state.customExercises];
  const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
  const tab = ui.tab;

  if (tab === 'home') return renderHomeTab(ui, state, seed, activeProgram, allExercises);
  if (tab === 'workouts') return renderWorkoutsTab(ui, state, seed, allPrograms, activeProgram, allExercises);
  if (tab === 'nutrition') return renderNutritionTab(ui, state, seed, allFoods);
  if (tab === 'progress') return renderProgressTab(ui, state, activeProgram, allExercises);
  return renderProfileTab(ui, state);
}

export function renderMainApp(ui, state, seed, activeWorkout, { animateMain = true } = {}) {
  const meta = getMainHeaderMeta(ui.tab);
  const content = renderMainTabContent(ui, state, seed, activeWorkout);
  const miniBar = activeWorkout.renderMiniBar();
  const hasMini = Boolean(miniBar);

  return `
    <header class="top-header" id="top-header">
      <div>
        <h1 class="top-header-title" id="top-header-title">${meta.title}</h1>
      </div>
      <div class="row-wrap" id="top-header-actions" style="gap:8px">${meta.actionHTML}</div>
    </header>
    <main id="main-content" class="main-scroll${animateMain ? ' anim-enter' : ''}${hasMini ? ' has-mini-bar' : ''}">
      ${content}
    </main>
    <div id="mini-bar-slot">${miniBar}</div>
    ${renderTabBar(ui.tab)}
  `;
}

function renderTabBar(activeTab) {
  const tabs = [
    { id: 'home', label: 'Главная', icon: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 3 3 10v11h6v-6h6v6h6V10l-9-7z"/></svg>' },
    { id: 'workouts', label: 'Тренировки', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1"><path d="M6 7v10M18 7v10M3 9v6M21 9v6M6 12h12"/></svg>' },
    { id: 'nutrition', label: 'Питание', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1"><path d="M7 3v8a3 3 0 0 0 6 0V3M10 3v18M18 3v18M18 3c2 2 2 6 0 8"/></svg>' },
    { id: 'progress', label: 'Прогресс', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1"><path d="M3 17l6-6 4 4 8-8"/><path d="M17 7h4v4"/></svg>' },
    { id: 'profile', label: 'Профиль', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1"><circle cx="12" cy="8" r="4"/><path d="M4 20c1.5-4 14.5-4 16 0"/></svg>' }
  ];
  const tabIdx = Math.max(0, TAB_ORDER.indexOf(activeTab));
  return `
    <nav class="tab-bar" id="tab-bar" style="--tab-idx:${tabIdx}" aria-label="Основная навигация">
      <div class="tab-indicator" aria-hidden="true"></div>
      ${tabs
        .map(
          (t) => `
        <button type="button" class="tab-btn ${activeTab === t.id ? 'active' : ''}" data-action="switch-tab" data-tab="${t.id}">
          ${t.icon}
          <span>${t.label}</span>
        </button>
      `
        )
        .join('')}
    </nav>
  `;
}

function renderWeekCalendarStrip(state) {
  const today = new Date();
  const mondayOffset = (today.getDay() + 6) % 7;
  const monday = new Date(today);
  monday.setDate(today.getDate() - mondayOffset);
  const todayStr = dayKeyForDate(today);
  const sessionDays = new Set(state.sessions.map((s) => dayKeyForDate(s.finishedAt)));
  const plannedJsDays = new Set(
    (state.profile.preferredDays || []).map((id) => DAYS_OF_WEEK.find((x) => x.id === id)?.jsDay).filter((x) => x !== undefined)
  );

  const items = [];
  for (let i = 0; i < 7; i++) {
    const d = new Date(monday);
    d.setDate(monday.getDate() + i);
    const key = dayKeyForDate(d);
    const isToday = key === todayStr;
    let dotCls = '';
    if (sessionDays.has(key)) dotCls = 'done';
    else if (plannedJsDays.has(d.getDay())) dotCls = key >= todayStr ? 'planned' : 'missed';

    items.push(`
      <button type="button" class="week-day-pill ${isToday ? 'today' : ''}" data-action="open-modal" data-modal="history">
        <span class="xs muted">${DAYS_OF_WEEK[i].short}</span>
        <span class="small bold mono">${d.getDate()}</span>
        <span class="week-day-dot ${dotCls}"></span>
      </button>
    `);
  }
  return `<div class="week-cal-strip">${items.join('')}</div>`;
}

function renderHomeTab(ui, state, seed, activeProgram, allExercises) {
  const isStandalone = window.matchMedia('(display-mode: standalone)').matches || window.navigator.standalone === true;
  const hour = new Date().getHours();
  const greeting = hour < 12 ? 'Доброе утро' : hour < 18 ? 'Добрый день' : 'Добрый вечер';
  const profile = state.profile;
  const isMinor = Number(profile.age) < 18;
  const exById = Object.fromEntries(allExercises.map((e) => [e.id, e]));

  const weekCutoff = Date.now() - 7 * 86400000;
  const weekSessions = state.sessions.filter((s) => new Date(s.finishedAt).getTime() >= weekCutoff);
  const weekTonnage = Math.round(weekSessions.reduce((acc, s) => acc + (s.totalVolumeKg || 0), 0));
  const plannedPerWeek = activeProgram?.daysPerWeek || profile.trainingDaysPerWeek;
  const adherence = Math.round(StrengthMetricsCalculator.adherencePercent(state.sessions, plannedPerWeek));
  const weeklyVolumeMap = StrengthMetricsCalculator.weeklySetsByMuscle(state.sessions);

  const latestPR = state.personalRecords[0];
  const latestPREx = latestPR ? exById[latestPR.exerciseId] : null;

  const todayKey = dayKeyForDate();
  const todayEntries = state.nutritionEntries.filter((n) => n.dateDayKey === todayKey);
  const targets = NutritionCalculator.calculateTargets(profile, state.settings.showCaloriesForAdult);
  const totKcal = todayEntries.reduce((a, e) => a + (e.kcal || 0), 0);
  const totP = todayEntries.reduce((a, e) => a + (e.protein || 0), 0);
  const totF = todayEntries.reduce((a, e) => a + (e.fat || 0), 0);
  const totC = todayEntries.reduce((a, e) => a + (e.carbs || 0), 0);

  const nextDayIndex = activeProgram && activeProgram.days.length ? state.sessions.length % activeProgram.days.length : 0;
  const nextDay = activeProgram?.days[nextDayIndex];
  const curWeek = activeProgram ? (state.cycleWeeksByProgram[activeProgram.id] || 1) : 1;
  const presc = activeProgram ? PeriodizationEngine.prescription(activeProgram.periodizationType, curWeek, activeProgram.durationWeeks, isMinor) : null;
  const coverSrc = activeProgram?.coverImage || './media/programs/cover_fullbody.jpg';

  const exThumbsHTML = nextDay
    ? `<div class="hero-ex-strip">
        ${nextDay.exercises
          .map((ex) => {
            const cat = exById[ex.exerciseId];
            const src = cat?.startImage;
            const title = cat?.name || ex.exerciseName || '';
            return src
              ? `<div class="hero-ex-thumb" data-action="open-ex-detail" data-id="${escapeHTML(ex.exerciseId)}"><img src="${escapeHTML(src)}" alt="" loading="lazy" decoding="async" /><span>${escapeHTML(title)}</span></div>`
              : '';
          })
          .join('')}
      </div>`
    : '';

  return `
    <div class="row-between">
      <div>
        <div class="bold" style="font-size:22px;letter-spacing:-0.02em">${escapeHTML(greeting)}, ${escapeHTML(profile.name)}</div>
        <div class="xs muted">${escapeHTML(TRAINING_GOALS[profile.primaryGoal] || '')}</div>
      </div>
      <span class="badge badge-accent">${state.sessions.length} трен.</span>
    </div>

    ${
      !isStandalone && !state.settings.hideInstallBanner
        ? `<div class="banner banner-info">
             <div class="row-between">
               <span class="banner-title">Установите на экран «Домой» iPhone</span>
               <button type="button" class="btn btn-sm btn-neutral" style="min-height:26px;padding:2px 8px" data-action="hide-install-banner">✕</button>
             </div>
             <div class="banner-body">В Safari нажмите <b>«Поделиться»</b> → <b>«На экран „Домой“»</b> для полноэкранного запуска и работы без сети.</div>
           </div>`
        : ''
    }

    ${
      state.activeDraft
        ? `<div class="card stack-sm" style="border-color:var(--success)">
             <div class="row-between">
               <span class="bold" style="color:var(--success)">Незавершённая тренировка</span>
               <span class="badge badge-success">Автосохранение</span>
             </div>
             <div class="small">${escapeHTML(state.activeDraft.dayName)}</div>
             <button type="button" class="btn btn-success btn-block" data-aw-action="open">Вернуться к тренировке</button>
           </div>`
        : ''
    }

    <!-- Hero Upcoming Workout Card -->
    <div class="hero-cover-card">
      <img class="hero-cover-bg" src="${escapeHTML(coverSrc)}" alt="" fetchpriority="high" />
      <div class="hero-cover-scrim"></div>
      <div class="hero-cover-content">
        ${
          activeProgram && nextDay
            ? `
          <div class="row-between" style="flex-wrap:nowrap">
            <span class="glass-pill glass-pill-trunc">${escapeHTML(activeProgram.name)}</span>
            <span class="glass-pill">Неделя ${curWeek}/${activeProgram.durationWeeks}</span>
          </div>
          <div>
            <div class="bold" style="font-size:21px;letter-spacing:-0.02em">${escapeHTML(nextDay.name)}</div>
            <div class="xs" style="color:rgba(255,255,255,0.78)">${escapeHTML(presc.phaseName)} • ${nextDay.exercises.length} упражнений</div>
          </div>
          ${exThumbsHTML}
          <button type="button" class="btn btn-primary btn-block" data-action="start-day" data-prog="${escapeHTML(activeProgram.id)}" data-day="${nextDayIndex}">▶ Начать тренировку</button>
        `
            : `
          <span class="glass-pill">Свободный режим</span>
          <div class="bold" style="font-size:20px">Готовы к тренировке?</div>
          <div class="grid-2">
            <button type="button" class="btn btn-primary" data-action="start-free">▶ Старт</button>
            <button type="button" class="btn btn-neutral" style="background:rgba(255,255,255,0.18);color:#fff" data-action="open-modal" data-modal="autogen">Авто-план</button>
          </div>
        `
        }
      </div>
    </div>

    <!-- Interactive 7-day Calendar Strip -->
    <div class="section-header">
      <h2>Неделя и календарь</h2>
      <button type="button" class="btn btn-sm btn-secondary" style="min-height:28px;padding:4px 10px" data-action="open-modal" data-modal="history">Весь календарь</button>
    </div>
    ${renderWeekCalendarStrip(state)}

    <!-- Weekly Progress Rings -->
    <div class="grid-2">
      <div class="card ring-tile">
        ${renderProgressRingSVG(weekSessions.length, plannedPerWeek, {
          color: 'var(--accent)',
          size: 52,
          label: `${weekSessions.length} из ${plannedPerWeek}`,
          sublabel: `Тоннаж: ${weekTonnage} кг`
        })}
      </div>
      <div class="card ring-tile">
        ${renderProgressRingSVG(adherence, 100, {
          color: 'var(--success)',
          size: 52,
          label: 'Дисциплина',
          sublabel: 'За 4 недели'
        })}
      </div>
    </div>

    <!-- Latest Strength Achievement Card -->
    <div class="card row-between" style="cursor:pointer" data-action="switch-tab" data-tab="progress">
      <div class="row-wrap" style="gap:12px;flex:1;min-width:0">
        ${
          latestPREx?.startImage
            ? `<div class="ex-thumb-box img-frame" style="flex:0 0 64px;height:48px"><img src="${escapeHTML(latestPREx.startImage)}" alt="" loading="lazy" decoding="async" /></div>`
            : `<div class="icon-btn" style="width:48px;height:48px;font-size:20px">🏆</div>`
        }
        <div style="min-width:0">
          <div class="xs bold" style="color:var(--warning)">ПОСЛЕДНИЙ РЕКОРД</div>
          <div class="bold small">${latestPR ? `${escapeHTML(latestPR.exerciseName)}` : 'Пока нет личных рекордов'}</div>
          <div class="xs muted">${latestPR ? `${formatWeight(latestPR.weightKg)} кг × ${latestPR.reps} повт.` : 'Выполните первую тренировку с весами'}</div>
        </div>
      </div>
      <span class="badge">→</span>
    </div>

    <!-- Interactive Anatomical Load Map -->
    <div class="card stack-sm">
      <div class="row-between">
        <span class="bold">Нагрузка на мышцы (7 дн.)</span>
        ${ui.selectedMuscle ? `<span class="xs bold" style="color:var(--accent)">${MUSCLE_GROUPS[ui.selectedMuscle]?.short}: ${Math.round(weeklyVolumeMap[ui.selectedMuscle] || 0)} подх.</span>` : ''}
      </div>
      ${renderMuscleMap({ mode: 'volume', volumeMap: weeklyVolumeMap, selectedMuscle: ui.selectedMuscle, side: ui.mapSide, gender: state.profile.gender })}
    </div>

    <!-- Nutrition Donut Summary -->
    <div class="card stack-sm">
      <div class="row-between">
        <span class="bold">Питание сегодня</span>
        <button type="button" class="btn btn-sm btn-secondary" data-action="switch-tab" data-tab="nutrition">Дневник</button>
      </div>
      ${renderMacroDonutSVG({
        protein: totP,
        fat: totF,
        carbs: totC,
        kcal: totKcal,
        targetKcal: targets.targetKcal,
        isMinor: targets.isMinorSafeMode
      })}
    </div>
  `;
}

function renderWorkoutsTab(ui, state, seed, allPrograms, activeProgram, allExercises) {
  const exById = Object.fromEntries(allExercises.map((e) => [e.id, e]));
  return `
    <button type="button" class="btn btn-primary btn-block" data-action="start-free">⚡ Быстрая свободная тренировка</button>
    <div class="grid-2">
      <button type="button" class="btn btn-secondary" data-action="open-modal" data-modal="autogen">✨ Авто-подбор</button>
      <button type="button" class="btn btn-secondary" data-action="open-builder">🛠 Своя программа</button>
    </div>

    ${
      activeProgram
        ? `<div class="section-header"><h2>Активная программа</h2></div>
           <div class="program-cover-card" data-action="open-program" data-id="${escapeHTML(activeProgram.id)}">
             <img src="${escapeHTML(activeProgram.coverImage || './media/programs/cover_fullbody.jpg')}" alt="" loading="lazy" />
             <div class="scrim"></div>
             <div class="content">
               <div class="row-between">
                 <span class="glass-pill">Активна • Неделя ${state.cycleWeeksByProgram[activeProgram.id] || 1}/${activeProgram.durationWeeks}</span>
                 <span class="glass-pill">${activeProgram.daysPerWeek} дн/нед</span>
               </div>
               <div class="bold" style="font-size:18px">${escapeHTML(activeProgram.name)}</div>
             </div>
           </div>
           <div class="card stack-sm">
             ${activeProgram.days
               .map(
                 (d, idx) => `
               <div class="row-between" style="padding:4px 0">
                 <div class="row-wrap" style="gap:10px;flex:1;min-width:0">
                   ${
                     d.exercises[0] && exById[d.exercises[0].exerciseId]?.startImage
                       ? `<div class="ex-thumb-box img-frame" style="flex:0 0 56px;height:42px"><img src="${escapeHTML(exById[d.exercises[0].exerciseId].startImage)}" alt="" loading="lazy" /></div>`
                       : ''
                   }
                   <div style="min-width:0">
                     <div class="small bold">${escapeHTML(d.name)}</div>
                     <div class="xs muted">${d.exercises.length} упражнений</div>
                   </div>
                 </div>
                 <button type="button" class="btn btn-sm btn-primary" data-action="start-day" data-prog="${escapeHTML(activeProgram.id)}" data-day="${idx}">Старт</button>
               </div>
             `
               )
               .join('')}
           </div>`
        : ''
    }

    <div class="section-header"><h2>Библиотеки и конструкторы</h2></div>
    <div class="grid-2">
      <div class="program-cover-card" style="height:126px" data-action="open-modal" data-modal="programs">
        <img src="./media/programs/cover_hypertrophy.jpg" alt="" loading="lazy" />
        <div class="scrim"></div>
        <div class="content">
          <div class="bold">Программы (${seed.programs.length})</div>
          <div class="xs" style="color:rgba(255,255,255,0.8)">На 4, 6, 8 и 12 недель</div>
        </div>
      </div>
      <div class="program-cover-card" style="height:126px" data-action="open-modal" data-modal="exercises">
        <img src="./media/programs/cover_dumbbells.jpg" alt="" loading="lazy" />
        <div class="scrim"></div>
        <div class="content">
          <div class="bold">Упражнения (${allExercises.length})</div>
          <div class="xs" style="color:rgba(255,255,255,0.8)">Техника и анатомия</div>
        </div>
      </div>
    </div>

    <div class="grid-2">
      <button type="button" class="card stack-sm" style="text-align:left;cursor:pointer" data-action="open-modal" data-modal="history">
        <div class="bold small">📅 Дневник и календарь</div>
        <div class="xs muted">${state.sessions.length} тренировок</div>
      </button>
      <label class="card stack-sm" style="text-align:left;cursor:pointer">
        <div class="bold small">📥 Импорт программы</div>
        <div class="xs muted">Загрузить JSON</div>
        <input type="file" accept="application/json" style="display:none" data-action="import-program-file" />
      </label>
    </div>

    ${
      state.customPrograms.length
        ? `<div class="section-header"><h2>Мои программы</h2></div>
           ${state.customPrograms
             .map(
               (p) => `
             <div class="program-cover-card" style="height:128px" data-action="open-program" data-id="${escapeHTML(p.id)}">
               <img src="${escapeHTML(p.coverImage || './media/programs/cover_classic_split.jpg')}" alt="" loading="lazy" />
               <div class="scrim"></div>
               <div class="content">
                 <div class="row-between"><span class="bold">${escapeHTML(p.name)}</span>${state.activeProgramId === p.id ? '<span class="glass-pill">Активна</span>' : ''}</div>
                 <div class="xs" style="color:rgba(255,255,255,0.8)">${p.daysPerWeek} дн/нед • ${p.durationWeeks} нед.</div>
               </div>
             </div>
           `
             )
             .join('')}`
        : ''
    }
  `;
}

function renderNutritionTab(ui, state, seed, allFoods) {
  const profile = state.profile;
  const targets = NutritionCalculator.calculateTargets(profile, state.settings.showCaloriesForAdult);
  const showCal = !targets.isMinorSafeMode && state.settings.showCaloriesForAdult;
  const dateKey = ui.diaryDateKey;
  const entries = state.nutritionEntries.filter((e) => e.dateDayKey === dateKey);
  const waterMl = state.waterByDay[dateKey] || 0;

  const totKcal = entries.reduce((a, e) => a + e.kcal, 0);
  const totP = entries.reduce((a, e) => a + e.protein, 0);
  const totF = entries.reduce((a, e) => a + e.fat, 0);
  const totC = entries.reduce((a, e) => a + e.carbs, 0);
  const totFib = entries.reduce((a, e) => a + (e.fiber || 0), 0);

  const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
  const featuredRecipes = allRecipes.slice(0, 4);
  const recById = new Map(allRecipes.map((r) => [r.id, r]));
  const recentRecipes = (state.recentCookedRecipes || [])
    .map((x) => recById.get(x.recipeId))
    .filter(Boolean)
    .slice(0, 6);
  const quickFoods = PopularFoodsTracker.getQuickFoods(state, allFoods, 8);
  const savedVision = (state.savedRecognizedDishes || []).slice(0, 4);

  return `
    <!-- AI Food Vision Hero Banner -->
    <div class="vision-hero-banner">
      <div class="row-between" style="position:relative;z-index:1">
        <div>
          <div class="xs bold" style="color:rgba(255,255,255,0.72);text-transform:uppercase;letter-spacing:0.06em">Умный учёт питания</div>
          <div style="font-size:19px;font-weight:900;margin-top:2px">Оценка блюда по фото</div>
        </div>
        <button type="button" class="lg-pill-btn accent" data-action="open-food-vision">📷 Распознать блюдо</button>
      </div>
      <div class="xs" style="color:rgba(255,255,255,0.78);position:relative;z-index:1">
        Мультимодельный офлайн-ИИ определяет состав, способ готовки и диапазон точности; доступно 1 060+ рецептов и пошаговая готовка.
      </div>
      <div class="row-wrap" style="gap:7px;position:relative;z-index:1">
        <button type="button" class="lg-pill-btn" style="background:rgba(255,255,255,0.22);color:#fff;border-color:rgba(255,255,255,0.30);font-size:12px;min-height:32px;padding:4px 10px" data-action="open-modal" data-modal="recipe-advisor">🧑‍🍳 ИИ-шеф</button>
        <button type="button" class="lg-pill-btn" style="background:rgba(255,255,255,0.16);color:#fff;border-color:rgba(255,255,255,0.24);font-size:12px;min-height:32px;padding:4px 10px" data-action="open-modal" data-modal="fridge">🧊 Холодильник${state.fridgeItems?.length ? ` (${state.fridgeItems.length})` : ''}</button>
        <button type="button" class="lg-pill-btn" style="background:rgba(255,255,255,0.14);color:#fff;border-color:rgba(255,255,255,0.22);font-size:12px;min-height:32px;padding:4px 10px" data-action="open-modal" data-modal="label-scan">🏷 Этикетка</button>
        <button type="button" class="lg-pill-btn" style="background:rgba(255,255,255,0.14);color:#fff;border-color:rgba(255,255,255,0.22);font-size:12px;min-height:32px;padding:4px 10px" data-action="open-modal" data-modal="text-meal">✍️ Текстом</button>
        <button type="button" class="lg-pill-btn" style="background:rgba(255,255,255,0.14);color:#fff;border-color:rgba(255,255,255,0.22);font-size:12px;min-height:32px;padding:4px 10px" data-action="open-modal" data-modal="barcode">📷 Штрихкод</button>
      </div>
    </div>

    <div class="card stack-sm">
      <div class="bold">${escapeHTML(targets.headlineNote)}</div>
      <div class="xs muted">${escapeHTML(targets.detailedGuidance)}</div>
      ${targets.isMinorSafeMode ? targets.teenChecklist.map((t) => `<div class="xs">✓ ${escapeHTML(t)}</div>`).join('') : ''}
    </div>

    <!-- Macro Donut Card -->
    <div class="card stack-sm">
      <div class="row-between">
        <span class="bold">Дневная сводка</span>
        <input type="date" class="input" style="width:auto;min-height:34px;padding:4px 8px;font-size:12px" value="${escapeHTML(dateKey)}" data-action="set-diary-date" />
      </div>
      ${renderMacroDonutSVG({
        protein: totP,
        fat: totF,
        carbs: totC,
        kcal: totKcal,
        targetKcal: targets.targetKcal,
        isMinor: targets.isMinorSafeMode
      })}
      ${
        !targets.isMinorSafeMode
          ? `${macroProgress('Белки', totP, targets.proteinGrams, 'green')}
             ${macroProgress('Жиры', totF, targets.fatGrams, 'amber')}
             ${macroProgress('Углеводы', totC, targets.carbsGrams, 'blue')}
             ${macroProgress('Клетчатка', totFib, targets.fiberGrams, '')}`
          : `<div class="xs muted">Клетчатка: ${Math.round(totFib)} / ${targets.fiberGrams} г</div>`
      }
    </div>

    <!-- Quick Popular & Saved Strip -->
    ${
      quickFoods.length || savedVision.length
        ? `<div class="stack-sm">
             <div class="section-header"><h2>Быстрое добавление</h2><button type="button" class="btn btn-sm btn-neutral" style="min-height:26px;padding:2px 9px" data-action="open-create-recipe">+ Своё блюдо</button></div>
             <div class="popular-strip">
               ${savedVision
                 .map(
                   (d) => `
                 <button type="button" class="popular-chip" data-action="open-saved-vision" data-id="${escapeHTML(d.id)}">
                   <span class="xs bold" style="color:var(--accent)">★ Сохранённое</span>
                   <span class="small bold" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(d.dishName)}</span>
                   <span class="xs muted">${d.totalGrams} г • Б ${Math.round(d.totals?.protein || 0)} г</span>
                 </button>
               `
                 )
                 .join('')}
               ${quickFoods
                 .map(
                   (qf) => `
                 <button type="button" class="popular-chip" data-action="quick-log-popular" data-key="${escapeHTML(qf.key)}">
                   <span class="xs muted">+ ${qf.lastGrams} г</span>
                   <span class="small bold" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(qf.title)}</span>
                   <span class="xs muted">${showCal && qf.lastPer100 ? `${Math.round((qf.lastPer100.kcal * qf.lastGrams) / 100)} ккал • ` : ''}${qf.lastPer100 ? `Б ${Math.round((qf.lastPer100.protein * qf.lastGrams) / 100)} г` : ''}</span>
                 </button>
               `
                 )
                 .join('')}
             </div>
           </div>`
        : ''
    }

    <!-- Water Widget -->
    <div class="card stack-sm">
      <div class="row-between">
        <span class="bold" style="color:var(--info)">💧 Вода</span>
        <span class="small bold mono">${waterMl} / ${targets.waterMilliliters} мл</span>
      </div>
      <div class="progress-track"><div class="progress-fill blue" style="width:${Math.min(100, Math.round((waterMl / targets.waterMilliliters) * 100))}%"></div></div>
      <div class="row-wrap">
        <button type="button" class="btn btn-sm btn-neutral" data-action="add-water" data-delta="250">+250 мл</button>
        <button type="button" class="btn btn-sm btn-neutral" data-action="add-water" data-delta="500">+500 мл</button>
        ${waterMl >= 250 ? '<button type="button" class="btn btn-sm btn-neutral" data-action="add-water" data-delta="-250">−250 мл</button>' : ''}
      </div>
    </div>

    <!-- Recently Cooked Strip -->
    ${
      recentRecipes.length
        ? `<div class="stack-sm">
             <div class="section-header"><h2>Недавно приготовленные</h2></div>
             <div class="popular-strip">
               ${recentRecipes
                 .map(
                   (r) => `
                 <button type="button" class="popular-chip" data-action="open-recipe-detail" data-id="${escapeHTML(r.id)}">
                   <span class="xs bold" style="color:var(--success)">✓ Готовили</span>
                   <span class="small bold" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(r.name)}</span>
                   <span class="xs muted">${r.prepTimeMinutes} мин • Б ${Math.round(r.proteinPerServing)} г</span>
                 </button>`
                 )
                 .join('')}
             </div>
           </div>`
        : ''
    }

    <!-- 20 Recipe Categories Scroll Strip -->
    <div class="section-header">
      <h2>Блюда и рецепты (${allRecipes.length})</h2>
      <button type="button" class="btn btn-sm btn-secondary" style="min-height:28px;padding:4px 10px" data-action="open-modal" data-modal="recipes">Все (${allRecipes.length})</button>
    </div>
    <div class="cat-scroll-strip">
      ${FEATURED_RECIPE_CATEGORIES.map((cat) => `<button type="button" class="cat-pill-card" data-action="open-recipe-cat" data-cat="${cat}">${RECIPE_CATEGORIES[cat] || cat}</button>`).join('')}
    </div>

    <!-- Featured Recipes Showcase -->
    <div class="recipe-grid">
      ${featuredRecipes
        .map(
          (r) => `
        <div class="recipe-photo-card" data-action="open-recipe-detail" data-id="${escapeHTML(r.id)}">
          <div class="recipe-photo-wrap img-frame">
            <img src="${escapeHTML(r.dishImage || './media/recipes/dish_chicken_buckwheat.jpg')}" alt="${escapeHTML(r.name)}" loading="lazy" decoding="async" />
            <div class="recipe-photo-overlay">
              <span class="glass-pill">⏱ ${r.prepTimeMinutes}м</span>
              <span class="glass-pill">Б ${Math.round(r.proteinPerServing)}г</span>
            </div>
          </div>
          <div class="recipe-card-body">
            <div class="small bold" style="display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden">${escapeHTML(r.name)}</div>
            <div class="xs muted">${showCal ? `${Math.round(r.kcalPerServing)} ккал • ` : ''}У ${Math.round(r.carbsPerServing)} г</div>
          </div>
        </div>
      `
        )
        .join('')}
    </div>

    <div class="grid-2">
      <button type="button" class="btn btn-secondary" data-action="open-modal" data-modal="mealplan">🗓 Авто-рацион</button>
      <button type="button" class="btn btn-neutral" data-action="open-modal" data-modal="shopping">🛒 Покупки (${state.shoppingList.length})</button>
    </div>

    <!-- Meal Slots -->
    <div class="section-header"><h2>Приёмы пищи</h2></div>
    ${Object.entries(MEAL_SLOTS)
      .map(([slotKey, slotName]) => {
        const slotEntries = entries.filter((e) => e.mealSlot === slotKey);
        const slotMeta = {
          breakfast: { cls: 'warning', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/></svg>' },
          lunch: { cls: 'accent', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M7 3v8a3 3 0 0 0 6 0V3M10 3v18M18 3v18"/></svg>' },
          dinner: { cls: 'purple', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z"/></svg>' },
          snack: { cls: 'success', icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 3c4 0 7 3 7 8 0 6-3 10-7 10S5 17 5 11c0-5 3-8 7-8z"/><path d="M12 3c1-2 3-2 4-2"/></svg>' }
        }[slotKey] || { cls: 'info', icon: '' };
        const slotKcal = Math.round(slotEntries.reduce((a, e) => a + (e.kcal || 0), 0));
        const slotProt = Math.round(slotEntries.reduce((a, e) => a + (e.protein || 0), 0));
        return `
        <div class="card stack-sm">
          <div class="row-between">
            <div style="display:flex;align-items:center;gap:10px;min-width:0">
              <span class="icon-badge ${slotMeta.cls}">${slotMeta.icon}</span>
              <div style="min-width:0">
                <div class="bold small">${slotName}</div>
                ${slotEntries.length ? `<div class="xs muted">${showCal ? `${slotKcal} ккал` : `Б ${slotProt} г`}</div>` : ''}
              </div>
            </div>
            <div class="row-wrap" style="gap:6px;flex-shrink:0">
              <button type="button" class="btn btn-sm btn-neutral" data-action="copy-yesterday-meal" data-slot="${slotKey}" title="Копировать вчерашний">📋</button>
              <button type="button" class="btn btn-sm btn-secondary" data-action="open-add-food" data-slot="${slotKey}">+ Добавить</button>
            </div>
          </div>
          ${
            slotEntries.length === 0
              ? '<div class="xs muted">Пока пусто</div>'
              : slotEntries
                  .map(
                    (e) => `
                <div class="row-between" style="padding:4px 0">
                  <div>
                    <div class="small bold">${escapeHTML(e.itemName)}</div>
                    <div class="xs muted">${Math.round(e.grams)} г ${showCal ? `• ${Math.round(e.kcal)} ккал ` : ''}• Б ${Math.round(e.protein)} Ж ${Math.round(e.fat)} У ${Math.round(e.carbs)}</div>
                  </div>
                  <button type="button" class="icon-btn xs" data-action="del-food-entry" data-id="${escapeHTML(e.id)}">✕</button>
                </div>
              `
                  )
                  .join('')
          }
        </div>
      `;
      })
      .join('')}

    <div class="xs muted">База: ${allFoods.length} продуктов • ${allRecipes.length} блюд • Open Food Facts / USDA FDC.</div>
  `;
}

function macroProgress(label, cur, goal, colorCls) {
  const pct = Math.min(100, Math.round((cur / Math.max(1, goal)) * 100));
  return `
    <div>
      <div class="row-between xs"><span class="bold">${label}</span><span class="mono muted">${Math.round(cur)} / ${Math.round(goal)} г</span></div>
      <div class="progress-track"><div class="progress-fill ${colorCls}" style="width:${pct}%"></div></div>
    </div>
  `;
}

function renderProgressTab(ui, state, activeProgram, allExercises) {
  const sessions = state.sessions;
  const weekCutoff = Date.now() - 7 * 86400000;
  const monthCutoff = Date.now() - 30 * 86400000;
  const weekCount = sessions.filter((s) => new Date(s.finishedAt).getTime() >= weekCutoff).length;
  const monthCount = sessions.filter((s) => new Date(s.finishedAt).getTime() >= monthCutoff).length;
  const adherence = Math.round(StrengthMetricsCalculator.adherencePercent(sessions, activeProgram?.daysPerWeek || state.profile.trainingDaysPerWeek));
  const totalTonnage = Math.round(sessions.reduce((a, s) => a + (s.totalVolumeKg || 0), 0));
  const weeklyVolumeMap = StrengthMetricsCalculator.weeklySetsByMuscle(sessions);

  const tonnagePoints = [...sessions]
    .slice(0, 10)
    .reverse()
    .map((s) => ({
      label: new Date(s.finishedAt).toLocaleDateString('ru-RU', { day: '2-digit', month: '2-digit' }),
      value: Math.round(s.totalVolumeKg || 0)
    }));

  const weightPoints = [...state.bodyMeasurements]
    .slice(-15)
    .map((m) => ({
      label: new Date(m.date).toLocaleDateString('ru-RU', { day: '2-digit', month: '2-digit' }),
      value: m.weightKg
    }));

  const performedMap = {};
  for (const s of sessions) {
    for (const ex of s.exercises || []) {
      if (!ex.isSkipped) performedMap[ex.exerciseId] = ex.exerciseName;
    }
  }
  const performedList = Object.entries(performedMap);
  const selectedExId = ui.analyticsExerciseId && performedMap[ui.analyticsExerciseId] ? ui.analyticsExerciseId : performedList[0]?.[0] || '';
  const exPoints = [];
  if (selectedExId) {
    for (const s of [...sessions].reverse()) {
      const found = (s.exercises || []).find((e) => e.exerciseId === selectedExId && !e.isSkipped);
      if (!found) continue;
      const done = (found.sets || []).filter((st) => st.isCompleted && st.setType !== 'warmup');
      if (!done.length) continue;
      const best = done.reduce((a, b) => (b.weightKg > a.weightKg ? b : a), done[0]);
      exPoints.push({
        label: new Date(s.finishedAt).toLocaleDateString('ru-RU', { day: '2-digit', month: '2-digit' }),
        weight: best.weightKg,
        e1rm: StrengthMetricsCalculator.estimated1RM(best.weightKg, best.reps).averageKg
      });
    }
  }

  return `
    <div class="grid-2">
      <div class="metric-tile"><span class="metric-label">За 7 дней</span><span class="metric-val">${weekCount} трен.</span><span class="metric-sub">За 30 дн: ${monthCount}</span></div>
      <div class="metric-tile"><span class="metric-label">Соблюдение плана</span><span class="metric-val">${adherence}%</span><span class="metric-sub">за 4 недели</span></div>
      <div class="metric-tile"><span class="metric-label">Общий тоннаж</span><span class="metric-val">${totalTonnage} кг</span><span class="metric-sub">Сессий: ${sessions.length}</span></div>
      <div class="metric-tile"><span class="metric-label">Рекорды</span><span class="metric-val">${state.personalRecords.length}</span><span class="metric-sub">${escapeHTML(state.personalRecords[0]?.exerciseName || 'Пока нет')}</span></div>
    </div>

    <div class="card stack-sm">
      <div class="row-between">
        <span class="bold">Карта нагрузки по мышцам</span>
        ${ui.selectedMuscle ? `<span class="xs bold" style="color:var(--accent)">${MUSCLE_GROUPS[ui.selectedMuscle]?.short}: ${Math.round(weeklyVolumeMap[ui.selectedMuscle] || 0)} подх.</span>` : ''}
      </div>
      ${renderMuscleMap({ mode: 'volume', volumeMap: weeklyVolumeMap, selectedMuscle: ui.selectedMuscle, side: ui.mapSide, gender: state.profile.gender })}
    </div>

    <div class="card stack-sm">
      <div class="bold">Тренировочный тоннаж</div>
      ${renderBarChartSVG(tonnagePoints, { color: 'var(--accent)', unit: 'кг' })}
    </div>

    <div class="card stack-sm">
      <div class="bold">Аналитика по упражнению</div>
      ${
        performedList.length === 0
          ? '<div class="small muted">Завершите первую тренировку для статистики по упражнениям.</div>'
          : `
        <select class="select" data-action="select-analytics-ex">
          ${performedList.map(([id, name]) => `<option value="${escapeHTML(id)}" ${id === selectedExId ? 'selected' : ''}>${escapeHTML(name)}</option>`).join('')}
        </select>
        ${
          exPoints.length
            ? `<div class="grid-2">
                 <div class="metric-tile"><span class="metric-label">Последний макс. вес</span><span class="metric-val">${formatWeight(exPoints[exPoints.length - 1].weight)} кг</span></div>
                 <div class="metric-tile"><span class="metric-label">Расчётный 1ПМ*</span><span class="metric-val">${formatWeight(exPoints[exPoints.length - 1].e1rm)} кг</span></div>
               </div>
               <div class="xs muted">*Оценка по Epley/Brzycki, не является фактическим 1ПМ.</div>
               ${renderLineChartSVG(exPoints.map((p) => ({ label: p.label, value: p.weight })), { color: 'var(--accent)', unit: 'кг' })}`
            : ''
        }
      `
      }
    </div>

    <div class="card stack-sm">
      <div class="row-between">
        <span class="bold">Вес тела</span>
        <button type="button" class="btn btn-sm btn-secondary" data-action="open-modal" data-modal="weight">+ Записать</button>
      </div>
      ${
        weightPoints.length >= 2
          ? renderLineChartSVG(weightPoints, { color: 'var(--success)', unit: 'кг' })
          : `<div class="small muted">Текущий вес: ${formatWeight(state.profile.weightKg)} кг. Добавьте 2+ замера для графика.</div>`
      }
    </div>
  `;
}

function renderProfileTab(ui, state) {
  const p = state.profile;
  const initial = escapeHTML((p.name || 'А').trim().charAt(0).toUpperCase() || 'А');
  const hM = Math.max(1, (Number(p.heightCm) || 175) / 100);
  const bmi = (Number(p.weightKg) / (hM * hM)).toFixed(1);
  const prot = ui.protectionStatus || {};
  const layersCount = [prot.hasLocalStorage !== false, prot.hasIndexedDB, prot.hasVaultCache].filter(Boolean).length || 1;
  return `
    <div class="card stack-sm">
      <div class="row-between">
        <div style="display:flex;align-items:center;gap:12px;min-width:0">
          <div class="avatar-monogram" style="background:${escapeHTML(p.avatarColor || 'var(--accent)')}">${initial}</div>
          <div style="min-width:0">
            <div class="bold" style="font-size:20px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(p.name)}</div>
            <div class="xs muted">@${escapeHTML(p.username || 'atlet')} · v${APP_VERSION}</div>
            <div class="xs bold" style="color:var(--accent);margin-top:2px">${escapeHTML(TRAINING_GOALS[p.primaryGoal] || '')}</div>
          </div>
        </div>
        <button type="button" class="btn btn-sm btn-secondary" style="flex-shrink:0" data-action="open-modal" data-modal="edit-profile">Изменить</button>
      </div>
      <div class="row-wrap" style="gap:6px">
        <span class="badge">${p.age} лет</span>
        <span class="badge">${Math.round(p.heightCm)} см</span>
        <span class="badge">${formatWeight(p.weightKg)} кг</span>
        <span class="badge badge-info">ИМТ ${bmi}</span>
      </div>
    </div>

    <div class="card profile-shield-card stack-sm">
      <div class="row-between">
        <div class="bold small">Аккаунт и сохранность прогресса</div>
        <span class="quality-pill ok">✓ ${layersCount}/3 слоя</span>
      </div>
      <div class="quality-pill-row">
        <span class="quality-pill ${prot.hasIndexedDB ? 'ok' : ''}">IndexedDB ${prot.hasIndexedDB ? '✓' : '…'}</span>
        <span class="quality-pill ${prot.hasVaultCache ? 'ok' : ''}">Vault-кэш ${prot.hasVaultCache ? '✓' : '…'}</span>
        <span class="quality-pill">Снимков: ${prot.snapshotsCount ?? 0}</span>
        <span class="quality-pill">Профилей: ${prot.accountsCount || 1}</span>
        ${prot.persistenceGranted ? '<span class="quality-pill ok">Persistent ✓</span>' : ''}
      </div>
      <div class="grid-2">
        <button type="button" class="btn btn-sm btn-secondary" data-action="open-modal" data-modal="profiles">👤 Сменить / Создать</button>
        <button type="button" class="btn btn-sm btn-primary" data-action="open-modal" data-modal="profile-sync">🔐 Код / Снимки</button>
      </div>
    </div>

    <div class="card stack-sm" style="padding:4px 14px">
      <div class="list-row" data-action="open-modal" data-modal="ai">
        <span style="display:flex;align-items:center;gap:10px"><span class="icon-badge purple"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 3l2.2 5.3L19.5 10l-5.3 2.2L12 17.5l-2.2-5.3L4.5 10l5.3-1.7z"/></svg></span><span class="bold small">ИИ-помощник (консультант)</span></span>
        <span class="muted">→</span>
      </div>
      <div class="list-row" data-action="open-modal" data-modal="knowledge">
        <span style="display:flex;align-items:center;gap:10px"><span class="icon-badge info"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"/></svg></span><span class="bold small">База знаний (16 статей)</span></span>
        <span class="muted">→</span>
      </div>
      <div class="list-row" data-action="open-modal" data-modal="exercises">
        <span style="display:flex;align-items:center;gap:10px"><span class="icon-badge accent"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M6 7v10M18 7v10M3 9v6M21 9v6M6 12h12"/></svg></span><span class="bold small">Библиотека упражнений</span></span>
        <span class="muted">→</span>
      </div>
      <div class="list-row" data-action="open-modal" data-modal="history">
        <span style="display:flex;align-items:center;gap:10px"><span class="icon-badge success"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/></svg></span><span class="bold small">История и календарь</span></span>
        <span class="muted">→</span>
      </div>
      <div class="list-row" data-action="open-modal" data-modal="settings">
        <span style="display:flex;align-items:center;gap:10px"><span class="icon-badge warning"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 0 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 0 1-4 0v-.2a1.7 1.7 0 0 0-1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 0 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 0 1 0-4h.2a1.7 1.7 0 0 0 1.5-1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 0 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3h.1a1.7 1.7 0 0 0 1-1.5V3a2 2 0 0 1 4 0v.2a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 0 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8v.1a1.7 1.7 0 0 0 1.5 1H21a2 2 0 0 1 0 4h-.2a1.7 1.7 0 0 0-1.5 1z"/></svg></span><span class="bold small">Настройки, тема и резервная копия</span></span>
        <span class="muted">→</span>
      </div>
    </div>

    <div class="card stack-sm">
      <div class="row-between small"><span>Завершено тренировок</span><span class="bold">${state.sessions.length}</span></div>
      <div class="row-between small"><span>Личных рекордов</span><span class="bold">${state.personalRecords.length}</span></div>
      <div class="row-between small"><span>Уровень подготовки</span><span class="bold">${EXPERIENCE_LEVELS[p.experienceLevel]?.name || ''}</span></div>
    </div>
  `;
}

// MARK: - Modal Sheets

export function renderActiveModal(ui, state, seed, { animateModal = true } = {}) {
  if (!ui.modal) return '';
  const allExercises = [...seed.exercises, ...state.customExercises];
  const allPrograms = [...state.customPrograms, ...seed.programs];
  const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
  const modal = ui.modal;

  let title = '';
  let body = '';

  if (modal === 'exercises') {
    title = `Упражнения`;
    const filtered = allExercises.filter((ex) => {
      if (ui.exOnlyFav && !state.favoriteExerciseIds.includes(ex.id)) return false;
      if (ui.exMuscle && ex.primaryMuscle !== ui.exMuscle) return false;
      if (ui.exEquip && ex.equipment !== ui.exEquip) return false;
      if (ui.exDiff && ex.difficulty !== ui.exDiff) return false;
      if (ui.exSearch && !ex.name.toLowerCase().includes(ui.exSearch.toLowerCase())) return false;
      return true;
    });
      const exShown = filtered.slice(0, ui.exLimit || 36);
      body = `
      <div class="row-between">
        <input type="search" class="input" placeholder="Поиск упражнения…" value="${escapeHTML(ui.exSearch)}" data-ui-input="exSearch" />
        <button type="button" class="btn btn-sm btn-secondary" data-action="open-modal" data-modal="create-exercise">+ Своё</button>
      </div>

      <!-- Toggleable Interactive Anatomy Body Explorer -->
      <div class="card stack-sm">
        <div class="row-between">
          <span class="bold small">Анатомическая карта тела</span>
          <button type="button" class="btn btn-sm btn-neutral" data-action="toggle-ui" data-key="showExBodyMap">${ui.showExBodyMap ? 'Скрыть карту' : 'Показать карту'}</button>
        </div>
        ${
          ui.showExBodyMap
            ? renderMuscleMap({
                mode: 'explorer',
                selectedMuscle: ui.exMuscle || null,
                side: ui.mapSide,
                clickAction: 'explore-muscle',
                gender: state.profile.gender
              })
            : ''
        }
      </div>

      <div class="chips-row">
        <button type="button" class="chip ${ui.exOnlyFav ? 'active' : ''}" data-action="toggle-ui" data-key="exOnlyFav">★ Избранное</button>
        <button type="button" class="chip ${!ui.exMuscle ? 'active' : ''}" data-action="set-ui" data-key="exMuscle" data-val="">Все мышцы</button>
        ${Object.entries(MUSCLE_GROUPS).map(([k, v]) => `<button type="button" class="chip ${ui.exMuscle === k ? 'active' : ''}" data-action="set-ui" data-key="exMuscle" data-val="${k}">${v.short}</button>`).join('')}
      </div>
      <div class="chips-row">
        <button type="button" class="chip ${!ui.exEquip ? 'active' : ''}" data-action="set-ui" data-key="exEquip" data-val="">Любой инвентарь</button>
        ${Object.entries(EQUIPMENT_LIST).map(([k, v]) => `<button type="button" class="chip ${ui.exEquip === k ? 'active' : ''}" data-action="set-ui" data-key="exEquip" data-val="${k}">${v.name}</button>`).join('')}
      </div>
      <div class="chips-row">
        <button type="button" class="chip ${!ui.exDiff ? 'active' : ''}" data-action="set-ui" data-key="exDiff" data-val="">Любая сложность</button>
        ${Object.entries(EXPERIENCE_LEVELS).map(([k, v]) => `<button type="button" class="chip ${ui.exDiff === k ? 'active' : ''}" data-action="set-ui" data-key="exDiff" data-val="${k}">${v.name}</button>`).join('')}
      </div>

      <div class="xs muted">Найдено: ${filtered.length}</div>
      ${exShown
        .map(
          (ex) => `
        <div class="exercise-rich-card" data-action="open-ex-detail" data-id="${escapeHTML(ex.id)}">
          ${
            ex.startImage
              ? `<div class="ex-thumb-box img-frame"><img src="${escapeHTML(ex.startImage)}" alt="${escapeHTML(ex.name)}" loading="lazy" decoding="async" /></div>`
              : `<div class="ex-thumb-box" style="display:grid;place-items:center;background:var(--surface-2)">🏋️</div>`
          }
          <div style="flex:1;min-width:0">
            <div class="bold small">${escapeHTML(ex.name)}</div>
            <div class="row-wrap" style="gap:4px;margin-top:3px">
              <span class="badge badge-accent">${escapeHTML(MUSCLE_GROUPS[ex.primaryMuscle]?.short || '')}</span>
              <span class="badge">${escapeHTML(EQUIPMENT_LIST[ex.equipment]?.name || '')}</span>
              <span class="badge">${escapeHTML(EXPERIENCE_LEVELS[ex.difficulty]?.name || '')}</span>
            </div>
          </div>
          <button type="button" class="icon-btn" style="background:var(--accent-soft);color:var(--accent)" data-action="add-ex-to-workout" data-id="${escapeHTML(ex.id)}" title="Добавить в тренировку">+</button>
        </div>
      `
        )
        .join('')}
      ${
        filtered.length > exShown.length
          ? `<button type="button" class="btn btn-secondary btn-block" data-action="load-more-ex" data-auto-more="load-more-ex">Показать ещё (${exShown.length} из ${filtered.length})</button>`
          : ''
      }
    `;
  } else if (modal === 'exercise-detail') {
    const ex = allExercises.find((e) => e.id === ui.detailId);
    if (ex) {
      title = ex.name;
      const isFav = state.favoriteExerciseIds.includes(ex.id);
      const exById = Object.fromEntries(allExercises.map((e) => [e.id, e]));
      const prs = state.personalRecords.filter((pr) => pr.exerciseId === ex.id && pr.recordType === 'maxWeight');
      const bestPR = prs.reduce((a, b) => (!a || b.value > a.value ? b : a), null);

      const historyPts = [];
      for (const s of [...state.sessions].reverse()) {
        const found = (s.exercises || []).find((e) => e.exerciseId === ex.id && !e.isSkipped);
        if (!found) continue;
        const done = found.sets.filter((st) => st.isCompleted && st.setType !== 'warmup');
        if (!done.length) continue;
        historyPts.push({
          label: new Date(s.finishedAt).toLocaleDateString('ru-RU', { day: '2-digit', month: '2-digit' }),
          value: Math.max(...done.map((st) => st.weightKg))
        });
      }

      body = `
        ${
          ex.startImage && ex.endImage
            ? `<div class="demo-stage img-frame">
                 <img id="detail-demo-0" src="${escapeHTML(ex.startImage)}" alt="Исходное положение" fetchpriority="high" style="opacity:${ui.detailDemoFrame === 0 ? 1 : 0}" />
                 <img id="detail-demo-1" src="${escapeHTML(ex.endImage)}" alt="Конечное положение" fetchpriority="high" style="opacity:${ui.detailDemoFrame === 1 ? 1 : 0}" />
                 <div style="position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0.06) 45%, rgba(0,0,0,0.72) 100%);pointer-events:none"></div>
                 <div class="demo-controls-bar">
                   <span class="glass-pill" id="detail-demo-phase">${ui.detailDemoFrame === 0 ? 'Исходное положение' : 'Конечное положение'}</span>
                   <div class="row-wrap" style="gap:6px">
                     <button type="button" class="glass-pill" style="cursor:pointer" data-action="toggle-detail-demo">${ui.detailDemoPlaying ? '⏸ Пауза' : '▶ Анимация'}</button>
                     <button type="button" class="glass-pill" style="cursor:pointer" data-action="step-detail-demo">⇄ Кадр</button>
                   </div>
                 </div>
               </div>`
            : ''
        }

        <div class="card stack-sm">
          <div class="row-between">
            <div class="row-wrap">
              <span class="badge badge-accent">${escapeHTML(MUSCLE_GROUPS[ex.primaryMuscle]?.short || '')}</span>
              <span class="badge">${escapeHTML(EQUIPMENT_LIST[ex.equipment]?.name || '')}</span>
              <span class="badge">${escapeHTML(EXPERIENCE_LEVELS[ex.difficulty]?.name || '')}</span>
            </div>
            <button type="button" class="btn btn-sm btn-neutral" data-action="toggle-fav-ex" data-id="${escapeHTML(ex.id)}">${isFav ? '★' : '☆'}</button>
          </div>
          <button type="button" class="btn btn-primary btn-block" data-action="add-ex-to-workout" data-id="${escapeHTML(ex.id)}">+ Добавить в тренировку</button>
        </div>

        <div class="card">${renderMuscleMap({ mode: 'exercise', primary: ex.primaryMuscle, secondary: ex.secondaryMuscles || [], side: ui.mapSide, gender: state.profile.gender })}</div>

        <div class="card stack-sm">
          <div class="row-between"><span class="bold">Личный рекорд</span><span class="bold" style="color:var(--success)">${bestPR ? `${formatWeight(bestPR.weightKg)} кг × ${bestPR.reps}` : 'Пока нет'}</span></div>
          ${renderLineChartSVG(historyPts)}
        </div>

        <div class="card stack-sm">
          <div class="bold">Правильная техника</div>
          ${(ex.techniqueSteps || []).map((s, i) => `<div class="small">${i + 1}. ${escapeHTML(s)}</div>`).join('')}
        </div>

        <div class="card stack-sm">
          <div class="bold">Распространённые ошибки</div>
          ${(ex.commonMistakes || []).map((m) => `<div class="small">• ${escapeHTML(m)}</div>`).join('')}
          ${ex.safetyNotes ? `<div class="banner banner-warning"><div class="banner-title">Безопасность</div><div class="banner-body">${escapeHTML(ex.safetyNotes)}</div></div>` : ''}
        </div>

        ${
          ex.alternativeIds?.length
            ? `<div class="card stack-sm"><div class="bold">Альтернативы</div>${ex.alternativeIds
                .map((id) => exById[id])
                .filter(Boolean)
                .map(
                  (a) => `
                  <div class="exercise-rich-card" style="padding:8px" data-action="open-ex-detail" data-id="${escapeHTML(a.id)}">
                    ${a.startImage ? `<div class="ex-thumb-box img-frame" style="flex:0 0 60px;height:42px"><img src="${escapeHTML(a.startImage)}" alt="" loading="lazy" /></div>` : ''}
                    <div style="flex:1;min-width:0"><div class="small bold">${escapeHTML(a.name)}</div><div class="xs muted">${escapeHTML(EQUIPMENT_LIST[a.equipment]?.name || '')}</div></div>
                    <span>→</span>
                  </div>`
                )
                .join('')}</div>`
            : ''
        }
      `;
    }
  } else if (modal === 'create-exercise') {
    title = 'Своё упражнение';
    body = `
      <div class="card stack-sm">
        <div class="field"><label>Название</label><input class="input" id="ce-name" placeholder="Например: Жим в тренажёре Смита" /></div>
        <div class="field"><label>Основная мышца</label><select class="select" id="ce-muscle">${Object.entries(MUSCLE_GROUPS).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></div>
        <div class="field"><label>Оборудование</label><select class="select" id="ce-equip">${Object.entries(EQUIPMENT_LIST).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></div>
        <div class="field"><label>Техника (опц.)</label><textarea class="textarea" id="ce-tech" rows="3"></textarea></div>
        <button type="button" class="btn btn-primary btn-block" data-action="save-custom-ex">Сохранить упражнение</button>
      </div>
    `;
  } else if (modal === 'programs') {
    title = `Программы (${seed.programs.length})`;
    const isMinor = Number(state.profile.age) < 18;
    const filtered = seed.programs.filter((p) => {
      if (isMinor && p.adultOnly) return false;
      if (ui.progLevel && p.difficulty !== ui.progLevel) return false;
      if (ui.progDays && p.daysPerWeek !== Number(ui.progDays)) return false;
      return true;
    });
    body = `
      <div class="chips-row">
        <button type="button" class="chip ${!ui.progLevel ? 'active' : ''}" data-action="set-ui" data-key="progLevel" data-val="">Любой уровень</button>
        ${Object.entries(EXPERIENCE_LEVELS).map(([k, v]) => `<button type="button" class="chip ${ui.progLevel === k ? 'active' : ''}" data-action="set-ui" data-key="progLevel" data-val="${k}">${v.name}</button>`).join('')}
      </div>
      <div class="chips-row">
        <button type="button" class="chip ${!ui.progDays ? 'active' : ''}" data-action="set-ui" data-key="progDays" data-val="">Любые дни</button>
        ${[2, 3, 4, 5, 6].map((d) => `<button type="button" class="chip ${Number(ui.progDays) === d ? 'active' : ''}" data-action="set-ui" data-key="progDays" data-val="${d}">${d} дн/нед</button>`).join('')}
      </div>
      ${filtered
        .map(
          (p) => `
        <div class="program-cover-card" data-action="open-program" data-id="${escapeHTML(p.id)}">
          <img src="${escapeHTML(p.coverImage || './media/programs/cover_fullbody.jpg')}" alt="${escapeHTML(p.name)}" loading="lazy" />
          <div class="scrim"></div>
          <div class="content">
            <div class="row-between">
              <span class="glass-pill">${p.daysPerWeek} дн/нед • ${p.durationWeeks} нед.</span>
              ${state.activeProgramId === p.id ? '<span class="glass-pill" style="background:var(--success)">Активна</span>' : `<span class="glass-pill">${EXPERIENCE_LEVELS[p.difficulty]?.name || ''}</span>`}
            </div>
            <div class="bold" style="font-size:17px">${escapeHTML(p.name)}</div>
            <div class="xs" style="color:rgba(255,255,255,0.78);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden">${escapeHTML(p.description)}</div>
          </div>
        </div>
      `
        )
        .join('')}
    `;
  } else if (modal === 'program-detail') {
    const p = allPrograms.find((x) => x.id === ui.detailId);
    if (p) {
      title = p.name;
      const exById = Object.fromEntries(allExercises.map((e) => [e.id, e]));
      const curW = state.cycleWeeksByProgram[p.id] || 1;
      const cyclePct = Math.round((curW / Math.max(1, p.durationWeeks)) * 100);
      const presc = PeriodizationEngine.prescription(p.periodizationType, curW, p.durationWeeks, Number(state.profile.age) < 18);
      const dayIdx = Math.min(ui.progDetailDayIdx || 0, Math.max(0, p.days.length - 1));
      const activeDay = p.days[dayIdx];

      body = `
        <div class="hero-cover-card" style="min-height:195px">
          <img class="hero-cover-bg" src="${escapeHTML(p.coverImage || './media/programs/cover_fullbody.jpg')}" alt="" fetchpriority="high" />
          <div class="hero-cover-scrim"></div>
          <div class="hero-cover-content">
            <div class="row-wrap">
              <span class="glass-pill">${EXPERIENCE_LEVELS[p.difficulty]?.name || ''}</span>
              <span class="glass-pill">${p.daysPerWeek} дн/нед</span>
              <span class="glass-pill">${p.durationWeeks} недель</span>
            </div>
            <div class="bold" style="font-size:20px">${escapeHTML(p.name)}</div>
            <div class="xs" style="color:rgba(255,255,255,0.82)">${escapeHTML(TRAINING_GOALS[p.goal] || '')}</div>
          </div>
        </div>

        <div class="card stack-sm">
          <div class="small">${escapeHTML(p.description)}</div>
          ${p.rationale ? `<div class="xs muted"><b>Почему подходит:</b> ${escapeHTML(p.rationale)}</div>` : ''}
        </div>

        <!-- Cycle Progress -->
        <div class="card stack-sm">
          <div class="row-between">
            <span class="bold">Прогресс цикла: неделя ${curW} / ${p.durationWeeks}</span>
            <div class="row-wrap" style="gap:6px">
              <button type="button" class="icon-btn small" data-action="shift-cycle-week" data-id="${escapeHTML(p.id)}" data-delta="-1">−</button>
              <button type="button" class="icon-btn small" data-action="shift-cycle-week" data-id="${escapeHTML(p.id)}" data-delta="1">+</button>
            </div>
          </div>
          <div class="progress-track"><div class="progress-fill" style="width:${cyclePct}%"></div></div>
          <div class="small bold" style="color:${presc.isDeloadWeek ? 'var(--warning)' : 'var(--accent)'}">${escapeHTML(presc.phaseName)}</div>
          <div class="xs muted">${escapeHTML(presc.intensityDescription)}</div>
        </div>

        <!-- Weekly Volume Breakdown -->
        <div class="card stack-sm">
          <div class="bold">Объём по группам мышц</div>
          ${renderProgramVolumeChartSVG(p.days, exById)}
        </div>

        <div class="grid-2">
          <button type="button" class="btn btn-primary" data-action="activate-program" data-id="${escapeHTML(p.id)}">${state.activeProgramId === p.id ? '✓ Активна' : 'Сделать активной'}</button>
          <button type="button" class="btn btn-secondary" data-action="clone-edit-program" data-id="${escapeHTML(p.id)}">${p.sourceType === 'custom' || p.sourceType === 'generated' ? 'Редактировать' : 'Копировать и ред.'}</button>
        </div>

        <!-- Interactive Day Schedule Tabs -->
        <div class="chips-row">
          ${p.days
            .map(
              (d, idx) => `<button type="button" class="chip ${idx === dayIdx ? 'active' : ''}" data-action="set-ui" data-key="progDetailDayIdx" data-val="${idx}">День ${idx + 1}</button>`
            )
            .join('')}
        </div>

        ${
          activeDay
            ? `<div class="card stack-sm">
                 <div class="row-between">
                   <span class="bold">${escapeHTML(activeDay.name)}</span>
                   <button type="button" class="btn btn-sm btn-primary" data-action="start-day" data-prog="${escapeHTML(p.id)}" data-day="${dayIdx}">▶ Начать день</button>
                 </div>
                 ${activeDay.exercises
                   .map((ex) => {
                     const cat = exById[ex.exerciseId];
                     const img = cat?.startImage;
                     return `
                       <div class="exercise-rich-card" style="padding:8px" data-action="open-ex-detail" data-id="${escapeHTML(ex.exerciseId)}">
                         ${img ? `<div class="ex-thumb-box img-frame" style="flex:0 0 64px;height:46px"><img src="${escapeHTML(img)}" alt="" loading="lazy" decoding="async" /></div>` : ''}
                         <div style="flex:1;min-width:0">
                           <div class="small bold">${escapeHTML(cat?.name || ex.exerciseName || ex.exerciseId)}</div>
                           <div class="xs muted">${ex.workingSets} × ${ex.repMin}–${ex.repMax} повт. • отдых ${ex.restSeconds}с • RIR ${ex.targetRIR}</div>
                         </div>
                         <span>→</span>
                       </div>
                     `;
                   })
                   .join('')}
               </div>`
            : ''
        }

        <button type="button" class="btn btn-neutral btn-sm" data-action="export-program" data-id="${escapeHTML(p.id)}">Экспорт программы в JSON</button>
      `;
    }
  } else if (modal === 'autogen') {
    title = 'Умный конструктор';
    const ag = ui.autogen;
    body = `
      <div class="card stack-sm">
        <div class="field"><label>Цель</label>
          <select class="select" data-ag-field="goal">
            ${availableGoalsForAge(state.profile.age).map((g) => `<option value="${g}" ${ag.goal === g ? 'selected' : ''}>${TRAINING_GOALS[g]}</option>`).join('')}
          </select>
        </div>
        <div class="field"><label>Система</label>
          <select class="select" data-ag-field="split">
            ${Object.entries(SPLIT_TYPES).filter(([k]) => k !== 'custom').map(([k, v]) => `<option value="${k}" ${ag.split === k ? 'selected' : ''}>${v}</option>`).join('')}
          </select>
        </div>
        <div class="grid-2">
          <div class="field"><label>Дней в неделю</label><input class="input" type="number" min="2" max="6" data-ag-field="days" value="${ag.days}" /></div>
          <div class="field"><label>Длительность (нед.)</label>
            <select class="select" data-ag-field="weeks">
              ${[4, 6, 8, 12].map((w) => `<option value="${w}" ${Number(ag.weeks) === w ? 'selected' : ''}>${w} нед.</option>`).join('')}
            </select>
          </div>
        </div>
        <button type="button" class="btn btn-primary btn-block" data-action="run-autogen">Сгенерировать план</button>
      </div>
      ${
        ag.preview
          ? `<div class="card stack-sm">
               <div class="bold" style="color:var(--accent)">${escapeHTML(ag.preview.name)}</div>
               <div class="xs muted">${escapeHTML(ag.preview.rationale)}</div>
               ${ag.preview.days.map((d) => `<div class="xs"><b>${escapeHTML(d.name)}:</b> ${d.exercises.map((e) => e.exerciseName).join(', ')}</div>`).join('')}
               <button type="button" class="btn btn-success btn-block" data-action="save-autogen">Сохранить и активировать</button>
             </div>`
          : ''
      }
    `;
  } else if (modal === 'builder') {
    const b = ui.builder;
    title = b.id ? 'Редактирование программы' : 'Конструктор программы';
    body = `
      <div class="card stack-sm">
        <div class="field"><label>Название программы</label><input class="input" data-b-field="name" value="${escapeHTML(b.name)}" /></div>
        <div class="grid-2">
          <div class="field"><label>Длительность (нед.)</label>
            <select class="select" data-b-field="durationWeeks">
              ${[4, 6, 8, 12].map((w) => `<option value="${w}" ${Number(b.durationWeeks) === w ? 'selected' : ''}>${w} нед.</option>`).join('')}
            </select>
          </div>
          <div class="field"><label>Цель</label>
            <select class="select" data-b-field="goal">
              ${Object.entries(TRAINING_GOALS).map(([k, v]) => `<option value="${k}" ${b.goal === k ? 'selected' : ''}>${v}</option>`).join('')}
            </select>
          </div>
        </div>
      </div>
      ${b.days
        .map(
          (d, dIdx) => `
        <div class="card stack-sm">
          <div class="row-between">
            <input class="input small bold" style="flex:1" data-b-dayname="${dIdx}" value="${escapeHTML(d.name)}" />
            <button type="button" class="icon-btn xs" data-action="b-dup-day" data-day="${dIdx}" title="Дублировать">⧉</button>
            ${b.days.length > 1 ? `<button type="button" class="icon-btn xs" data-action="b-del-day" data-day="${dIdx}">✕</button>` : ''}
          </div>
          ${d.exercises
            .map(
              (ex, eIdx) => `
            <div class="card" style="background:var(--surface-2);padding:8px">
              <div class="row-between">
                <span class="small bold">${escapeHTML(ex.exerciseName)}</span>
                <div class="row-wrap" style="gap:4px">
                  <button type="button" class="icon-btn xs" data-action="b-move-ex" data-day="${dIdx}" data-ex="${eIdx}" data-dir="-1">↑</button>
                  <button type="button" class="icon-btn xs" data-action="b-move-ex" data-day="${dIdx}" data-ex="${eIdx}" data-dir="1">↓</button>
                  <button type="button" class="icon-btn xs" data-action="b-del-ex" data-day="${dIdx}" data-ex="${eIdx}">✕</button>
                </div>
              </div>
              <div class="grid-3" style="margin-top:6px">
                <div class="field" style="margin:0"><label>Подх.</label><input class="input" type="number" min="1" max="8" data-b-ex="${dIdx}:${eIdx}:workingSets" value="${ex.workingSets}" /></div>
                <div class="field" style="margin:0"><label>Повт. от</label><input class="input" type="number" min="1" max="30" data-b-ex="${dIdx}:${eIdx}:repMin" value="${ex.repMin}" /></div>
                <div class="field" style="margin:0"><label>до</label><input class="input" type="number" min="1" max="35" data-b-ex="${dIdx}:${eIdx}:repMax" value="${ex.repMax}" /></div>
              </div>
            </div>
          `
            )
            .join('')}
          <button type="button" class="btn btn-sm btn-secondary" data-action="b-pick-ex" data-day="${dIdx}">+ Добавить упражнение</button>
        </div>
      `
        )
        .join('')}
      <button type="button" class="btn btn-neutral btn-block" data-action="b-add-day">+ Добавить день</button>
      <button type="button" class="btn btn-success btn-block" data-action="b-save">Сохранить программу</button>
    `;
  } else if (modal === 'builder-pick-ex') {
    title = 'Выбор упражнения';
    const q = (ui.exSearch || '').toLowerCase();
    const list = allExercises.filter((e) => !q || e.name.toLowerCase().includes(q)).slice(0, 60);
    body = `
      <input type="search" class="input" placeholder="Поиск…" value="${escapeHTML(ui.exSearch)}" data-ui-input="exSearch" />
      ${list
        .map(
          (e) => `
        <div class="exercise-rich-card" data-action="b-add-picked-ex" data-id="${escapeHTML(e.id)}">
          ${e.startImage ? `<div class="ex-thumb-box img-frame"><img src="${escapeHTML(e.startImage)}" alt="" loading="lazy" /></div>` : ''}
          <div style="flex:1;min-width:0"><div class="small bold">${escapeHTML(e.name)}</div><div class="xs muted">${escapeHTML(MUSCLE_GROUPS[e.primaryMuscle]?.short || '')}</div></div>
          <span class="badge badge-accent">+</span>
        </div>`
        )
        .join('')}
    `;
  } else if (modal === 'history') {
    title = 'Дневник и календарь';
    const filtered = ui.selectedCalDate
      ? state.sessions.filter((s) => dayKeyForDate(s.finishedAt) === ui.selectedCalDate)
      : state.sessions;
    body = `
      ${renderCalendarCard(ui, state)}
      <div class="row-between">
        <span class="bold">${ui.selectedCalDate ? `За ${ui.selectedCalDate}` : `Все тренировки (${filtered.length})`}</span>
        ${ui.selectedCalDate ? '<button type="button" class="btn btn-sm btn-neutral" data-action="clear-cal-date">Показать все</button>' : ''}
      </div>
      ${
        filtered.length === 0
          ? '<div class="card small muted">Записей пока нет.</div>'
          : filtered
              .map(
                (s) => `
            <div class="card stack-sm" style="cursor:pointer" data-action="open-session" data-id="${escapeHTML(s.id)}">
              <div class="row-between"><span class="bold">${escapeHTML(s.dayName)}</span><span class="xs muted">${new Date(s.finishedAt).toLocaleDateString('ru-RU')}</span></div>
              <div class="xs" style="color:var(--accent)">${escapeHTML(s.programNameSnapshot)}</div>
              <div class="xs muted">${Math.round(s.durationSeconds / 60)} мин • Тоннаж: ${Math.round(s.totalVolumeKg)} кг • RPE ${s.subjectiveDifficultyRPE}</div>
            </div>
          `
              )
              .join('')
      }
    `;
  } else if (modal === 'session-detail') {
    const s = state.sessions.find((x) => x.id === ui.detailId);
    if (s) {
      title = s.dayName;
      body = `
        <div class="grid-2">
          <div class="metric-tile"><span class="metric-label">Длительность</span><span class="metric-val">${Math.round(s.durationSeconds / 60)} мин</span></div>
          <div class="metric-tile"><span class="metric-label">Тоннаж</span><span class="metric-val">${Math.round(s.totalVolumeKg)} кг</span></div>
        </div>
        ${s.notes ? `<div class="card small">${escapeHTML(s.notes)}</div>` : ''}
        ${s.exercises
          .map(
            (ex) => `
          <div class="card stack-sm">
            <div class="bold small">${escapeHTML(ex.exerciseName)}</div>
            ${ex.sets.map((st) => `<div class="row-between xs"><span>${st.setType === 'warmup' ? 'Разминка' : `Подход ${st.setNumber}`}</span><span class="mono bold">${formatWeight(st.weightKg)} кг × ${st.reps}</span></div>`).join('')}
          </div>
        `
          )
          .join('')}
        <button type="button" class="btn btn-danger btn-block" data-action="del-session" data-id="${escapeHTML(s.id)}">Удалить запись из дневника</button>
      `;
    }
  } else if (modal === 'add-food') {
    title = `Добавить в ${MEAL_SLOTS[ui.foodSlot] || ''}`;
    const q = (ui.foodSearch || '').toLowerCase();
    const localList = allFoods
      .filter((f) => (!ui.foodOnlyFav || state.favoriteFoodIds.includes(f.id)) && (!q || f.name.toLowerCase().includes(q)))
      .slice(0, 60);

    body = `
      <div class="grid-2">
        <button type="button" class="btn btn-sm btn-secondary" data-action="open-modal" data-modal="barcode">📷 Штрихкод</button>
        <button type="button" class="btn btn-sm btn-secondary" data-action="open-modal" data-modal="create-food">+ Свой продукт</button>
      </div>
      <div class="row-between" style="gap:8px">
        <input type="search" class="input" placeholder="Поиск продукта…" value="${escapeHTML(ui.foodSearch)}" data-ui-input="foodSearch" />
        <button type="button" class="btn btn-sm btn-neutral" data-action="search-off">🌐 Найти</button>
      </div>
      <div class="chips-row">
        <button type="button" class="chip ${ui.foodOnlyFav ? 'active' : ''}" data-action="toggle-ui" data-key="foodOnlyFav">★ Избранное</button>
      </div>
      ${
        ui.offResults.length
          ? `<div class="bold small">Результаты Open Food Facts (ODbL)</div>
             ${ui.offResults
               .map(
                 (r) => `
               <div class="card list-row" style="padding:10px" data-action="pick-off-food" data-id="${escapeHTML(r.id)}">
                 <div><div class="small bold">${escapeHTML(r.name)}</div><div class="xs muted">${Math.round(r.kcalPer100g)} ккал • Б ${Math.round(r.proteinPer100g)} Ж ${Math.round(r.fatPer100g)} У ${Math.round(r.carbsPer100g)}</div></div>
                 <span class="badge badge-accent">+</span>
               </div>
             `
               )
               .join('')}`
          : ''
      }
      ${localList
        .map(
          (f) => `
        <div class="card list-row" style="padding:10px 12px" data-action="open-food-portion" data-id="${escapeHTML(f.id)}">
          <div>
            <div class="small bold">${escapeHTML(f.name)}</div>
            <div class="xs muted">${escapeHTML(f.defaultServingName)} • ${Math.round(f.kcalPer100g)} ккал • Б ${f.proteinPer100g} Ж ${f.fatPer100g} У ${f.carbsPer100g} / 100г</div>
          </div>
          <span>${state.favoriteFoodIds.includes(f.id) ? '★' : '+'}</span>
        </div>
      `
        )
        .join('')}
    `;
  } else if (modal === 'food-portion') {
    const food = allFoods.find((f) => f.id === ui.detailId);
    if (food) {
      title = food.name;
      const g = ui.foodGrams;
      const m = NutritionCalculator.macrosForGrams(food, g);
      const isFav = state.favoriteFoodIds.includes(food.id);
      const showCal = Number(state.profile.age) >= 18 && state.settings.showCaloriesForAdult;
      body = `
        <div class="card stack-sm">
          <div class="row-between">
            <span class="bold">Масса (г)</span>
            <button type="button" class="btn btn-sm btn-neutral" data-action="toggle-fav-food" data-id="${escapeHTML(food.id)}">${isFav ? '★ В избранном' : '☆ В избранное'}</button>
          </div>
          <input type="number" class="input" id="fp-grams" value="${g}" data-ui-input="foodGrams" />
          <div class="row-wrap">
            <button type="button" class="chip" data-action="set-food-grams" data-val="${food.defaultServingGrams}">${escapeHTML(food.defaultServingName)}</button>
            <button type="button" class="chip" data-action="set-food-grams" data-val="100">100 г</button>
            <button type="button" class="chip" data-action="set-food-grams" data-val="200">200 г</button>
          </div>
          <div class="divider"></div>
          ${showCal ? `<div class="row-between small"><span>Калории</span><span class="bold">${Math.round(m.kcal)} ккал</span></div>` : ''}
          <div class="row-between small"><span>Белки</span><span class="bold">${m.protein} г</span></div>
          <div class="row-between small"><span>Жиры</span><span class="bold">${m.fat} г</span></div>
          <div class="row-between small"><span>Углеводы</span><span class="bold">${m.carbs} г</span></div>
          <div class="row-between small"><span>Клетчатка</span><span class="bold">${m.fiber} г</span></div>
        </div>
        <button type="button" class="btn btn-success btn-block" data-action="confirm-add-food" data-id="${escapeHTML(food.id)}">Добавить в дневник</button>
      `;
    }
  } else if (modal === 'barcode') {
    title = 'Штрихкод и базы продуктов';
    const usdaList = ui.usdaResults || [];
    body = `
      <div class="card stack-sm">
        <video id="barcode-video" class="scanner-video" autoplay playsinline muted></video>
        <div class="xs muted" id="barcode-status">Нажмите «Запустить камеру» или введите цифровой штрихкод вручную.</div>
        <button type="button" class="btn btn-secondary btn-block" data-action="start-camera-scan">📷 Запустить камеру</button>
      </div>
      <div class="card stack-sm">
        <div class="field"><label>Ручной ввод штрихкода</label><input class="input" id="manual-barcode" inputmode="numeric" placeholder="Например: 4607025392408" /></div>
        <button type="button" class="btn btn-primary btn-block" data-action="lookup-manual-barcode">Найти в Open Food Facts</button>
      </div>
      <div class="card stack-sm">
        <div class="bold small">Поиск в USDA FoodData Central (через сервер)</div>
        <div class="row-between" style="gap:8px">
          <input class="input" id="usda-search-input" placeholder="Например: chicken breast, oats..." />
          <button type="button" class="btn btn-sm btn-secondary" style="flex-shrink:0" data-action="search-usda">Найти</button>
        </div>
        ${
          usdaList.length
            ? usdaList
                .map(
                  (f) => `
              <div class="list-row" data-action="pick-usda-food" data-id="${escapeHTML(f.id)}">
                <div>
                  <div class="small bold">${escapeHTML(f.name)}</div>
                  <div class="xs muted">${Math.round(f.kcalPer100g)} ккал • Б ${f.proteinPer100g} Ж ${f.fatPer100g} У ${f.carbsPer100g}</div>
                </div>
                <span class="badge badge-success">USDA</span>
              </div>`
                )
                .join('')
            : '<div class="xs muted">Для поиска в USDA укажите URL серверного бэкенда в Настройках.</div>'
        }
      </div>
    `;
  } else if (modal === 'food-vision') {
    title = 'Распознать блюдо по фото';
    const v = ui.vision;
    const isMinor = Number(state.profile.age) < 18;
    const mode = state.settings.visionMode || 'offline';
    const hasBackend = Boolean((state.settings.aiBackendURL || '').trim());
    const hasConsent = Boolean(state.settings.allowFoodPhotoAI);
    const eng = v.engineStatus || { primaryCached: false, ensembleCached: false, totalMB: 0, primarySizeMB: 21.8, ensembleExtraMB: 127.1, memoryCount: 0, runtimeBackend: 'WASM SIMD' };
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const calc = v.ingredients.length
      ? calculateWithUncertainty(v.ingredients, { cookingMethod: v.cookingMethod, confidence: v.confidence, profile: state.profile })
      : null;

    const segPolys = (v.segments || []).map((seg, idx) => {
      const pts = (seg.polygon || []).map(p => `${p[0]},${p[1]}`).join(' ');
      const selected = idx === (v.selectedSegIdx ?? 0);
      const cx = seg.center?.[0] ?? 500;
      const cy = seg.center?.[1] ?? 500;
      return `
        <polygon class="vision-contour-poly" points="${pts}"
          fill="${seg.color}" fill-opacity="${selected ? 0.34 : 0.16}"
          stroke="${seg.color}" stroke-width="${selected ? 10 : 5}" stroke-linejoin="round"
          data-action="vision-select-seg" data-idx="${idx}" />
        <g class="vision-seg-badge" data-action="vision-select-seg" data-idx="${idx}">
          <circle cx="${cx}" cy="${cy}" r="${selected ? 46 : 38}" fill="${seg.color}" stroke="#ffffff" stroke-width="6" />
          <text x="${cx}" y="${cy + 13}" text-anchor="middle" fill="#ffffff" font-size="38" font-weight="900">${idx + 1}</text>
        </g>
      `;
    }).join('');

    const activeSeg = (v.segments && v.segments[v.selectedSegIdx ?? 0]) || null;

    body = `
      <!-- 3-Mode Selector & Local AI Engine Card -->
      <div class="card stack-sm">
        <div class="xs bold muted">Режим распознавания</div>
        <div class="segmented">
          <button type="button" class="${mode === 'offline' ? 'active' : ''}" data-action="set-vision-mode" data-mode="offline">Автономный</button>
          <button type="button" class="${mode === 'hybrid' ? 'active' : ''}" data-action="set-vision-mode" data-mode="hybrid">Гибридный</button>
          <button type="button" class="${mode === 'maxAccuracy' ? 'active' : ''}" data-action="set-vision-mode" data-mode="maxAccuracy">Макс. точн.</button>
        </div>
        <div class="row-between">
          <div class="xs muted">
            <span class="status-dot ${eng.primaryCached ? 'ok' : ''}"></span>
            ${eng.primaryCached ? `Офлайн ИИ кэширован (${eng.totalMB} МБ • ${eng.runtimeBackend})` : `Нужна разовая загрузка ИИ (${eng.primarySizeMB} МБ)`}
          </div>
          <button type="button" class="btn btn-sm btn-neutral" style="min-height:26px;padding:2px 8px;color:var(--accent)" data-action="open-modal" data-modal="personal-memory">🧠 Память: ${eng.memoryCount}</button>
        </div>
        ${
          v.downloadProgress > 0 && v.downloadProgress < 100
            ? `<div class="stack-sm">
                 <div class="row-between xs muted"><span>Загрузка нейронной сети в IndexedDB…</span><span class="mono bold">${v.downloadProgress}%</span></div>
                 <div class="progress-track"><div class="progress-fill" style="width:${v.downloadProgress}%"></div></div>
               </div>`
            : `<div class="row-wrap" style="gap:6px">
                 ${
                   !eng.primaryCached || (mode === 'maxAccuracy' && !eng.ensembleCached)
                     ? `<button type="button" class="btn btn-sm btn-secondary" data-action="download-vision-models">⬇️ Скачать ${mode === 'maxAccuracy' ? `ансамбль (+${eng.ensembleExtraMB} МБ)` : `модель (${eng.primarySizeMB} МБ)`}</button>`
                     : '<span class="badge badge-success">✓ Готово без интернета</span>'
                 }
                 ${eng.totalMB > 0 ? '<button type="button" class="btn btn-sm btn-neutral" data-action="clear-vision-models">🗑 Кэш</button>' : ''}
               </div>`
        }
        ${
          mode !== 'offline'
            ? `<div class="row-between xs muted" style="padding-top:4px;border-top:1px solid var(--border)">
                 <span>Разрешить облачную проверку (при низкой уверенности)</span>
                 <label class="ios-switch"><input type="checkbox" ${hasConsent ? 'checked' : ''} data-action="toggle-setting" data-key="allowFoodPhotoAI" /><span class="ios-switch-track"></span></label>
               </div>`
            : ''
        }
      </div>

      <!-- Stage with Interactive Segmented SVG Contours -->
      <div class="vision-stage">
        ${
          v.imageDataUrl
            ? `<img src="${escapeHTML(v.imageDataUrl)}" alt="Фото блюда" />`
            : `<div class="stack-sm" style="text-align:center;padding:20px;color:#cbd5e1">
                 <div style="font-size:34px">🍽️</div>
                 <div class="small bold">Сфотографируйте тарелку или выберите из галереи</div>
                 <div class="xs" style="color:#94a3b8">Офлайн-нейросеть выделяет продукты, различает готовку и рассчитывает БЖУ на устройстве</div>
               </div>`
        }
        ${
          v.segments?.length && v.imageDataUrl
            ? `<svg class="vision-contour-svg" viewBox="0 0 1000 1000" preserveAspectRatio="none">${segPolys}</svg>`
            : '<div class="vision-reticle"></div>'
        }
        ${v.loading ? '<div class="vision-scan-beam"></div>' : ''}
      </div>

      ${
        v.quality
          ? `<div class="quality-pill-row">
               <span class="quality-pill ${v.quality.isBlurry ? 'warn' : 'ok'}">${v.quality.isBlurry ? '⚠️ Смазано' : '✓ Резкость'} (${v.quality.sharpness})</span>
               <span class="quality-pill ${v.quality.isDark || v.quality.isOverexposed ? 'warn' : 'ok'}">${escapeHTML(v.quality.qualityLabel)}</span>
               ${v.usedBackend ? `<span class="quality-pill">${escapeHTML(v.usedBackend)} • ${v.latencyMs || 0} мс</span>` : ''}
             </div>`
          : ''
      }

      <div class="grid-2">
        <label class="lg-pill-btn accent" style="justify-content:center;cursor:pointer">
          📷 Сделать фото
          <input type="file" accept="image/*" capture="environment" style="display:none" data-action="vision-photo-file" />
        </label>
        <label class="lg-pill-btn" style="justify-content:center;cursor:pointer">
          🖼 Из галереи
          <input type="file" accept="image/*" style="display:none" data-action="vision-photo-file" />
        </label>
      </div>

      <!-- Optional 2nd & 3rd Side-Angle Photos for Volume/Height -->
      <div class="side-photo-strip">
        ${
          v.sideImageDataUrl
            ? `<img class="side-photo-thumb" src="${escapeHTML(v.sideImageDataUrl)}" alt="Ракурс 2" />
               <div class="xs bold" style="flex:1">2-й ракурс сбоку учтён для оценки высоты</div>
               <button type="button" class="icon-btn xs" data-action="vision-clear-side-photo">✕</button>`
            : `<div class="xs muted" style="flex:1">Опционально: 2-е фото сбоку уточнит высоту порции</div>
               <label class="btn btn-sm btn-neutral" style="cursor:pointer;flex-shrink:0">📐 + Ракурс 2
                 <input type="file" accept="image/*" style="display:none" data-action="vision-side-photo-file" />
               </label>`
        }
      </div>
      ${
        v.sideImageDataUrl || v.side2ImageDataUrl
          ? `<div class="side-photo-strip">
               ${
                 v.side2ImageDataUrl
                   ? `<img class="side-photo-thumb" src="${escapeHTML(v.side2ImageDataUrl)}" alt="Ракурс 3" />
                      <div class="xs bold" style="flex:1">3-й ракурс учтён для перекрёстной проверки</div>
                      <button type="button" class="icon-btn xs" data-action="vision-clear-side2-photo">✕</button>`
                   : `<div class="xs muted" style="flex:1">Опционально: 3-й ракурс для сложного блюда</div>
                      <label class="btn btn-sm btn-neutral" style="cursor:pointer;flex-shrink:0">📐 + Ракурс 3
                        <input type="file" accept="image/*" style="display:none" data-action="vision-side2-photo-file" />
                      </label>`
               }
             </div>`
          : ''
      }

      <div class="card stack-sm">
        <div class="row-between">
          <label class="small bold" for="vision-total-grams">Общий вес порции (г) *</label>
          <span class="xs muted">Вводится пользователем</span>
        </div>
        <input class="input mono" type="number" min="15" max="3000" id="vision-total-grams" data-vision-field="totalGrams" value="${v.totalGrams || 300}" />
        <div class="chips-row">
          ${[150, 250, 350, 500].map((g) => `<button type="button" class="chip ${Number(v.totalGrams) === g ? 'active' : ''}" data-action="vision-set-grams" data-val="${g}">${g} г</button>`).join('')}
        </div>
        <div class="field">
          <label>Способ приготовления (уточнение)</label>
          <select class="select" data-vision-field="cookingMethod">
            ${Object.entries(COOKING_METHOD_LABELS).map(([k, lbl]) => `<option value="${k}" ${v.cookingMethod === k ? 'selected' : ''}>${lbl}</option>`).join('')}
          </select>
        </div>
        <div class="field">
          <label>Заметка (соус, марка, без масла…)</label>
          <input class="input" data-vision-field="notes" value="${escapeHTML(v.notes || '')}" placeholder="Например: курица жареная, соус отдельно" />
        </div>
        <div class="grid-2">
          <button type="button" class="btn btn-primary" data-action="run-vision-analyze" ${v.loading ? 'disabled' : ''}>${v.loading ? '⏳ Анализ ИИ…' : '✨ Распознать'}</button>
          <button type="button" class="btn btn-neutral" data-action="open-modal" data-modal="text-meal">✍️ Текстом (офлайн)</button>
        </div>
        ${
          v.lowConfidenceCloudHint && hasBackend
            ? `<button type="button" class="btn btn-secondary btn-block" data-action="vision-cloud-verify" ${v.loading ? 'disabled' : ''}>☁️ Уточнить через облачный ИИ (низкая уверенность)</button>`
            : ''
        }
        ${
          v.isPackagedDetected
            ? `<button type="button" class="btn btn-neutral btn-block" data-action="open-modal" data-modal="label-scan">🏷 Обнаружена упаковка — открыть OCR этикетки</button>`
            : ''
        }
      </div>

      ${
        v.error || v.isBlurry
          ? `<div class="banner banner-warning">
               <div class="banner-title">${v.isBlurry ? 'Неоднозначное или плохо распознанное фото' : 'Требуется внимание'}</div>
               <div class="banner-body">${escapeHTML(v.error || v.unreadableReason || 'Попробуйте переснять при лучшем свете, выберите вариант ниже или введите текстом.')}</div>
             </div>`
          : ''
      }

      ${
        v.needsConfirmation && v.dualCandidates?.length >= 2 && v.ingredients.length
          ? `<div class="dual-choice-banner">
               <div class="bold small">🤔 Требуется подтверждение (похожие варианты)</div>
               <div class="xs">${escapeHTML(v.uncertaintyReason || 'Уточните, какое блюдо на фото — это исключит ошибку и обучит личную память.')}</div>
               <div class="chips-row">
                 ${v.dualCandidates
                   .map(
                     (cand, cIdx) => `<button type="button" class="chip ${cIdx === 0 ? 'active' : ''}" data-action="vision-pick-calibrated" data-cid="${escapeHTML(cand.classId)}">${cIdx === 0 ? '✓ ' : ''}${escapeHTML(cand.nameRu)} (${Math.round((cand.prob || 0.5) * 100)}%)</button>`
                   )
                   .join('')}
               </div>
             </div>`
          : ''
      }

      ${
        activeSeg
          ? `<div class="seg-inspector-card">
               <div class="row-between">
                 <div class="small bold" style="color:${activeSeg.color}">Область #${activeSeg.idx + 1}: ${escapeHTML(activeSeg.nameRu)}</div>
                 <span class="badge">${Math.round((activeSeg.confidence || 0.7) * 100)}% • ${activeSeg.grams} г</span>
               </div>
               <div class="xs muted">Нажмите на контур на фото или замените похожий продукт:</div>
               <div class="chips-row">
                 ${[...(activeSeg.confusable || []), ...(activeSeg.alternatives || [])]
                   .slice(0, 5)
                   .map((alt) => `<button type="button" class="chip" data-action="vision-swap-seg-alt" data-idx="${activeSeg.idx}" data-cid="${escapeHTML(alt.classId)}">↻ ${escapeHTML(alt.nameRu)}</button>`)
                   .join('')}
               </div>
             </div>`
          : ''
      }

      ${
        v.ingredients.length
          ? `<div class="card stack-sm">
               <div class="field">
                 <label>Распознанное блюдо (можно переименовать)</label>
                 <input class="input bold" data-vision-field="dishName" value="${escapeHTML(v.dishName || 'Блюдо')}" />
               </div>
               <div class="row-between xs muted">
                 <span>Уверенность распознавания</span>
                 <span class="bold">${Math.round((v.confidence || 0.7) * 100)}%</span>
               </div>
               <div class="confidence-meter"><span style="width:${Math.round((v.confidence || 0.7) * 100)}%"></span></div>
               ${
                 v.alternatives?.length
                   ? `<div class="stack-sm">
                        <div class="xs muted">Возможные варианты:</div>
                        <div class="chips-row">${v.alternatives.map((alt) => `<button type="button" class="chip" data-action="vision-pick-alt" data-val="${escapeHTML(alt)}">${escapeHTML(alt)}</button>`).join('')}</div>
                      </div>`
                   : ''
               }
               ${
                 v.clarifyingQuestions?.length
                   ? `<div class="banner banner-info"><div class="banner-title">Уточнения по составу</div><div class="banner-body">${v.clarifyingQuestions.map((q) => escapeHTML(q)).join('<br/>')}</div></div>`
                   : ''
               }
               <div class="xs muted">Добавить невидимые ингредиенты (масло/соус):</div>
               <div class="chips-row">
                 <button type="button" class="chip" data-action="vision-add-extra" data-hint="butter_or_oil">+ Масло 10г</button>
                 <button type="button" class="chip" data-action="vision-add-extra" data-hint="cream_sauce">+ Сметана/соус 30г</button>
                 <button type="button" class="chip" data-action="vision-add-extra" data-hint="mayo_dressing">+ Заправка 20г</button>
                 <button type="button" class="chip" data-action="vision-add-extra" data-hint="sugar_syrup">+ Мёд/сироп 15г</button>
               </div>
             </div>

             <div class="card stack-sm">
               <div class="row-between">
                 <div class="bold small">Состав (сумма: ${calc.totalGrams} г)</div>
                 <button type="button" class="btn btn-sm btn-secondary" style="min-height:28px;padding:3px 10px;white-space:nowrap;flex-shrink:0" data-action="vision-reconcile">⚖️ Под ${v.totalGrams} г</button>
               </div>
               ${v.ingredients
                 .map(
                   (ing, idx) => `
                 <div class="custom-ing-row">
                   <div style="min-width:0">
                     <div class="small bold" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(ing.nameRu)}</div>
                     <div class="xs muted">${escapeHTML(ing.cookingStateLabel)} • ${ing.isVerifiedMatch ? '✓ БД: ' + escapeHTML(ing.matchedFoodName) : '~ Оценка'}</div>
                   </div>
                   <input class="input mono" type="number" min="0" max="2000" data-vision-ing-grams="${idx}" value="${ing.grams}" style="min-height:34px;padding:4px 6px;font-size:13px;text-align:right" />
                   <button type="button" class="icon-btn xs" data-action="vision-del-ing" data-idx="${idx}" aria-label="Удалить">✕</button>
                 </div>`
                 )
                 .join('')}
               <div class="row-between" style="gap:6px;margin-top:4px">
                 <input class="input" id="vision-add-name" list="foods-datalist" placeholder="+ Добавить продукт (например: яйцо)" style="min-height:36px;padding:5px 9px;font-size:13px" />
                 <input class="input mono" id="vision-add-grams" type="number" value="50" min="1" max="1000" style="width:74px;min-height:36px;padding:5px 7px;font-size:13px" />
                 <button type="button" class="btn btn-sm btn-secondary" data-action="vision-add-custom-ing">+</button>
               </div>
               <datalist id="foods-datalist">
                 ${allFoods.slice(0, 280).map((f) => `<option value="${escapeHTML(f.name)}"></option>`).join('')}
               </datalist>
             </div>

             <div class="card stack-sm">
               <div class="bold small">Приблизительная пищевая ценность (${calc.totalGrams} г)</div>
               ${
                 isMinor || !state.settings.showCaloriesForAdult
                   ? `<div class="macro-pill-grid" style="grid-template-columns:repeat(3,1fr)">
                        <div class="macro-pill"><div class="bold">${calc.protein} г</div><div class="xs muted">Белки</div></div>
                        <div class="macro-pill"><div class="bold">${calc.fat} г</div><div class="xs muted">Жиры</div></div>
                        <div class="macro-pill"><div class="bold">${calc.carbs} г</div><div class="xs muted">Углеводы</div></div>
                      </div>
                      <div class="xs muted">Для пользователей до 18 лет калорийность скрыта — фокус на сбалансированных продуктах для роста и восстановления. Клетчатка: ${calc.fiber} г.</div>`
                   : `<div class="macro-pill-grid">
                        <div class="macro-pill"><div class="bold" style="color:var(--accent)">~${calc.kcal}</div><div class="xs muted">ккал</div></div>
                        <div class="macro-pill"><div class="bold">${calc.protein} г</div><div class="xs muted">Белки</div></div>
                        <div class="macro-pill"><div class="bold">${calc.fat} г</div><div class="xs muted">Жиры</div></div>
                        <div class="macro-pill"><div class="bold">${calc.carbs} г</div><div class="xs muted">Углеводы</div></div>
                      </div>
                      <div class="range-bar">
                        <span>Диапазон точности (±${calc.uncertaintyPct}%):</span>
                        <span class="bold mono">${calc.kcalMin}–${calc.kcalMax} ккал</span>
                      </div>`
               }
               <div class="xs muted">Источники БЖУ: ${escapeHTML(calc.sources.join(', ') || 'Локальная база / оценка')}</div>
               <div class="field"><label>Приём пищи</label>
                 <select class="select" data-vision-field="mealSlot">
                   ${Object.entries(MEAL_SLOTS).map(([k, lbl]) => `<option value="${k}" ${v.mealSlot === k ? 'selected' : ''}>${lbl}</option>`).join('')}
                 </select>
               </div>
               <div class="grid-2">
                 <button type="button" class="btn btn-neutral" data-action="vision-save-dish">💾 В сохранённые</button>
                 <button type="button" class="btn btn-success" data-action="vision-log-diary">✓ В дневник</button>
               </div>
             </div>`
          : ''
      }
    `;
  } else if (modal === 'label-scan') {
    title = 'Пищевая ценность с упаковки';
    const lo = ui.labelOcr;
    const hasBackend = Boolean((state.settings.aiBackendURL || '').trim());
    body = `
      <div class="card stack-sm">
        <div class="xs muted">Сфотографируйте таблицу БЖУ на этикетке: встроенный OCR (Рус/Eng) распознаёт цифры локально без сервера.</div>
        ${
          lo.imageDataUrl
            ? `<div class="vision-stage" style="max-height:200px"><img src="${escapeHTML(lo.imageDataUrl)}" alt="Этикетка" />${lo.loading ? '<div class="vision-scan-beam"></div>' : ''}</div>`
            : ''
        }
        <label class="lg-pill-btn accent" style="justify-content:center;cursor:pointer">
          📷 Фото этикетки
          <input type="file" accept="image/*" capture="environment" style="display:none" data-action="label-photo-file" />
        </label>
        <div class="grid-2">
          <button type="button" class="btn btn-primary" data-action="run-label-ocr-offline" ${lo.loading || !lo.imageDataUrl ? 'disabled' : ''}>${lo.loading ? `⏳ OCR ${lo.ocrPct || 0}%…` : '⚡ Распознать офлайн'}</button>
          <button type="button" class="btn btn-secondary" data-action="run-label-ocr" ${lo.loading || !lo.base64 || !hasBackend ? 'disabled' : ''}>☁️ Через сервер</button>
        </div>
        ${lo.error ? `<div class="banner banner-warning"><div class="banner-body">${escapeHTML(lo.error)}</div></div>` : ''}
      </div>
      <div class="card stack-sm">
        <div class="field"><label>Название продукта</label><input class="input" id="lbl-name" value="${escapeHTML(lo.name)}" placeholder="Например: Творог зернёный 5%" /></div>
        <div class="field"><label>Марка (опционально)</label><input class="input" id="lbl-brand" value="${escapeHTML(lo.brand)}" placeholder="Производитель" /></div>
        <div class="grid-2">
          <div class="field"><label>Ккал / 100 г</label><input class="input" type="number" id="lbl-kcal" value="${lo.kcal}" /></div>
          <div class="field"><label>Белки / 100 г</label><input class="input" type="number" step="0.1" id="lbl-p" value="${lo.protein}" /></div>
          <div class="field"><label>Жиры / 100 г</label><input class="input" type="number" step="0.1" id="lbl-f" value="${lo.fat}" /></div>
          <div class="field"><label>Углеводы / 100 г</label><input class="input" type="number" step="0.1" id="lbl-c" value="${lo.carbs}" /></div>
          <div class="field"><label>Клетчатка / 100 г</label><input class="input" type="number" step="0.1" id="lbl-fib" value="${lo.fiber}" /></div>
          <div class="field"><label>Порция (г)</label><input class="input" type="number" id="lbl-serving" value="${lo.servingGrams}" /></div>
        </div>
        <button type="button" class="btn btn-success btn-block" data-action="save-label-product">Сохранить продукт и выбрать порцию</button>
      </div>
    `;
  } else if (modal === 'text-meal') {
    title = 'Описать блюдо текстом';
    const tm = ui.textMeal;
    const hasBackend = Boolean((state.settings.aiBackendURL || '').trim());
    body = `
      <div class="card stack-sm">
        <div class="xs muted">Укажите продукты и примерный вес в граммах, штуках или ложках. Локальный разбор работает полностью без интернета по базе из ${seed.foods.length} продуктов.</div>
        <div class="field">
          <label>Что вы съели?</label>
          <textarea class="textarea" id="text-meal-input" placeholder="Например: Куриная грудка варёная 180г, гречка варёная 150г, масло оливковое 10г">${escapeHTML(tm.text || '')}</textarea>
        </div>
        ${tm.error ? `<div class="banner banner-warning"><div class="banner-body">${escapeHTML(tm.error)}</div></div>` : ''}
        <button type="button" class="btn btn-primary btn-block" data-action="parse-text-meal-local">⚡ Разобрать по локальной базе (офлайн)</button>
        ${hasBackend ? `<button type="button" class="btn btn-secondary btn-block" data-action="parse-text-meal-ai" ${tm.loading ? 'disabled' : ''}>${tm.loading ? '⏳ Анализ ИИ…' : '✨ Разобрать через ИИ-сервер'}</button>` : ''}
      </div>
    `;
  } else if (modal === 'create-recipe') {
    title = 'Создать своё блюдо';
    const draft = ui.customRecipeDraft || { name: '', servings: 2, prepTimeMinutes: 20, categories: ['lunch', 'homeStyle'], ingredients: [], steps: '', dishImage: '' };
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const calc = draft.ingredients.length
      ? calculateWithUncertainty(draft.ingredients, { profile: state.profile })
      : { kcal: 0, protein: 0, fat: 0, carbs: 0, totalGrams: 0 };
    const serv = Math.max(1, Number(draft.servings) || 1);
    body = `
      <div class="card stack-sm">
        <div class="field"><label>Название блюда</label><input class="input" id="cr-name" value="${escapeHTML(draft.name)}" placeholder="Например: Боул с индейкой и киноа" /></div>
        <div class="grid-2">
          <div class="field"><label>Порций</label><input class="input" id="cr-servings" type="number" min="1" max="12" value="${serv}" /></div>
          <div class="field"><label>Время (мин)</label><input class="input" id="cr-time" type="number" min="5" max="240" value="${draft.prepTimeMinutes || 20}" /></div>
        </div>
        <label class="lg-pill-btn" style="justify-content:center;cursor:pointer">
          📷 ${draft.dishImage ? 'Фото выбрано (изменить)' : 'Добавить фото блюда (опционально)'}
          <input type="file" accept="image/*" style="display:none" data-action="custom-recipe-photo" />
        </label>
        <div class="xs bold muted">Категории</div>
        <div class="chips-row">
          ${FEATURED_RECIPE_CATEGORIES.map((c) => `<button type="button" class="chip ${draft.categories.includes(c) ? 'active' : ''}" data-action="cr-toggle-cat" data-cat="${c}">${RECIPE_CATEGORIES[c] || c}</button>`).join('')}
        </div>
      </div>

      <div class="card stack-sm">
        <div class="bold small">Ингредиенты (${draft.ingredients.length})</div>
        ${
          draft.ingredients.length
            ? draft.ingredients
                .map(
                  (ing, idx) => `
              <div class="row-between small" style="padding:5px 8px;background:var(--surface-2);border-radius:10px">
                <span>${escapeHTML(ing.nameRu)}</span>
                <div class="row-wrap" style="gap:8px">
                  <span class="mono bold">${ing.grams} г</span>
                  <button type="button" class="icon-btn xs" data-action="cr-del-ing" data-idx="${idx}">✕</button>
                </div>
              </div>`
                )
                .join('')
            : '<div class="xs muted">Добавьте ингредиенты ниже — БЖУ рассчитаются автоматически.</div>'
        }
        <div class="row-between" style="gap:6px">
          <input class="input" id="cr-ing-name" list="cr-foods-dl" placeholder="Продукт из базы" style="min-height:36px;padding:5px 9px;font-size:13px" />
          <input class="input mono" id="cr-ing-grams" type="number" value="150" min="1" max="3000" style="width:76px;min-height:36px;padding:5px 7px;font-size:13px" />
          <button type="button" class="btn btn-sm btn-secondary" data-action="cr-add-ing">+</button>
        </div>
        <datalist id="cr-foods-dl">
          ${allFoods.slice(0, 280).map((f) => `<option value="${escapeHTML(f.name)}"></option>`).join('')}
        </datalist>
        ${
          draft.ingredients.length
            ? `<div class="xs muted">На порцию: ~${Math.round(calc.kcal / serv)} ккал • Б ${Math.round(calc.protein / serv)} г • Ж ${Math.round(calc.fat / serv)} г • У ${Math.round(calc.carbs / serv)} г</div>`
            : ''
        }
      </div>

      <div class="card stack-sm">
        <div class="field"><label>Шаги приготовления (по строкам)</label><textarea class="textarea" id="cr-steps" placeholder="1. Подготовьте продукты...">${escapeHTML(draft.steps || '')}</textarea></div>
        <button type="button" class="btn btn-success btn-block" data-action="save-custom-recipe">Сохранить блюдо</button>
      </div>
    `;
  } else if (modal === 'create-food') {
    title = 'Свой продукт';
    body = `
      <div class="card stack-sm">
        <div class="field"><label>Название</label><input class="input" id="cf-name" placeholder="Название продукта" /></div>
        <div class="grid-2">
          <div class="field"><label>Ккал / 100 г</label><input class="input" type="number" id="cf-kcal" value="150" /></div>
          <div class="field"><label>Белки / 100 г</label><input class="input" type="number" step="0.1" id="cf-p" value="10" /></div>
          <div class="field"><label>Жиры / 100 г</label><input class="input" type="number" step="0.1" id="cf-f" value="5" /></div>
          <div class="field"><label>Углеводы / 100 г</label><input class="input" type="number" step="0.1" id="cf-c" value="15" /></div>
        </div>
        <button type="button" class="btn btn-success btn-block" data-action="save-custom-food">Сохранить и выбрать</button>
      </div>
    `;
  } else if (modal === 'recipes') {
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    title = `Рецепты (${allRecipes.length})`;
    const allergies = new Set(state.profile.allergies || []);
    const showCal = Number(state.profile.age) >= 18 && state.settings.showCaloriesForAdult;
    const searchQ = (ui.recSearch || '').trim().toLowerCase();
    const baseFiltered = allRecipes.filter((r) => {
      if (ui.recOnlyFav && !state.favoriteRecipeIds.includes(r.id)) return false;
      if (ui.recCat && !(r.categories || []).includes(ui.recCat)) return false;
      if (ui.recSafe && (r.allergens || []).some((a) => allergies.has(a))) return false;
      if (ui.recMaxTime && r.prepTimeMinutes > Number(ui.recMaxTime)) return false;
      if (searchQ) {
        const inName = (r.name || '').toLowerCase().includes(searchQ);
        const inIng = (r.ingredients || []).some((i) => (i.foodName || i.name || '').toLowerCase().includes(searchQ));
        if (!inName && !inIng) return false;
      }
      return true;
    });
    const annotated = (ui.recFridge || '').trim()
      ? PantryRecipeMatcher.sortAndAnnotate(baseFiltered, ui.recFridge)
      : baseFiltered.map((recipe) => ({ recipe, match: null }));
    const recShown = annotated.slice(0, ui.recLimit || 36);

    body = `
      <div class="row-between" style="gap:8px">
        <input type="search" class="input" placeholder="Поиск по названию или ингредиенту…" value="${escapeHTML(ui.recSearch)}" data-ui-input="recSearch" />
        <button type="button" class="btn btn-sm btn-secondary" style="flex-shrink:0" data-action="open-create-recipe">+ Своё</button>
      </div>
      <input type="search" class="input" placeholder="🧊 Что есть дома? Например: курица, гречка, яйцо" value="${escapeHTML(ui.recFridge || '')}" data-ui-input="recFridge" />
      <div class="chips-row">
        <button type="button" class="chip ${!ui.recCat ? 'active' : ''}" data-action="set-ui" data-key="recCat" data-val="">Все</button>
        ${FEATURED_RECIPE_CATEGORIES.map((k) => `<button type="button" class="chip ${ui.recCat === k ? 'active' : ''}" data-action="set-ui" data-key="recCat" data-val="${k}">${RECIPE_CATEGORIES[k] || k}</button>`).join('')}
      </div>
      <div class="chips-row">
        <button type="button" class="chip ${ui.recOnlyFav ? 'active' : ''}" data-action="toggle-ui" data-key="recOnlyFav">❤️ Избранные</button>
        <button type="button" class="chip ${ui.recSafe ? 'active' : ''}" data-action="toggle-ui" data-key="recSafe">Без моих аллергенов</button>
        ${[15, 30, 60].map((t) => `<button type="button" class="chip ${Number(ui.recMaxTime) === t ? 'active' : ''}" data-action="set-ui" data-key="recMaxTime" data-val="${t}">До ${t} мин</button>`).join('')}
      </div>
      <div class="xs muted">Найдено блюд: ${annotated.length}</div>
      <div class="recipe-grid">
        ${recShown
          .map(
            ({ recipe: r, match }) => `
          <div class="recipe-photo-card" data-action="open-recipe-detail" data-id="${escapeHTML(r.id)}">
            <div class="recipe-photo-wrap img-frame">
              <img src="${escapeHTML(r.dishImage || './media/recipes/dish_chicken_buckwheat.jpg')}" alt="${escapeHTML(r.name)}" loading="lazy" decoding="async" />
              ${match ? `<span class="pantry-match-badge">Совп. ${match.pct}%</span>` : ''}
              <div class="recipe-photo-overlay">
                <span class="glass-pill">⏱ ${r.prepTimeMinutes}м</span>
                <span class="glass-pill">${state.favoriteRecipeIds.includes(r.id) ? '❤️' : `Б ${Math.round(r.proteinPerServing)}г`}</span>
              </div>
            </div>
            <div class="recipe-card-body">
              <div class="small bold" style="display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden">${escapeHTML(r.name)}</div>
              <div class="xs muted">${showCal ? `${Math.round(r.kcalPerServing)} ккал • ` : ''}Ж ${Math.round(r.fatPerServing)} • У ${Math.round(r.carbsPerServing)}</div>
            </div>
          </div>
        `
          )
          .join('')}
      </div>
      ${
        annotated.length > recShown.length
          ? `<button type="button" class="btn btn-secondary btn-block" data-action="load-more-rec" data-auto-more="load-more-rec">Показать ещё (${recShown.length} из ${annotated.length})</button>`
          : ''
      }
    `;
  } else if (modal === 'recipe-detail') {
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const r = allRecipes.find((x) => x.id === ui.detailId);
    if (r) {
      title = r.name;
      const s = ui.recipeServings || 1;
      const factor = s / Math.max(1, r.servings);
      const isFav = state.favoriteRecipeIds.includes(r.id);
      const showCal = Number(state.profile.age) >= 18 && state.settings.showCaloriesForAdult;
      const totalWeight = Number(r.totalWeightGrams) || Math.max(1, (r.ingredients || []).reduce((a, i) => a + (i.grams || 0), 0));
      const p100Kcal = Number(r.kcalPer100g ?? ((r.kcalPerServing * Math.max(1, r.servings)) / totalWeight) * 100);
      const p100P = Number(r.proteinPer100g ?? ((r.proteinPerServing * Math.max(1, r.servings)) / totalWeight) * 100);
      const p100F = Number(r.fatPer100g ?? ((r.fatPerServing * Math.max(1, r.servings)) / totalWeight) * 100);
      const p100C = Number(r.carbsPer100g ?? ((r.carbsPerServing * Math.max(1, r.servings)) / totalWeight) * 100);
      const diffMap = { easy: 'Лёгкий', medium: 'Средний', hard: 'Сложный' };
      const prepMin = r.prepMinutes ?? Math.max(3, Math.round((r.prepTimeMinutes || 20) * 0.3));
      const cookMin = r.cookMinutes ?? Math.max(0, (r.prepTimeMinutes || 20) - prepMin);

      body = `
        <div class="recipe-hero img-frame">
          <img src="${escapeHTML(r.dishImage || './media/recipes/dish_chicken_buckwheat.jpg')}" alt="${escapeHTML(r.name)}" fetchpriority="high" />
          <div class="recipe-photo-overlay" style="padding:12px">
            <span class="glass-pill">⏱ ${r.prepTimeMinutes} мин · ${diffMap[r.difficulty] || 'Средний'}</span>
            <button type="button" class="glass-pill" style="cursor:pointer" data-action="toggle-fav-recipe" data-id="${escapeHTML(r.id)}">${isFav ? '❤️ В избранном' : '🤍 Избранное'}</button>
          </div>
        </div>

        ${
          r.description || (r.equipment && r.equipment.length)
            ? `<div class="card stack-sm">
                 ${r.description ? `<div class="small">${escapeHTML(r.description)}</div>` : ''}
                 <div class="row-wrap" style="gap:6px">
                   <span class="badge">Подготовка: ${prepMin} мин</span>
                   <span class="badge">Готовка: ${cookMin} мин</span>
                   ${r.budgetTier ? `<span class="badge">${BUDGET_TIERS[r.budgetTier]?.name || ''}</span>` : ''}
                 </div>
                 ${r.equipment?.length ? `<div class="xs muted"><b>Посуда:</b> ${escapeHTML(r.equipment.join(', '))}</div>` : ''}
                 ${r.storageAdvice ? `<div class="xs muted"><b>Хранение:</b> ${escapeHTML(r.storageAdvice)}</div>` : ''}
               </div>`
            : ''
        }

        <div class="grid-2">
          <button type="button" class="btn btn-primary" data-action="start-cooking-mode" data-id="${escapeHTML(r.id)}">👨‍🍳 Готовить по шагам</button>
          <button type="button" class="btn btn-secondary" data-action="recipe-to-shopping" data-id="${escapeHTML(r.id)}">🛒 В покупки</button>
        </div>

        <div class="card stack-sm">
          <div class="row-between">
            <span class="small bold">Порций: ${s} (из ${r.servings} • выход ~${Math.round(totalWeight * factor)} г)</span>
            <div class="row-wrap" style="gap:6px">
              <button type="button" class="icon-btn small" data-action="shift-rec-servings" data-delta="-0.5">−</button>
              <button type="button" class="icon-btn small" data-action="shift-rec-servings" data-delta="0.5">+</button>
            </div>
          </div>
          ${renderMacroDonutSVG({
            protein: r.proteinPerServing * s,
            fat: r.fatPerServing * s,
            carbs: r.carbsPerServing * s,
            kcal: r.kcalPerServing * s,
            targetKcal: null,
            isMinor: !showCal
          })}
          <div class="xs bold muted" style="margin-top:4px">Пищевая ценность на 100 г готового блюда</div>
          <div class="macro-pill-grid" ${!showCal ? 'style="grid-template-columns:repeat(3,1fr)"' : ''}>
            ${showCal ? `<div class="macro-pill"><div class="bold">${Math.round(p100Kcal)}</div><div class="xs muted">ккал</div></div>` : ''}
            <div class="macro-pill"><div class="bold">${p100P.toFixed(1)}</div><div class="xs muted">Белки</div></div>
            <div class="macro-pill"><div class="bold">${p100F.toFixed(1)}</div><div class="xs muted">Жиры</div></div>
            <div class="macro-pill"><div class="bold">${p100C.toFixed(1)}</div><div class="xs muted">Углеводы</div></div>
          </div>
          <div class="xs muted">Источник данных: ${escapeHTML(r.nutritionSource || 'Справочник Скурихина / USDA FoodData Central')}</div>
        </div>

        <div class="card stack-sm">
          <div class="bold">Ингредиенты</div>
          ${r.ingredients
            .map(
              (i) => `
            <div class="row-between small" style="padding:5px 8px;background:var(--surface-2);border-radius:10px">
              <span>${escapeHTML(i.foodName)}</span>
              <span class="mono bold">${Math.round(i.grams * factor)} г</span>
            </div>`
            )
            .join('')}
        </div>

        <div class="card stack-sm">
          <div class="bold">Приготовление</div>
          ${r.steps.map((st, i) => `<div class="small">${i + 1}. ${escapeHTML(st)}</div>`).join('')}
        </div>

        ${
          r.substitutions?.length
            ? `<div class="card stack-sm">
                 <div class="bold small">Варианты замены ингредиентов</div>
                 ${r.substitutions.map((sb) => `<div class="xs muted">• ${escapeHTML(sb)}</div>`).join('')}
               </div>`
            : ''
        }

        ${r.allergens?.length ? `<div class="banner banner-warning"><div class="banner-title">Аллергены</div><div class="banner-body">${r.allergens.map((a) => ALLERGENS[a] || a).join(', ')}</div></div>` : ''}

        <div class="card stack-sm">
          <div class="field"><label>Добавить в приём пищи</label>
            <select class="select" id="rec-diary-slot">${Object.entries(MEAL_SLOTS).map(([k, v]) => `<option value="${k}">${v}</option>`).join('')}</select>
          </div>
          <button type="button" class="btn btn-success btn-block" data-action="log-recipe-diary" data-id="${escapeHTML(r.id)}">Добавить в дневник питания</button>
        </div>
      `;
    }
  } else if (modal === 'cooking-mode') {
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const cook = ui.cooking || {};
    const r = allRecipes.find((x) => x.id === cook.recipeId);
    title = r ? r.name : 'Пошаговая готовка';
    if (r) {
      const steps = r.steps?.length ? r.steps : ['Подготовьте все ингредиенты и доведите до готовности.'];
      const idx = Math.max(0, Math.min(steps.length - 1, Number(cook.stepIdx) || 0));
      const stepText = steps[idx];
      const detectedMins = parseStepTimerMinutes(stepText);
      const serv = cook.servings || 1;
      const factor = serv / Math.max(1, r.servings);
      const mm = String(Math.floor((cook.timerLeftSec || 0) / 60)).padStart(2, '0');
      const ss = String((cook.timerLeftSec || 0) % 60).padStart(2, '0');
      const pct = Math.round(((idx + 1) / steps.length) * 100);

      body = `
        <div class="stack-sm">
          <div class="row-between xs muted">
            <span class="bold">Шаг ${idx + 1} из ${steps.length}</span>
            <span class="mono">${pct}%</span>
          </div>
          <div class="progress-track"><div class="progress-fill" style="width:${pct}%"></div></div>
        </div>

        <div class="cook-step-card">
          <div class="xs bold" style="color:var(--accent);text-transform:uppercase">Инструкция шага</div>
          <div style="font-size:16px;line-height:1.5;font-weight:600">${escapeHTML(stepText)}</div>
          <div class="kitchen-timer-bar">
            <div>
              <div class="xs muted">Кухонный таймер</div>
              <div class="bold mono" style="font-size:22px">${mm}:${ss}</div>
            </div>
            <div class="row-wrap" style="gap:6px">
              ${
                cook.timerRunning
                  ? '<button type="button" class="btn btn-sm btn-warning" data-action="cook-timer-pause">⏸ Пауза</button>'
                  : `<button type="button" class="btn btn-sm btn-primary" data-action="cook-timer-start" data-mins="${detectedMins || 5}">▶ ${cook.timerLeftSec > 0 ? 'Продолжить' : `${detectedMins || 5} мин`}</button>`
              }
              <button type="button" class="btn btn-sm btn-neutral" data-action="cook-timer-add" data-secs="60">+1м</button>
              ${cook.timerLeftSec > 0 ? '<button type="button" class="btn btn-sm btn-neutral" data-action="cook-timer-reset">↺</button>' : ''}
            </div>
          </div>
        </div>

        <div class="card stack-sm">
          <div class="bold small">Ингредиенты (на ${serv} порц.)</div>
          ${r.ingredients
            .map((i) => `<div class="row-between xs"><span>${escapeHTML(i.foodName)}</span><span class="mono bold">${Math.round(i.grams * factor)} г</span></div>`)
            .join('')}
        </div>

        <div class="grid-2">
          <button type="button" class="btn btn-neutral" data-action="cook-step-prev" ${idx === 0 ? 'disabled' : ''}>← Назад</button>
          ${
            idx < steps.length - 1
              ? '<button type="button" class="btn btn-primary" data-action="cook-step-next">Следующий шаг →</button>'
              : '<button type="button" class="btn btn-success" data-action="finish-cooking-log">✓ Готово — в дневник</button>'
          }
        </div>
      `;
    }
  } else if (modal === 'fridge') {
    title = 'Продукты в холодильнике';
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const items = state.fridgeItems || [];
    const excluded = state.excludedIngredients || [];
    const pantryText = items.map((x) => x.name).join(', ');
    const matched = (items.length || excluded.length)
      ? PantryRecipeMatcher.sortAndAnnotate(allRecipes, pantryText, {
          excludedList: excluded,
          allergies: state.profile?.allergies || []
        }).slice(0, 18)
      : [];
    const staples = ['Куриная грудка', 'Гречка', 'Рис', 'Яйцо', 'Творог', 'Помидор', 'Картофель', 'Овсянка'];

    body = `
      <div class="card stack-sm">
        <div class="bold small">Что есть дома (${items.length})</div>
        <div class="row-between" style="gap:6px">
          <input class="input" id="fridge-item-name" list="fridge-foods-dl" placeholder="Например: куриная грудка" style="min-height:36px;padding:5px 9px;font-size:13px" />
          <input class="input mono" id="fridge-item-grams" type="number" value="300" min="10" max="5000" style="width:74px;min-height:36px;padding:5px 7px;font-size:13px" />
          <button type="button" class="btn btn-sm btn-primary" data-action="fridge-add-item">+</button>
        </div>
        <datalist id="fridge-foods-dl">${allFoods.slice(0, 280).map((f) => `<option value="${escapeHTML(f.name)}"></option>`).join('')}</datalist>
        <div class="chips-row">
          ${staples.map((st) => `<button type="button" class="chip" data-action="fridge-quick-add" data-val="${escapeHTML(st)}">+ ${escapeHTML(st)}</button>`).join('')}
        </div>
        <div class="grid-2">
          <label class="btn btn-sm btn-secondary" style="cursor:pointer;text-align:center">📷 Добавить по фото
            <input type="file" accept="image/*" style="display:none" data-action="fridge-photo-file" />
          </label>
          <button type="button" class="btn btn-sm btn-neutral" data-action="open-modal" data-modal="barcode">📷 Штрихкод / Упаковка</button>
        </div>
        ${
          items.length
            ? `<div class="row-wrap" style="gap:6px">
                 ${items
                   .map(
                     (it) => `<span class="fridge-chip">${escapeHTML(it.name)} ${it.grams ? `(${it.grams} г)` : ''}<button type="button" class="icon-btn xs" style="width:18px;height:18px" data-action="fridge-remove-item" data-id="${escapeHTML(it.id)}">✕</button></span>`
                   )
                   .join('')}
               </div>`
            : '<div class="xs muted">Добавьте продукты выше — приложение сразу подберёт рецепты и покажет, что нужно докупить.</div>'
        }
      </div>

      <div class="card stack-sm">
        <div class="bold small">Исключить ингредиенты</div>
        <div class="row-between" style="gap:6px">
          <input class="input" id="fridge-exclude-input" placeholder="Например: грибы, лук, свинина" style="min-height:34px;padding:4px 8px;font-size:13px" />
          <button type="button" class="btn btn-sm btn-neutral" data-action="fridge-add-exclude">Исключить</button>
        </div>
        ${
          excluded.length
            ? `<div class="row-wrap" style="gap:6px">
                 ${excluded
                   .map(
                     (ex, idx) => `<span class="fridge-chip exclude">✕ ${escapeHTML(ex)}<button type="button" class="icon-btn xs" style="width:18px;height:18px" data-action="fridge-remove-exclude" data-idx="${idx}">×</button></span>`
                   )
                   .join('')}
               </div>`
            : ''
        }
      </div>

      <div class="card stack-sm">
        <div class="bold small">Подходящие рецепты (${matched.length})</div>
        ${
          matched.length
            ? matched
                .map(({ recipe: r, match }) => {
                  const miss = match?.missingIngredients || [];
                  return `
                    <div class="card stack-sm" style="padding:10px;background:var(--surface-2)">
                      <div class="row-between" style="gap:8px;cursor:pointer" data-action="open-recipe-detail" data-id="${escapeHTML(r.id)}">
                        <div style="min-width:0">
                          <div class="small bold">${escapeHTML(r.name)}</div>
                          <div class="xs muted">Есть ${match?.matched || 0} из ${match?.total || 0} (${match?.pct || 0}%) · ⏱ ${r.prepTimeMinutes} мин · Б ${Math.round(r.proteinPerServing)} г</div>
                        </div>
                        <span class="badge ${match?.pct >= 65 ? 'badge-success' : 'badge-accent'}">${match?.pct || 0}%</span>
                      </div>
                      ${
                        miss.length
                          ? `<div class="row-between" style="gap:8px">
                               <div class="xs muted" style="min-width:0">Докупить: ${escapeHTML(miss.slice(0, 3).map((m) => m.foodName).join(', '))}${miss.length > 3 ? ` + ещё ${miss.length - 3}` : ''}</div>
                               <button type="button" class="btn btn-sm btn-secondary" style="flex-shrink:0" data-action="fridge-add-missing-shopping" data-id="${escapeHTML(r.id)}">+ Докупить</button>
                             </div>`
                          : '<div class="xs" style="color:var(--success)">✓ Все ингредиенты уже есть дома!</div>'
                      }
                    </div>`;
                })
                .join('')
            : '<div class="xs muted">Добавьте 1–2 продукта в холодильник, чтобы увидеть ранжированные блюда.</div>'
        }
      </div>
    `;
  } else if (modal === 'recipe-advisor') {
    title = 'ИИ-шеф: подбор блюд';
    const prompts = [
      'Что приготовить из курицы, риса и помидоров?',
      'Подбери полноценный ужин после тренировки',
      'Что можно приготовить из продуктов, которые есть дома?',
      'Предложи несколько мясных блюд с гарниром',
      'Найди рецепт, который можно приготовить за 20 минут',
      'Составь разнообразное меню на неделю'
    ];
    const hist = ui.advisorHistory || [];
    body = `
      <div class="xs muted">Подбор по базе 1 066+ проверенных рецептов (офлайн, с учётом вашего возраста, аллергий и продуктов дома).</div>
      <div class="chips-row">
        ${prompts.map((q) => `<button type="button" class="chip" data-action="advisor-quick" data-q="${escapeHTML(q)}">${escapeHTML(q)}</button>`).join('')}
      </div>
      <div class="row-between" style="gap:8px">
        <input class="input" id="advisor-input" placeholder="Спросите, что приготовить…" />
        <button type="button" class="btn btn-primary" data-action="advisor-send">Найти</button>
      </div>
      <div class="stack-sm">
        ${
          hist.length
            ? hist
                .slice(-6)
                .map(
                  (msg) => `
                <div class="card stack-sm" style="background:${msg.isUser ? 'var(--accent-soft)' : 'var(--surface)'}">
                  <div class="small ${msg.isUser ? 'bold' : ''}">${escapeHTML(msg.text)}</div>
                  ${
                    msg.needsWeeklyRedirect
                      ? '<button type="button" class="btn btn-sm btn-primary" data-action="advisor-open-week-plan">🗓 Открыть меню на неделю</button>'
                      : ''
                  }
                  ${
                    msg.composedRecipe
                      ? `<div class="card stack-sm" style="padding:10px;background:var(--surface-2);border:1px solid var(--accent)">
                           <div class="small bold">✨ ${escapeHTML(msg.composedRecipe.name)}</div>
                           <div class="xs muted">${Math.round(msg.composedRecipe.kcalPerServing)} ккал · Б ${msg.composedRecipe.proteinPerServing} · Ж ${msg.composedRecipe.fatPerServing} · У ${msg.composedRecipe.carbsPerServing}</div>
                           <button type="button" class="btn btn-sm btn-success" data-action="advisor-save-composed" data-msg-id="${escapeHTML(msg.id)}">💾 Сохранить и открыть рецепт</button>
                         </div>`
                      : ''
                  }
                  ${
                    msg.recipes?.length
                      ? `<div class="stack-sm">
                           ${msg.recipes
                             .map(
                               (r) => `
                             <div class="list-row" data-action="open-recipe-detail" data-id="${escapeHTML(r.id)}">
                               <div style="min-width:0">
                                 <div class="small bold">${escapeHTML(r.name)}</div>
                                 <div class="xs muted">⏱ ${r.prepTimeMinutes} мин · Б ${Math.round(r.proteinPerServing)} г · У ${Math.round(r.carbsPerServing)} г</div>
                               </div>
                               <span class="badge">Открыть</span>
                             </div>`
                             )
                             .join('')}
                         </div>`
                      : ''
                  }
                </div>`
                )
                .join('')
            : '<div class="card xs muted">Выберите один из быстрых запросов выше или напишите свой список ингредиентов и пожеланий.</div>'
        }
      </div>
    `;
  } else if (modal === 'personal-memory') {
    title = 'Персональная память ИИ';
    const meals = ui.personalMeals || [];
    body = `
      <div class="card stack-sm">
        <div class="xs muted">Система запоминает подтверждённые вами блюда (эмбеддинг и состав), чтобы мгновенно узнавать ваши домашние порции без интернета.</div>
        <div class="row-between small">
          <span>Сохранять мини-фото блюда локально</span>
          <label class="ios-switch"><input type="checkbox" ${state.settings.saveVisionPhotoThumbnails ? 'checked' : ''} data-action="toggle-setting" data-key="saveVisionPhotoThumbnails" /><span class="ios-switch-track"></span></label>
        </div>
        ${meals.length ? '<button type="button" class="btn btn-sm btn-danger" data-action="clear-vision-memory">Очистить всю память блюд</button>' : ''}
      </div>
      <div class="stack-sm">
        ${
          meals.length
            ? meals
                .map(
                  (m) => `
                <div class="pmem-item-row">
                  <div style="display:flex;align-items:center;gap:10px;min-width:0">
                    ${m.thumbnailDataUrl ? `<img class="pmem-thumb" src="${escapeHTML(m.thumbnailDataUrl)}" alt="" />` : '<span class="profile-avatar-dot" style="background:var(--accent)">🍽</span>'}
                    <div style="min-width:0">
                      <div class="small bold" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(m.dishName)}</div>
                      <div class="xs muted">${m.totalGrams || 300} г · Подтверждений: ${m.confirmCount || 1} · ${(m.ingredients || []).length} ингр.</div>
                    </div>
                  </div>
                  <button type="button" class="icon-btn xs" data-action="delete-personal-meal" data-id="${escapeHTML(m.id)}" aria-label="Удалить">✕</button>
                </div>`
                )
                .join('')
            : '<div class="card small muted">Память пока пуста. Когда вы подтверждаете и сохраняете распознанное блюдо в дневник, оно автоматически появляется здесь.</div>'
        }
      </div>
    `;
  } else if (modal === 'mealplan') {
    title = 'Автоматический рацион';
    const mp = ui.mealPlan;
    const isMinor = Number(state.profile.age) < 18;
    const recById = Object.fromEntries([...(state.customRecipes || []), ...seed.recipes].map((r) => [r.id, r]));
    body = `
      ${isMinor ? '<div class="banner banner-info"><div class="banner-title">Безопасный рацион (&lt;18 лет)</div><div class="banner-body">Подбираются полноценные блюда без ограничения калорий.</div></div>' : ''}
      <div class="card stack-sm">
        <div class="segmented">
          <button type="button" class="${!mp.weekly ? 'active' : ''}" data-action="mp-set-mode" data-val="0">На день</button>
          <button type="button" class="${mp.weekly ? 'active' : ''}" data-action="mp-set-mode" data-val="1">На неделю</button>
        </div>
        <div class="field"><label>Остатки в холодильнике (через запятую)</label><input class="input" id="mp-leftovers" placeholder="например: творог, гречка" value="${escapeHTML(mp.leftovers)}" /></div>
        <button type="button" class="btn btn-primary btn-block" data-action="generate-mealplan">✨ Составить рацион</button>
      </div>
      ${
        mp.days.length
          ? `<div class="grid-2">
               <button type="button" class="btn btn-secondary" data-action="save-mealplan">Сохранить рацион</button>
               <button type="button" class="btn btn-success" data-action="mp-to-shopping">В список покупок</button>
             </div>
             ${mp.days
               .map(
                 (d, dIdx) => `
               <div class="card stack-sm">
                 <div class="bold">${escapeHTML(d.dayTitle)}</div>
                 ${d.entries
                   .map((e, eIdx) => {
                     const rec = recById[e.recipeId];
                     return `
                     <div class="list-row">
                       <div class="row-wrap" style="gap:10px;flex:1;min-width:0">
                         ${rec?.dishImage ? `<div class="ex-thumb-box img-frame" style="flex:0 0 58px;height:44px"><img src="${escapeHTML(rec.dishImage)}" alt="" loading="lazy" /></div>` : ''}
                         <div style="min-width:0">
                           <div class="xs bold" style="color:var(--accent)">${MEAL_SLOTS[e.slot] || e.slot}</div>
                           <div class="small bold">${escapeHTML(e.title)}</div>
                           <div class="xs muted">Порций: ${e.servings} • Б ${Math.round(e.protein)} Ж ${Math.round(e.fat)} У ${Math.round(e.carbs)}</div>
                         </div>
                       </div>
                       <button type="button" class="btn btn-sm btn-neutral" data-action="mp-swap" data-day="${dIdx}" data-entry="${eIdx}">Заменить</button>
                     </div>
                   `;
                   })
                   .join('')}
               </div>
             `
               )
               .join('')}`
          : ''
      }
    `;
  } else if (modal === 'shopping') {
    title = 'Список покупок';
    const doneCnt = state.shoppingList.filter((i) => i.isChecked).length;
    const totCnt = state.shoppingList.length;
    body = `
      <div class="card row-between" style="gap:8px">
        <input class="input" id="shop-new-name" placeholder="Добавить продукт…" />
        <button type="button" class="btn btn-sm btn-primary" data-action="shop-add">+</button>
      </div>
      ${
        totCnt > 0
          ? `<div class="card stack-sm">
               <div class="row-between xs"><span class="bold">Куплено</span><span class="mono muted">${doneCnt} / ${totCnt}</span></div>
               <div class="progress-track"><div class="progress-fill green" style="width:${Math.round((doneCnt / totCnt) * 100)}%"></div></div>
             </div>`
          : ''
      }
      ${
        totCnt === 0
          ? '<div class="card small muted">Список покупок пуст. Соберите рацион в «Авто-рацион» и нажмите «В список покупок».</div>'
          : `<div class="card stack-sm">
               ${state.shoppingList
                 .map(
                   (item) => `
                 <div class="list-row" data-action="shop-toggle" data-id="${escapeHTML(item.id)}">
                   <span class="small" style="${item.isChecked ? 'text-decoration:line-through;color:var(--text-muted)' : ''}">${item.isChecked ? '☑' : '☐'} ${escapeHTML(item.name)}</span>
                   <span class="xs muted mono">${item.grams > 0 ? `${item.grams} г` : ''}</span>
                 </div>
               `
                 )
                 .join('')}
               <button type="button" class="btn btn-sm btn-neutral" data-action="shop-clear-done">Удалить купленные</button>
             </div>`
      }
    `;
  } else if (modal === 'weight') {
    title = 'Новый замер веса';
    body = `
      <div class="card stack-sm">
        <div class="field"><label>Вес (кг)</label><input class="input" type="number" step="0.1" id="wm-weight" value="${state.profile.weightKg}" /></div>
        <div class="field"><label>Талия (см, опц.)</label><input class="input" type="number" step="0.5" id="wm-waist" placeholder="—" /></div>
        <button type="button" class="btn btn-success btn-block" data-action="save-weight">Сохранить замер</button>
      </div>
    `;
  } else if (modal === 'knowledge') {
    title = 'База знаний';
    const articles = seed.articles.filter((a) => !ui.kbSearch || a.title.toLowerCase().includes(ui.kbSearch.toLowerCase()) || a.topic.toLowerCase().includes(ui.kbSearch.toLowerCase()));
    body = `
      <input type="search" class="input" placeholder="Поиск статьи…" value="${escapeHTML(ui.kbSearch)}" data-ui-input="kbSearch" />
      ${articles
        .map(
          (a) => `
        <div class="card stack-sm" style="cursor:pointer" data-action="open-article" data-id="${escapeHTML(a.id)}">
          <div class="row-between">
            <span class="badge badge-accent">${escapeHTML(a.topic)}</span>
            <span class="xs muted">⏱ ${a.readTimeMinutes} мин</span>
          </div>
          <div class="bold small">${escapeHTML(a.title)}</div>
          <div class="xs muted">${escapeHTML(a.summary)}</div>
        </div>
      `
        )
        .join('')}
    `;
  } else if (modal === 'article-detail') {
    const a = seed.articles.find((x) => x.id === ui.detailId);
    if (a) {
      title = a.topic;
      body = `
        <h2 style="margin:0">${escapeHTML(a.title)}</h2>
        <div class="small muted">${escapeHTML(a.summary)}</div>
        ${a.sections.map((s) => `<div class="card stack-sm"><div class="bold">${escapeHTML(s.heading)}</div><div class="small">${escapeHTML(s.body)}</div></div>`).join('')}
        <div class="card stack-sm"><div class="bold">Выводы</div>${a.takeaways.map((t) => `<div class="small">✓ ${escapeHTML(t)}</div>`).join('')}</div>
        <div class="card stack-sm"><div class="bold small">Источники</div>${a.sources.map((s) => `<div class="xs muted">• ${escapeHTML(s)}</div>`).join('')}</div>
      `;
    }
  } else if (modal === 'ai') {
    title = 'ИИ-помощник';
    const quick = [
      'Почему у меня перестал расти жим лёжа?',
      'Чем заменить жим гантелей?',
      'Сколько белка мне нужно в день?',
      'Достаточно ли упражнений на спину в моей программе?',
      'Проанализируй мои результаты за последний месяц',
      'Предложи сбалансированный обед после тренировки'
    ];
    body = `
      <div class="card row-between small">
        <span>Разрешить анализ моих тренировок</span>
        <label class="ios-switch"><input type="checkbox" ${state.settings.shareTrainingDataWithAI ? 'checked' : ''} data-action="toggle-ai-consent" /><span class="ios-switch-track"></span></label>
      </div>
      <div class="chips-row">
        ${quick.map((q) => `<button type="button" class="chip" data-action="ai-quick" data-q="${escapeHTML(q)}">${escapeHTML(q)}</button>`).join('')}
      </div>
      <div class="stack-sm" id="ai-chat-list">
        ${state.aiMessages.map((m) => `<div class="chat-bubble ${m.isUser ? 'chat-user' : 'chat-bot'}">${escapeHTML(m.text)}</div>`).join('')}
      </div>
      <div class="row-between" style="gap:8px;margin-top:auto">
        <input class="input" id="ai-input" placeholder="Задайте вопрос…" />
        <button type="button" class="btn btn-primary" data-action="ai-send">Отпр.</button>
      </div>
    `;
  } else if (modal === 'edit-profile') {
    title = 'Параметры профиля';
    const p = state.profile;
    const epColor = ui.editProfileColor || p.avatarColor || '#FF4528';
    body = `
      <div class="card stack-sm">
        <div class="grid-2">
          <div class="field"><label>Имя</label><input class="input" id="ep-name" value="${escapeHTML(p.name)}" /></div>
          <div class="field"><label>Логин @</label><input class="input" id="ep-username" value="${escapeHTML(p.username || '')}" placeholder="artem" /></div>
        </div>
        <div class="field"><label>Цвет аватара</label>
          <div class="profile-color-row">
            ${AVATAR_COLORS.map((col) => `<button type="button" class="profile-color-dot ${epColor === col ? 'active' : ''}" style="background:${col}" data-action="ep-pick-color" data-val="${col}" aria-label="Цвет ${col}"></button>`).join('')}
          </div>
        </div>
        <div class="grid-2">
          <div class="field"><label>Новый PIN (4 цифры, опц.)</label><input class="input" type="password" inputmode="numeric" maxlength="4" id="ep-pin" placeholder="Не менять" /></div>
          <div class="field"><label>&nbsp;</label><button type="button" class="btn btn-sm btn-neutral btn-block" data-action="clear-profile-pin">Снять PIN-код</button></div>
        </div>
        <div class="grid-3">
          <div class="field"><label>Возраст</label><input class="input" type="number" id="ep-age" value="${p.age}" /></div>
          <div class="field"><label>Рост (см)</label><input class="input" type="number" id="ep-height" value="${p.heightCm}" /></div>
          <div class="field"><label>Вес (кг)</label><input class="input" type="number" step="0.5" id="ep-weight" value="${p.weightKg}" /></div>
        </div>
        <div class="field"><label>Опыт</label><select class="select" id="ep-exp">${Object.entries(EXPERIENCE_LEVELS).map(([k, v]) => `<option value="${k}" ${p.experienceLevel === k ? 'selected' : ''}>${v.name}</option>`).join('')}</select></div>
        <div class="field"><label>Цель</label><select class="select" id="ep-goal">${availableGoalsForAge(p.age).map((g) => `<option value="${g}" ${p.primaryGoal === g ? 'selected' : ''}>${TRAINING_GOALS[g]}</option>`).join('')}</select></div>
        <div class="field"><label>Дней в неделю</label><input class="input" type="number" min="2" max="6" id="ep-days" value="${p.trainingDaysPerWeek}" /></div>
        <div class="field"><label>Бюджет питания</label><select class="select" id="ep-budget">${Object.entries(BUDGET_TIERS).map(([k, v]) => `<option value="${k}" ${p.budgetTier === k ? 'selected' : ''}>${v.name}</option>`).join('')}</select></div>
        <button type="button" class="btn btn-success btn-block" data-action="save-profile">Сохранить изменения</button>
      </div>
    `;
  } else if (modal === 'profiles') {
    title = 'Профили на устройстве';
    const reg = ui.profilesList || { activeProfileId: null, accounts: [] };
    const accounts = reg.accounts || [];
    body = `
      <div class="card stack-sm">
        <div class="bold small">Сохранённые аккаунты (${accounts.length})</div>
        <div class="xs muted">Каждый профиль хранит свою программу, историю тренировок, рекорды и дневник питания. При обновлении версии данные автоматически мигрируются.</div>
        ${
          accounts.length
            ? accounts
                .map((acc) => {
                  const isAct = acc.id === reg.activeProfileId && state.profile.hasCompletedOnboarding;
                  const ini = escapeHTML((acc.displayName || 'А').trim().charAt(0).toUpperCase() || 'А');
                  return `
                    <div class="profile-account-row ${isAct ? 'is-active' : ''}">
                      <div style="display:flex;align-items:center;gap:10px;min-width:0">
                        <span class="profile-avatar-dot" style="background:${escapeHTML(acc.avatarColor || '#FF4528')}">${ini}</span>
                        <div style="min-width:0">
                          <div class="bold small" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(acc.displayName)} ${acc.pinHash ? '🔒' : ''}</div>
                          <div class="xs muted">@${escapeHTML(acc.username || 'atlet')} · Трен: ${acc.sessionsCount || 0} · Еда: ${acc.diaryCount || 0}</div>
                        </div>
                      </div>
                      <div style="display:flex;gap:6px;flex-shrink:0">
                        ${
                          isAct
                            ? '<span class="badge badge-accent">Активен</span>'
                            : `<button type="button" class="btn btn-sm btn-primary" data-action="switch-profile" data-id="${escapeHTML(acc.id)}">Войти</button>
                               <button type="button" class="btn btn-sm btn-neutral" data-action="delete-profile" data-id="${escapeHTML(acc.id)}" aria-label="Удалить">✕</button>`
                        }
                      </div>
                    </div>
                  `;
                })
                .join('')
            : '<div class="small muted">На этом устройстве пока нет завершённых профилей.</div>'
        }
        ${
          ui.pinPromptProfileId
            ? `<div class="card stack-sm" style="background:var(--surface-2);border:1px solid var(--accent)">
                 <div class="bold small">Введите PIN-код для входа</div>
                 ${ui.pinError ? `<div class="xs" style="color:var(--danger)">${escapeHTML(ui.pinError)}</div>` : ''}
                 <div class="row-between" style="gap:8px">
                   <input class="input" type="password" inputmode="numeric" maxlength="4" id="pin-unlock-input" placeholder="4 цифры" style="flex:1" />
                   <button type="button" class="btn btn-sm btn-primary" data-action="confirm-pin-switch" data-id="${escapeHTML(ui.pinPromptProfileId)}">Открыть</button>
                 </div>
               </div>`
            : ''
        }
      </div>
      <div class="stack-sm">
        <button type="button" class="btn btn-primary btn-block" data-action="start-new-profile">+ Создать новый профиль</button>
        <button type="button" class="btn btn-secondary btn-block" data-action="open-modal" data-modal="profile-sync">🔑 Восстановить по коду / файлу / облаку</button>
      </div>
    `;
  } else if (modal === 'profile-sync') {
    title = 'Защита и перенос профиля';
    const snaps = ui.profileSnapshots || [];
    const syncSt = ui.syncModal || {};
    const reasonLabel = (r) => ({ app_update: 'Обновление', auto_daily: 'Авто-снимок', manual: 'Вручную', created: 'Создание' }[r] || 'Снимок');
    const hasCloudUrl = Boolean((syncSt.serverUrl || state.settings.syncBackendURL || state.settings.aiBackendURL || '').trim());
    body = `
      <div class="card stack-sm">
        <div class="bold small">1. Код переноса профиля (офлайн, без интернета)</div>
        <div class="xs muted">Сохраните код в Заметки или Telegram — при обновлении браузера, очистке кэша или смене iPhone он полностью восстановит профиль и все тренировки.</div>
        ${
          state.profile.hasCompletedOnboarding
            ? `<button type="button" class="btn btn-primary btn-block" data-action="generate-sync-code">Создать и скопировать код профиля</button>`
            : '<div class="xs muted">Сначала завершите настройку профиля или вставьте готовый код ниже.</div>'
        }
        ${
          syncSt.generatedCode
            ? `<textarea class="sync-code-box" readonly>${escapeHTML(syncSt.generatedCode)}</textarea>
               <button type="button" class="btn btn-sm btn-secondary btn-block" data-action="copy-sync-code">📋 Скопировать код ещё раз</button>`
            : ''
        }
        <textarea class="sync-code-box" id="import-sync-code-input" placeholder="Вставьте код вида ATLET1G:... или ATLET1J:... для восстановления"></textarea>
        <button type="button" class="btn btn-success btn-block" data-action="restore-sync-code">Восстановить профиль по коду</button>
      </div>

      <div class="card stack-sm">
        <div class="bold small">2. Файл профиля (iPhone «Файлы» / iCloud Drive)</div>
        <div class="grid-2">
          <button type="button" class="btn btn-secondary" data-action="export-backup">Сохранить файл</button>
          <label class="btn btn-neutral" style="cursor:pointer;text-align:center">
            Загрузить файл
            <input type="file" accept="application/json,.json" style="display:none" data-action="import-backup-file" />
          </label>
        </div>
      </div>

      <div class="card stack-sm">
        <div class="row-between">
          <div class="bold small">3. Точки отката (IndexedDB)</div>
          <button type="button" class="btn btn-sm btn-neutral" data-action="create-snapshot">+ Снимок</button>
        </div>
        <div class="xs muted">Автоматически создаются при обновлении версии (${APP_VERSION}) и раз в день.</div>
        ${
          snaps.length
            ? snaps
                .map(
                  (s) => `
                  <div class="snapshot-row">
                    <div>
                      <div class="bold xs">${reasonLabel(s.reason)} · v${escapeHTML(s.appVersion || APP_VERSION)}</div>
                      <div class="xs muted">${new Date(s.createdAt).toLocaleString('ru-RU', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' })} · Трен: ${s.sessionsCount}, Еда: ${s.diaryCount}</div>
                    </div>
                    <button type="button" class="btn btn-sm btn-secondary" data-action="restore-snapshot" data-id="${escapeHTML(s.id)}">Откатить</button>
                  </div>`
                )
                .join('')
            : '<div class="xs muted">Снимки появятся сразу после сохранения профиля.</div>'
        }
      </div>

      <div class="card stack-sm">
        <div class="bold small">4. Облачная синхронизация (опционально)</div>
        <div class="xs muted">Хранит зашифрованный ключом SHA-256 профиль на вашем сервере или Cloudflare Worker (см. <b>server/README.md</b>).</div>
        <input class="input" id="cloud-sync-url" placeholder="https://ваш-бэкенд.workers.dev" value="${escapeHTML(syncSt.serverUrl || state.settings.syncBackendURL || state.settings.aiBackendURL || '')}" />
        <div class="grid-2">
          <input class="input" id="cloud-sync-user" placeholder="@логин" value="${escapeHTML(syncSt.username || state.profile.username || '')}" />
          <input class="input" type="password" id="cloud-sync-pass" placeholder="Пароль синхр. (4+)" value="${escapeHTML(syncSt.password || '')}" />
        </div>
        <div class="row-between small"><span>Авто-синхронизация (при наличии сервера)</span><label class="ios-switch"><input type="checkbox" ${state.settings.autoCloudSync ? 'checked' : ''} data-action="toggle-setting" data-key="autoCloudSync" /><span class="ios-switch-track"></span></label></div>
        <div class="grid-2">
          <button type="button" class="btn btn-secondary" data-action="cloud-profile-push" ${!hasCloudUrl || !state.profile.hasCompletedOnboarding ? '' : ''}>☁️ Сохранить</button>
          <button type="button" class="btn btn-primary" data-action="cloud-profile-pull">☁️ Загрузить</button>
        </div>
      </div>
    `;
  } else if (modal === 'settings') {
    title = 'Настройки';
    const s = state.settings;
    body = `
      <div class="card stack-sm">
        <div class="field"><label>Тема оформления</label>
          <select class="select" data-action="set-theme">
            <option value="system" ${s.themeMode === 'system' ? 'selected' : ''}>Системная</option>
            <option value="light" ${s.themeMode === 'light' ? 'selected' : ''}>Светлая</option>
            <option value="dark" ${s.themeMode === 'dark' ? 'selected' : ''}>Тёмная</option>
          </select>
        </div>
        <div class="field"><label>Алгоритм прогрессии</label>
          <select class="select" data-action="set-prog-mode">
            ${Object.entries(PROGRESSION_MODES).map(([k, v]) => `<option value="${k}" ${s.progressionMode === k ? 'selected' : ''}>${v}</option>`).join('')}
          </select>
        </div>
        <div class="row-between small"><span>Звук окончания отдыха</span><label class="ios-switch"><input type="checkbox" ${s.enableRestSound ? 'checked' : ''} data-action="toggle-setting" data-key="enableRestSound" /><span class="ios-switch-track"></span></label></div>
        ${Number(state.profile.age) >= 18 ? `<div class="row-between small"><span>Показывать калории (18+)</span><label class="ios-switch"><input type="checkbox" ${s.showCaloriesForAdult ? 'checked' : ''} data-action="toggle-setting" data-key="showCaloriesForAdult" /><span class="ios-switch-track"></span></label></div>` : ''}
      </div>
      <div class="card stack-sm">
        <div class="bold small">Офлайн-нейросеть распознавания еды (ONNX на устройстве)</div>
        <div class="xs muted">Модели кэшируются в IndexedDB (MobileCLIP-S0 21.8 МБ, ансамбль +127 МБ) и работают полностью без интернета.</div>
        <div class="row-between small"><span>Персонализация (память моих блюд)</span><label class="ios-switch"><input type="checkbox" ${s.allowVisionSelfLearning !== false ? 'checked' : ''} data-action="toggle-setting" data-key="allowVisionSelfLearning" /><span class="ios-switch-track"></span></label></div>
        <div class="row-between small"><span>Сохранять мини-фото в память</span><label class="ios-switch"><input type="checkbox" ${s.saveVisionPhotoThumbnails ? 'checked' : ''} data-action="toggle-setting" data-key="saveVisionPhotoThumbnails" /><span class="ios-switch-track"></span></label></div>
        <div class="xs muted">Сохранено в кэше: ${ui.vision.engineStatus?.totalMB || 0} МБ • Личная память блюд: ${ui.vision.engineStatus?.memoryCount || 0}</div>
        <div class="grid-2">
          <button type="button" class="btn btn-sm btn-neutral" data-action="clear-vision-models">Очистить кэш моделей</button>
          <button type="button" class="btn btn-sm btn-secondary" data-action="open-modal" data-modal="personal-memory">🧠 Память блюд</button>
        </div>
      </div>
      <div class="card stack-sm">
        <div class="bold small">Серверный бэкенд ИИ и баз питания (опционально)</div>
        <div class="xs muted">API-ключи Gemini / OpenAI / USDA хранятся исключительно на сервере (см. <b>server/README.md</b>), никогда не встраиваются в приложение.</div>
        <input class="input" id="set-ai-url" placeholder="https://ваш-бэкенд.workers.dev" value="${escapeHTML(s.aiBackendURL || '')}" />
        <input class="input" id="set-ai-token" type="password" placeholder="Токен доступа сервера (опционально)" value="${escapeHTML(s.aiToken || '')}" />
        <div class="grid-2">
          <button type="button" class="btn btn-sm btn-neutral" data-action="save-ai-url">Сохранить</button>
          <button type="button" class="btn btn-sm btn-secondary" data-action="check-ai-health">Проверить</button>
        </div>
        ${
          ui.aiHealth
            ? `<div class="xs muted"><span class="status-dot ${ui.aiHealth.ok ? 'ok' : 'err'}"></span>${escapeHTML(ui.aiHealth.ok ? `Подключено: ${ui.aiHealth.provider} (${ui.aiHealth.model})` : ui.aiHealth.error || 'Нет соединения')}</div>`
            : ''
        }
        <div class="row-between small"><span>Отправлять фото блюд на сервер ИИ</span><label class="ios-switch"><input type="checkbox" ${s.allowFoodPhotoAI ? 'checked' : ''} data-action="toggle-setting" data-key="allowFoodPhotoAI" /><span class="ios-switch-track"></span></label></div>
        <div class="row-between small"><span>Поиск продуктов в USDA FDC</span><label class="ios-switch"><input type="checkbox" ${s.usdaEnabled !== false ? 'checked' : ''} data-action="toggle-setting" data-key="usdaEnabled" /><span class="ios-switch-track"></span></label></div>
      </div>
      <div class="card stack-sm">
        <div class="bold small">Резервное копирование</div>
        <button type="button" class="btn btn-primary btn-block" data-action="open-modal" data-modal="profile-sync">🔐 Код переноса, снимки и облако</button>
        <button type="button" class="btn btn-secondary btn-block" data-action="export-backup">Экспорт всех данных (JSON)</button>
        <label class="btn btn-neutral btn-block" style="cursor:pointer">
          Восстановить из файла (JSON)
          <input type="file" accept="application/json" style="display:none" data-action="import-backup-file" />
        </label>
        <button type="button" class="btn btn-danger btn-block" data-action="reset-all-data">Удалить все данные</button>
      </div>
      <div class="xs muted">Упражнения: yuhonas/free-exercise-db (Unlicense) • Анатомия: react-native-body-highlighter (MIT) • Продукты: Open Food Facts (ODbL) • Данные хранятся локально.</div>
    `;
  }

  return `
    <div class="modal-backdrop" data-modal-backdrop="1">
      <div class="sheet${animateModal ? ' anim-enter' : ''}">
        <div class="sheet-grabber"></div>
        <div class="sheet-header">
          <h3 class="sheet-title">${escapeHTML(title)}</h3>
          <button type="button" class="sheet-close-btn" data-action="close-modal" aria-label="Закрыть">✕</button>
        </div>
        <div class="sheet-body">${body}</div>
      </div>
    </div>
  `;
}

function renderCalendarCard(ui, state) {
  const d = new Date(ui.calYear, ui.calMonth, 1);
  const monthLabel = d.toLocaleDateString('ru-RU', { month: 'long', year: 'numeric' });
  const daysInMonth = new Date(ui.calYear, ui.calMonth + 1, 0).getDate();
  const lead = (d.getDay() + 6) % 7;
  const sessionDays = new Set(state.sessions.map((s) => dayKeyForDate(s.finishedAt)));
  const plannedJsDays = new Set(
    (state.profile.preferredDays || []).map((id) => DAYS_OF_WEEK.find((x) => x.id === id)?.jsDay).filter((x) => x !== undefined)
  );
  const todayStr = dayKeyForDate();

  let cells = '';
  for (let i = 0; i < lead; i++) cells += '<div></div>';
  for (let day = 1; day <= daysInMonth; day++) {
    const cur = new Date(ui.calYear, ui.calMonth, day);
    const key = dayKeyForDate(cur);
    let cls = 'cal-rest';
    if (sessionDays.has(key)) cls = 'cal-completed';
    else if (plannedJsDays.has(cur.getDay())) cls = key >= todayStr ? 'cal-planned' : 'cal-missed';
    if (ui.selectedCalDate === key) cls += ' cal-selected';
    cells += `<button type="button" class="cal-cell ${cls}" data-action="pick-cal-date" data-date="${key}">${day}</button>`;
  }

  return `
    <div class="card stack-sm">
      <div class="row-between">
        <button type="button" class="icon-btn small" data-action="shift-cal" data-delta="-1">‹</button>
        <span class="bold small">${escapeHTML(monthLabel)}</span>
        <button type="button" class="icon-btn small" data-action="shift-cal" data-delta="1">›</button>
      </div>
      <div class="cal-grid xs muted"><div>Пн</div><div>Вт</div><div>Ср</div><div>Чт</div><div>Пт</div><div>Сб</div><div>Вс</div></div>
      <div class="cal-grid">${cells}</div>
      <div class="row-wrap xs muted" style="justify-content:center">
        <span>🟢 Выполнено</span><span>🔵 План</span><span>🔴 Пропуск</span><span>⚪ Отдых</span>
      </div>
    </div>
  `;
}
