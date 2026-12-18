import { EQUIPMENT_LIST, MUSCLE_GROUPS } from './constants.js';
import {
  ExerciseSubstitutionEngine,
  ProgressionAnalyzer,
  StrengthMetricsCalculator,
  formatWeight,
  uid
} from './engines.js';
import { escapeHTML } from './charts.js';

export class ActiveWorkoutController {
  constructor(ctx) {
    this.ctx = ctx; // { getState, getSeed, save, rerender, toast }
    this.isOpen = false;
    this.activeExerciseIdx = 0;
    this.demoPlaying = true;
    this.demoFrame = 0; // 0 = start, 1 = end
    this.demoInterval = null;
    this.restRunning = false;
    this.restTotal = 90;
    this.restEndMs = 0;
    this.restRemaining = 0;
    this.elapsedInterval = null;
    this.restInterval = null;
    this.subModal = null; // null | 'swap' | 'add' | 'finish' | 'info'
    this.swapIndex = 0;
    this.swapStrict = true;
    this.addSearch = '';
    this.finishRPE = 7.5;
    this.finishNotes = '';
    this.wakeLock = null;
    this._wasOpen = false;
    this._lastRenderedExIdx = -1;
    this._preloadedUrls = new Set();
  }

  async _acquireWakeLock() {
    if (this.wakeLock || !navigator.wakeLock?.request) return;
    try {
      this.wakeLock = await navigator.wakeLock.request('screen');
      this.wakeLock.addEventListener?.('release', () => {
        this.wakeLock = null;
      });
    } catch {}
  }

  async _releaseWakeLock() {
    if (!this.wakeLock) return;
    try {
      await this.wakeLock.release();
    } catch {}
    this.wakeLock = null;
  }

  syncWakeLockOnVisibility() {
    if (this.isOpen && !document.hidden) this._acquireWakeLock();
  }

  _preloadAdjacentExercises(d, exById) {
    if (!d?.exercises?.length) return;
    for (const offset of [1, -1, 2]) {
      const candidate = d.exercises[this.activeExerciseIdx + offset];
      if (!candidate) continue;
      const cat = exById[candidate.exerciseId];
      for (const src of [candidate.startImage || cat?.startImage, candidate.endImage || cat?.endImage]) {
        if (src && !this._preloadedUrls.has(src)) {
          this._preloadedUrls.add(src);
          const img = new Image();
          img.decoding = 'async';
          img.src = src;
        }
      }
    }
  }

  initFromSavedDraft() {
    const draft = this.ctx.getState().activeDraft;
    if (draft && draft.exercises) {
      this._startElapsedTicker();
      this._startDemoTicker();
    }
  }

  startFromDay(program, day) {
    const state = this.ctx.getState();
    const seed = this.ctx.getSeed();
    const allEx = [...seed.exercises, ...state.customExercises];
    const exById = Object.fromEntries(allEx.map((e) => [e.id, e]));
    const sortedSessions = [...state.sessions].sort((a, b) => new Date(b.finishedAt) - new Date(a.finishedAt));

    const prevSetsFor = (exId) => {
      for (const s of sortedSessions) {
        const found = (s.exercises || []).find((e) => e.exerciseId === exId && !e.isSkipped);
        if (found) {
          const working = (found.sets || []).filter((st) => st.setType !== 'warmup' && st.isCompleted);
          if (working.length) return working;
        }
      }
      return [];
    };

    const exercises = (day.exercises || []).map((planned) => {
      const catEx = exById[planned.exerciseId];
      const prev = prevSetsFor(planned.exerciseId);
      const sets = [];

      for (let w = 0; w < (planned.warmupSets || 0); w++) {
        const baseW = planned.recommendedWeightKg || prev[0]?.weightKg || 20;
        const warmW = Math.max(0, Math.round((baseW * (w === 0 ? 0.5 : 0.72)) / 2.5) * 2.5);
        sets.push({
          id: uid('set'),
          setNumber: w + 1,
          setType: 'warmup',
          weightKg: warmW,
          reps: 8,
          rir: null,
          previousSummary: null,
          isCompleted: false,
          isPersonalRecord: false
        });
      }

      const workingCount = Math.max(1, planned.workingSets || 3);
      for (let i = 0; i < workingCount; i++) {
        const p = i < prev.length ? prev[i] : prev[prev.length - 1];
        sets.push({
          id: uid('set'),
          setNumber: i + 1,
          setType: planned.hasDropSet && i === workingCount - 1 ? 'dropSet' : 'working',
          weightKg: p ? p.weightKg : (planned.recommendedWeightKg || 0),
          reps: p ? p.reps : (planned.repMin || 8),
          rir: planned.targetRIR ?? 2,
          previousSummary: p ? `${formatWeight(p.weightKg)} кг × ${p.reps}` : null,
          isCompleted: false,
          isPersonalRecord: false
        });
      }

      return {
        id: uid('aex'),
        exerciseId: planned.exerciseId,
        exerciseName: catEx?.name || planned.exerciseName || planned.exerciseId,
        primaryMuscle: catEx?.primaryMuscle || planned.primaryMuscle || 'chest',
        secondaryMuscles: catEx?.secondaryMuscles || [],
        equipment: catEx?.equipment || planned.equipment || 'barbell',
        startImage: catEx?.startImage || null,
        endImage: catEx?.endImage || null,
        targetRepMin: planned.repMin || 8,
        targetRepMax: planned.repMax || 12,
        restSeconds: planned.restSeconds || 90,
        targetRIR: planned.targetRIR ?? 2,
        supersetGroup: planned.supersetGroup || null,
        notes: planned.notes || '',
        isSkipped: false,
        sets
      };
    });

    state.activeDraft = {
      programId: program?.id || null,
      programName: program?.name || 'Свободная тренировка',
      dayName: day.name || 'Тренировка',
      startedAt: new Date().toISOString(),
      isPaused: false,
      pausedAt: null,
      accumulatedPausedSeconds: 0,
      exercises,
      notes: ''
    };
    this.ctx.save();
    this.activeExerciseIdx = 0;
    this.demoPlaying = true;
    this.demoFrame = 0;
    this.isOpen = true;
    this.subModal = null;
    this._startElapsedTicker();
    this._startDemoTicker();
    this.ctx.rerender();
  }

  startQuickFree() {
    this.startFromDay(null, { name: 'Свободная тренировка', exercises: [] });
  }

  getElapsedSeconds() {
    const d = this.ctx.getState().activeDraft;
    if (!d) return 0;
    const startMs = new Date(d.startedAt).getTime();
    const endMs = d.isPaused && d.pausedAt ? new Date(d.pausedAt).getTime() : Date.now();
    return Math.max(0, Math.floor((endMs - startMs) / 1000) - (d.accumulatedPausedSeconds || 0));
  }

  formatDuration(sec) {
    const h = Math.floor(sec / 3600);
    const m = Math.floor((sec % 3600) / 60);
    const s = sec % 60;
    const p = (n) => String(n).padStart(2, '0');
    return h > 0 ? `${h}:${p(m)}:${p(s)}` : `${p(m)}:${p(s)}`;
  }

  startRest(seconds) {
    const clamped = Math.max(5, Number(seconds) || 90);
    this.restTotal = clamped;
    this.restEndMs = Date.now() + clamped * 1000;
    this.restRemaining = clamped;
    this.restRunning = true;
    clearInterval(this.restInterval);
    this.restInterval = setInterval(() => this._tickRest(), 500);
  }

  adjustRest(delta) {
    if (!this.restRunning) return;
    this.restEndMs += delta * 1000;
    this.restTotal = Math.max(this.restTotal, Math.ceil((this.restEndMs - Date.now()) / 1000));
    this._tickRest();
  }

  stopRest() {
    clearInterval(this.restInterval);
    this.restRunning = false;
    this.restRemaining = 0;
    this.renderOnlyActiveOverlay();
  }

  _tickRest() {
    if (!this.restRunning) return;
    const diff = Math.ceil((this.restEndMs - Date.now()) / 1000);
    if (diff <= 0) {
      clearInterval(this.restInterval);
      this.restRunning = false;
      this.restRemaining = 0;
      this._playRestChime();
      this.ctx.toast('Отдых завершён — следующий подход!');
      this.renderOnlyActiveOverlay();
      return;
    }
    this.restRemaining = diff;
    const timeEl = document.getElementById('aw-rest-time');
    const ringEl = document.getElementById('aw-rest-ring-circle');
    const linearEl = document.getElementById('aw-rest-linear-fill');
    const miniEl = document.getElementById('mini-workout-elapsed');
    const frac = Math.min(1, Math.max(0, diff / Math.max(1, this.restTotal)));
    if (timeEl) timeEl.textContent = this.formatDuration(diff);
    if (ringEl) {
      const circ = Number(ringEl.dataset.circ) || 106.8;
      ringEl.setAttribute('stroke-dashoffset', (circ * (1 - frac)).toFixed(1));
    }
    if (linearEl) {
      linearEl.style.width = `${Math.round(frac * 100)}%`;
    }
    if (miniEl) {
      miniEl.textContent = `Отдых: ${this.formatDuration(diff)}`;
    }
    if (!timeEl && this.isOpen) {
      this.renderOnlyActiveOverlay();
    }
  }

  _startDemoTicker() {
    clearInterval(this.demoInterval);
    this.demoInterval = setInterval(() => {
      if (!this.isOpen || !this.demoPlaying) return;
      this.demoFrame = this.demoFrame === 0 ? 1 : 0;
      const img0 = document.getElementById('aw-demo-img-0');
      const img1 = document.getElementById('aw-demo-img-1');
      const phaseLbl = document.getElementById('aw-demo-phase');
      if (img0 && img1) {
        img0.style.opacity = this.demoFrame === 0 ? '1' : '0';
        img1.style.opacity = this.demoFrame === 1 ? '1' : '0';
      }
      if (phaseLbl) {
        phaseLbl.textContent = this.demoFrame === 0 ? 'Исходное' : 'Конечное';
      }
    }, 1150);
  }

  _playRestChime() {
    if (navigator.vibrate) navigator.vibrate([120, 80, 120]);
    if (!this.ctx.getState().settings.enableRestSound) return;
    try {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (!AudioCtx) return;
      const ac = new AudioCtx();
      const osc = ac.createOscillator();
      const gain = ac.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(880, ac.currentTime);
      gain.gain.setValueAtTime(0.15, ac.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.001, ac.currentTime + 0.45);
      osc.connect(gain);
      gain.connect(ac.destination);
      osc.start();
      osc.stop(ac.currentTime + 0.45);
    } catch {}
  }

  _startElapsedTicker() {
    clearInterval(this.elapsedInterval);
    this.elapsedInterval = setInterval(() => {
      const el = document.getElementById('aw-elapsed');
      if (el) el.textContent = this.formatDuration(this.getElapsedSeconds());
      const mini = document.getElementById('mini-workout-elapsed');
      if (mini) {
        mini.textContent = this.restRunning
          ? `Отдых: ${this.formatDuration(this.restRemaining)}`
          : `Идёт тренировка • ${this.formatDuration(this.getElapsedSeconds())}`;
      }
    }, 1000);
  }

  toggleSet(exIdx, setIdx) {
    const d = this.ctx.getState().activeDraft;
    if (!d?.exercises[exIdx]?.sets[setIdx]) return;
    const target = d.exercises[exIdx].sets[setIdx];
    target.isCompleted = !target.isCompleted;
    this.ctx.save();
    if (target.isCompleted) {
      if (navigator.vibrate) navigator.vibrate(25);
      this.startRest(d.exercises[exIdx].restSeconds);
    }
    this.renderOnlyActiveOverlay();
  }

  updateSetField(exIdx, setIdx, field, value) {
    const d = this.ctx.getState().activeDraft;
    if (!d?.exercises[exIdx]?.sets[setIdx]) return;
    d.exercises[exIdx].sets[setIdx][field] = Math.max(0, Number(value) || 0);
    (this.ctx.scheduleSave || this.ctx.save)();
  }

  cycleSetType(exIdx, setIdx) {
    const d = this.ctx.getState().activeDraft;
    const s = d?.exercises[exIdx]?.sets[setIdx];
    if (!s) return;
    s.setType = s.setType === 'working' ? 'warmup' : s.setType === 'warmup' ? 'dropSet' : 'working';
    this.ctx.save();
    this.renderOnlyActiveOverlay();
  }

  applySuggestedWeight(exIdx, newWeight) {
    const d = this.ctx.getState().activeDraft;
    const ex = d?.exercises[exIdx];
    if (!ex) return;
    for (const s of ex.sets) {
      if (s.setType !== 'warmup' && !s.isCompleted) {
        s.weightKg = newWeight;
        s.reps = ex.targetRepMin;
      }
    }
    this.ctx.save();
    this.ctx.toast(`Вес ${formatWeight(newWeight)} кг применён`);
    this.renderOnlyActiveOverlay();
  }

  addSet(exIdx) {
    const d = this.ctx.getState().activeDraft;
    const ex = d?.exercises[exIdx];
    if (!ex) return;
    const last = ex.sets[ex.sets.length - 1];
    ex.sets.push({
      id: uid('set'),
      setNumber: ex.sets.filter((s) => s.setType === 'working').length + 1,
      setType: 'working',
      weightKg: last ? last.weightKg : 0,
      reps: last ? last.reps : ex.targetRepMin,
      rir: ex.targetRIR,
      previousSummary: null,
      isCompleted: false,
      isPersonalRecord: false
    });
    this.ctx.save();
    this.renderOnlyActiveOverlay();
  }

  removeSet(exIdx) {
    const d = this.ctx.getState().activeDraft;
    const ex = d?.exercises[exIdx];
    if (!ex || ex.sets.length <= 1) return;
    ex.sets.pop();
    this.ctx.save();
    this.renderOnlyActiveOverlay();
  }

  addExerciseFromCatalog(exercise) {
    const state = this.ctx.getState();
    const d = state.activeDraft;
    if (!d) {
      // Allow adding from Exercise Library even when no workout is active yet!
      this.startFromDay(null, {
        name: 'Свободная тренировка',
        exercises: [{
          exerciseId: exercise.id,
          exerciseName: exercise.name,
          primaryMuscle: exercise.primaryMuscle,
          equipment: exercise.equipment,
          warmupSets: exercise.isCompound ? 1 : 0,
          workingSets: 3,
          repMin: 8,
          repMax: 12,
          restSeconds: 90,
          targetRIR: 2
        }]
      });
      return;
    }

    const sorted = [...state.sessions].sort((a, b) => new Date(b.finishedAt) - new Date(a.finishedAt));
    let prev = [];
    for (const s of sorted) {
      const found = (s.exercises || []).find((e) => e.exerciseId === exercise.id && !e.isSkipped);
      if (found) {
        const w = found.sets.filter((st) => st.setType !== 'warmup' && st.isCompleted);
        if (w.length) { prev = w; break; }
      }
    }
    const sets = [0, 1, 2].map((i) => {
      const p = i < prev.length ? prev[i] : prev[prev.length - 1];
      return {
        id: uid('set'),
        setNumber: i + 1,
        setType: 'working',
        weightKg: p ? p.weightKg : 0,
        reps: p ? p.reps : 10,
        rir: 2,
        previousSummary: p ? `${formatWeight(p.weightKg)} кг × ${p.reps}` : null,
        isCompleted: false,
        isPersonalRecord: false
      };
    });
    d.exercises.push({
      id: uid('aex'),
      exerciseId: exercise.id,
      exerciseName: exercise.name,
      primaryMuscle: exercise.primaryMuscle,
      secondaryMuscles: exercise.secondaryMuscles || [],
      equipment: exercise.equipment,
      startImage: exercise.startImage || null,
      endImage: exercise.endImage || null,
      targetRepMin: 8,
      targetRepMax: 12,
      restSeconds: 90,
      targetRIR: 2,
      supersetGroup: null,
      notes: '',
      isSkipped: false,
      sets
    });
    this.activeExerciseIdx = d.exercises.length - 1;
    this.subModal = null;
    this.ctx.save();
    this.ctx.toast(`«${exercise.name}» добавлено в тренировку`);
    this.renderOnlyActiveOverlay();
  }

  replaceExercise(exIdx, replacement, resetWeight) {
    const state = this.ctx.getState();
    const d = state.activeDraft;
    const old = d?.exercises[exIdx];
    if (!old) return;
    const sorted = [...state.sessions].sort((a, b) => new Date(b.finishedAt) - new Date(a.finishedAt));
    let prev = [];
    for (const s of sorted) {
      const found = (s.exercises || []).find((e) => e.exerciseId === replacement.id && !e.isSkipped);
      if (found) {
        const w = found.sets.filter((st) => st.setType !== 'warmup' && st.isCompleted);
        if (w.length) { prev = w; break; }
      }
    }
    const newSets = old.sets.map((s, i) => {
      const p = i < prev.length ? prev[i] : prev[prev.length - 1];
      return {
        ...s,
        id: uid('set'),
        weightKg: p ? p.weightKg : (resetWeight ? 0 : s.weightKg),
        reps: p ? p.reps : s.reps,
        previousSummary: p ? `${formatWeight(p.weightKg)} кг × ${p.reps}` : null,
        isCompleted: false,
        isPersonalRecord: false
      };
    });
    d.exercises[exIdx] = {
      ...old,
      exerciseId: replacement.id,
      exerciseName: replacement.name,
      primaryMuscle: replacement.primaryMuscle,
      secondaryMuscles: replacement.secondaryMuscles || [],
      equipment: replacement.equipment,
      startImage: replacement.startImage || null,
      endImage: replacement.endImage || null,
      isSkipped: false,
      sets: newSets
    };
    this.subModal = null;
    this.ctx.save();
    this.ctx.toast(`Заменено на «${replacement.name}»`);
    this.renderOnlyActiveOverlay();
  }

  moveExercise(exIdx, dir) {
    const d = this.ctx.getState().activeDraft;
    if (!d) return;
    const target = exIdx + dir;
    if (target < 0 || target >= d.exercises.length) return;
    [d.exercises[exIdx], d.exercises[target]] = [d.exercises[target], d.exercises[exIdx]];
    this.activeExerciseIdx = target;
    this.ctx.save();
    this.renderOnlyActiveOverlay();
  }

  toggleSkip(exIdx) {
    const d = this.ctx.getState().activeDraft;
    if (!d?.exercises[exIdx]) return;
    d.exercises[exIdx].isSkipped = !d.exercises[exIdx].isSkipped;
    this.ctx.save();
    this.renderOnlyActiveOverlay();
  }

  togglePause() {
    const d = this.ctx.getState().activeDraft;
    if (!d) return;
    if (d.isPaused) {
      if (d.pausedAt) {
        d.accumulatedPausedSeconds += Math.max(0, Math.floor((Date.now() - new Date(d.pausedAt).getTime()) / 1000));
      }
      d.pausedAt = null;
      d.isPaused = false;
    } else {
      d.pausedAt = new Date().toISOString();
      d.isPaused = true;
    }
    this.ctx.save();
    this.renderOnlyActiveOverlay();
  }

  discardWorkout() {
    this.ctx.getState().activeDraft = null;
    this.ctx.save();
    this.stopRest();
    clearInterval(this.elapsedInterval);
    clearInterval(this.demoInterval);
    this.isOpen = false;
    this.subModal = null;
    this._releaseWakeLock();
    this.ctx.rerender();
  }

  finishWorkout() {
    const state = this.ctx.getState();
    const d = state.activeDraft;
    if (!d) return;

    const endIso = new Date().toISOString();
    const durationSeconds = Math.max(60, this.getElapsedSeconds());

    const maxWMap = {};
    const max1RMMap = {};
    for (const pr of state.personalRecords) {
      if (pr.recordType === 'maxWeight') maxWMap[pr.exerciseId] = Math.max(maxWMap[pr.exerciseId] || 0, pr.value);
      if (pr.recordType === 'estimated1RM') max1RMMap[pr.exerciseId] = Math.max(max1RMMap[pr.exerciseId] || 0, pr.value);
    }

    let prCount = 0;
    const sessionId = uid('sess');

    for (const ex of d.exercises) {
      if (ex.isSkipped) continue;
      let bestW = maxWMap[ex.exerciseId] || 0;
      let best1RM = max1RMMap[ex.exerciseId] || 0;

      for (const s of ex.sets) {
        if (!s.isCompleted || s.setType === 'warmup' || s.weightKg <= 0 || s.reps <= 0) continue;
        let hit = false;
        if (s.weightKg > bestW) {
          bestW = s.weightKg;
          hit = true;
          prCount++;
          state.personalRecords.unshift({
            id: uid('pr'),
            exerciseId: ex.exerciseId,
            exerciseName: ex.exerciseName,
            recordType: 'maxWeight',
            value: s.weightKg,
            weightKg: s.weightKg,
            reps: s.reps,
            achievedAt: endIso,
            sessionId
          });
        }
        const e1rm = StrengthMetricsCalculator.estimated1RM(s.weightKg, s.reps).averageKg;
        if (e1rm > best1RM) {
          best1RM = e1rm;
          if (!hit) { hit = true; prCount++; }
          state.personalRecords.unshift({
            id: uid('pr'),
            exerciseId: ex.exerciseId,
            exerciseName: ex.exerciseName,
            recordType: 'estimated1RM',
            value: e1rm,
            weightKg: s.weightKg,
            reps: s.reps,
            achievedAt: endIso,
            sessionId
          });
        }
        s.isPersonalRecord = hit;
      }
    }

    const tonnage = StrengthMetricsCalculator.sessionTonnage(d.exercises);
    state.sessions.unshift({
      id: sessionId,
      programId: d.programId,
      programNameSnapshot: d.programName,
      dayName: d.dayName,
      startedAt: d.startedAt,
      finishedAt: endIso,
      durationSeconds,
      totalVolumeKg: tonnage,
      subjectiveDifficultyRPE: this.finishRPE,
      notes: this.finishNotes || d.notes || '',
      exercises: d.exercises,
      personalRecordsCount: prCount
    });

    state.activeDraft = null;
    this.ctx.save();
    this.stopRest();
    clearInterval(this.elapsedInterval);
    clearInterval(this.demoInterval);
    this.isOpen = false;
    this.subModal = null;
    this._releaseWakeLock();
    this.ctx.toast(`Тренировка сохранена! Тоннаж: ${Math.round(tonnage)} кг`);
    this.ctx.rerender();
  }

  renderMiniBar() {
    const d = this.ctx.getState().activeDraft;
    if (!d || this.isOpen) return '';
    return `
      <div class="mini-workout-bar" data-aw-action="open">
        <div>
          <div class="small bold">${escapeHTML(d.dayName)}</div>
          <div class="xs" id="mini-workout-elapsed">${
            this.restRunning
              ? `Отдых: ${this.formatDuration(this.restRemaining)}`
              : `Идёт тренировка • ${this.formatDuration(this.getElapsedSeconds())}`
          }</div>
        </div>
        <span class="badge" style="background:#fff;color:var(--accent)">Открыть</span>
      </div>
    `;
  }

  renderOnlyActiveOverlay() {
    const root = document.getElementById('active-workout-root');
    if (!root) return;
    const d = this.ctx.getState().activeDraft;
    if (!d || !this.isOpen) {
      root.innerHTML = '';
      this._wasOpen = false;
      this._lastRenderedExIdx = -1;
      this._releaseWakeLock();
      return;
    }

    const justOpened = !this._wasOpen;
    this._wasOpen = true;
    this._acquireWakeLock();

    const prevBody = document.getElementById('aw-sheet-body');
    const savedScrollTop = prevBody && this._lastRenderedExIdx === this.activeExerciseIdx ? prevBody.scrollTop : 0;

    const state = this.ctx.getState();
    const seed = this.ctx.getSeed();
    const catalog = [...seed.exercises, ...state.customExercises];
    const exById = Object.fromEntries(catalog.map((e) => [e.id, e]));
    const isMinor = Number(state.profile.age) < 18;

    if (this.activeExerciseIdx >= d.exercises.length) {
      this.activeExerciseIdx = Math.max(0, d.exercises.length - 1);
    }
    this._lastRenderedExIdx = this.activeExerciseIdx;
    this._preloadAdjacentExercises(d, exById);

    const totalSets = d.exercises.filter((e) => !e.isSkipped).reduce((acc, e) => acc + e.sets.length, 0);
    const doneSets = d.exercises.filter((e) => !e.isSkipped).reduce((acc, e) => acc + e.sets.filter((s) => s.isCompleted).length, 0);
    const pct = totalSets ? Math.round((doneSets / totalSets) * 100) : 0;
    const doneExCount = d.exercises.filter((e) => !e.isSkipped && e.sets.filter((s) => s.setType !== 'warmup').every((s) => s.isCompleted)).length;

    // Horizontal Exercise Stepper
    const stepperHTML = d.exercises.length
      ? `<div class="ex-stepper">
          ${d.exercises
            .map((ex, idx) => {
              const allDone = !ex.isSkipped && ex.sets.filter((s) => s.setType !== 'warmup').every((s) => s.isCompleted);
              const cls = idx === this.activeExerciseIdx ? 'active' : allDone ? 'done' : '';
              const short = ex.exerciseName.split(' ').slice(0, 2).join(' ');
              return `<button type="button" class="ex-step-pill ${cls}" data-aw-action="focus-ex" data-ex="${idx}">${idx + 1}. ${escapeHTML(short)} ${allDone ? '✓' : ''}</button>`;
            })
            .join('')}
        </div>`
      : '';

    // Rest timer ring HTML
    let restBarHTML = '';
    if (this.restRunning) {
      const r = 17;
      const circ = 2 * Math.PI * r;
      const frac = Math.min(1, Math.max(0, this.restRemaining / Math.max(1, this.restTotal)));
      const offset = circ * (1 - frac);
      restBarHTML = `
        <div class="rest-bar">
          <div style="display:flex;align-items:center;gap:10px">
            <svg width="42" height="42" viewBox="0 0 42 42">
              <circle cx="21" cy="21" r="${r}" fill="none" stroke="var(--surface-2)" stroke-width="4" />
              <circle id="aw-rest-ring-circle" data-circ="${circ.toFixed(1)}" cx="21" cy="21" r="${r}" fill="none" stroke="var(--accent)" stroke-width="4" stroke-linecap="round"
                stroke-dasharray="${circ.toFixed(1)}" stroke-dashoffset="${offset.toFixed(1)}" transform="rotate(-90 21 21)" />
            </svg>
            <div>
              <div class="xs muted bold">Отдых</div>
              <div id="aw-rest-time" class="mono bold" style="font-size:18px;color:var(--accent)">${this.formatDuration(this.restRemaining)}</div>
            </div>
          </div>
          <div class="row-wrap" style="gap:6px">
            <button type="button" class="btn btn-sm btn-neutral" data-aw-action="rest-adj" data-delta="-15">−15с</button>
            <button type="button" class="btn btn-sm btn-neutral" data-aw-action="rest-adj" data-delta="15">+15с</button>
            <button type="button" class="btn btn-sm btn-secondary" data-aw-action="rest-stop">Сброс</button>
          </div>
          <div class="rest-linear-track"><div id="aw-rest-linear-fill" class="rest-linear-fill" style="width:${Math.round(frac * 100)}%"></div></div>
        </div>
      `;
    }

    let mainCockpitHTML = '';
    if (d.exercises.length === 0) {
      mainCockpitHTML = `
        <div class="card stack-sm" style="text-align:center;padding:28px">
          <div class="bold" style="font-size:17px">Свободная тренировка</div>
          <div class="small muted">Добавьте первое упражнение из библиотеки, чтобы начать запись подходов.</div>
          <button type="button" class="btn btn-primary" data-aw-action="open-add">+ Добавить упражнение</button>
        </div>
      `;
    } else {
      const exIdx = this.activeExerciseIdx;
      const ex = d.exercises[exIdx];
      const cat = exById[ex.exerciseId];
      const startImg = ex.startImage || cat?.startImage;
      const endImg = ex.endImage || cat?.endImage;
      const step = cat?.minWeightIncrementKg ?? EQUIPMENT_LIST[ex.equipment]?.stepKg ?? 2.5;
      const prog = ProgressionAnalyzer.analyze({
        exerciseId: ex.exerciseId,
        repMin: ex.targetRepMin,
        repMax: ex.targetRepMax,
        workingSetsCount: Math.max(1, ex.sets.filter((s) => s.setType !== 'warmup').length),
        minWeightStepKg: step,
        sessions: state.sessions,
        isMinor,
        progressionMode: state.settings.progressionMode,
        customStepKg: state.settings.customWeightStepKg
      });

      const exDoneSets = ex.sets.filter((s) => s.isCompleted).length;
      const exPct = ex.sets.length ? Math.round((exDoneSets / ex.sets.length) * 100) : 0;

      const demoHTML = startImg && endImg
        ? `
          <div class="demo-stage img-frame">
            <img id="aw-demo-img-0" src="${escapeHTML(startImg)}" alt="Исходное положение" fetchpriority="high" style="opacity:${this.demoFrame === 0 ? 1 : 0}" />
            <img id="aw-demo-img-1" src="${escapeHTML(endImg)}" alt="Конечное положение" fetchpriority="high" style="opacity:${this.demoFrame === 1 ? 1 : 0}" />
            <div style="position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0.08) 45%, rgba(0,0,0,0.72) 100%);pointer-events:none"></div>
            <div class="demo-controls-bar">
              <span class="glass-pill" id="aw-demo-phase">${this.demoFrame === 0 ? 'Исходное' : 'Конечное'}</span>
              <div class="row-wrap" style="gap:6px">
                <button type="button" class="glass-pill" style="cursor:pointer" data-aw-action="toggle-demo">${this.demoPlaying ? '⏸ Пауза' : '▶ Анимация'}</button>
                <button type="button" class="glass-pill" style="cursor:pointer" data-aw-action="open-info">Техника</button>
              </div>
            </div>
          </div>
        `
        : '';

      const rowsHTML = ex.sets
        .map((s, sIdx) => {
          const badgeText = s.setType === 'working' ? s.setNumber : s.setType === 'warmup' ? 'Р' : 'Д';
          return `
            <div class="set-grid ${s.isCompleted ? 'set-row-done' : ''}">
              <button type="button" class="icon-btn small" style="height:40px;${s.setType === 'warmup' ? 'background:var(--warning-soft);color:var(--warning)' : ''}" data-aw-action="cycle-type" data-ex="${exIdx}" data-set="${sIdx}">${badgeText}</button>
              <div class="xs muted">${escapeHTML(s.previousSummary || '—')}</div>
              <input type="number" step="0.5" inputmode="decimal" class="set-input" value="${s.weightKg}" data-aw-input="weightKg" data-ex="${exIdx}" data-set="${sIdx}" aria-label="Вес" />
              <input type="number" inputmode="numeric" class="set-input" value="${s.reps}" data-aw-input="reps" data-ex="${exIdx}" data-set="${sIdx}" aria-label="Повторения" />
              <button type="button" class="check-circle ${s.isCompleted ? 'done' : ''}" data-aw-action="toggle-set" data-ex="${exIdx}" data-set="${sIdx}" aria-label="Выполнено">${s.isCompleted ? '✓' : ''}</button>
            </div>
          `;
        })
        .join('');

      const nextEx = d.exercises[exIdx + 1];
      const nextCat = nextEx ? exById[nextEx.exerciseId] : null;
      const nextThumb = nextEx?.startImage || nextCat?.startImage;

      mainCockpitHTML = `
        ${demoHTML}

        <div class="card stack-sm">
          <div class="row-between">
            <div style="min-width:0">
              <div class="row-wrap" style="gap:5px;margin-bottom:4px">
                <span class="badge badge-accent">${escapeHTML(MUSCLE_GROUPS[ex.primaryMuscle]?.short || '')}</span>
                <span class="badge">${escapeHTML(EQUIPMENT_LIST[ex.equipment]?.name || '')}</span>
                <span class="badge">${ex.targetRepMin}–${ex.targetRepMax} повт.</span>
              </div>
              <div class="bold" style="font-size:18px;${ex.isSkipped ? 'text-decoration:line-through;color:var(--text-muted)' : ''}">${escapeHTML(ex.exerciseName)}</div>
            </div>
          </div>

          <div class="row-between xs muted">
            <span>Прогресс упражнения: ${exDoneSets}/${ex.sets.length}</span>
            <span>Отдых ${ex.restSeconds}с • RIR ${ex.targetRIR}</span>
          </div>
          <div class="progress-track" style="height:5px"><div class="progress-fill green" style="width:${exPct}%"></div></div>

          <div class="row-wrap" style="gap:6px">
            <button type="button" class="btn btn-sm btn-secondary" data-aw-action="open-swap" data-ex="${exIdx}">⇄ Замена</button>
            <button type="button" class="btn btn-sm btn-neutral" data-aw-action="toggle-skip" data-ex="${exIdx}">${ex.isSkipped ? 'Вернуть' : 'Пропуст.'}</button>
            <button type="button" class="btn btn-sm btn-neutral" data-aw-action="move-ex" data-ex="${exIdx}" data-dir="-1">↑</button>
            <button type="button" class="btn btn-sm btn-neutral" data-aw-action="move-ex" data-ex="${exIdx}" data-dir="1">↓</button>
          </div>

          ${
            ex.isSkipped
              ? ''
              : `
            <div class="banner banner-info">
              <div class="banner-title">${escapeHTML(prog.title)}</div>
              <div class="banner-body">${escapeHTML(prog.explanation)}</div>
              ${
                prog.requiresConfirmation && prog.suggestedWeightKg !== null
                  ? `<div style="margin-top:6px"><button type="button" class="btn btn-sm btn-secondary" data-aw-action="apply-weight" data-ex="${exIdx}" data-weight="${prog.suggestedWeightKg}">Применить ${formatWeight(prog.suggestedWeightKg)} кг</button></div>`
                  : ''
              }
            </div>

            <div class="set-grid xs muted bold">
              <div>№</div><div>Прошлый</div><div style="text-align:center">Вес (кг)</div><div style="text-align:center">Повт.</div><div style="text-align:center">Да</div>
            </div>
            ${rowsHTML}

            <div class="row-between">
              <div class="row-wrap">
                <button type="button" class="btn btn-sm btn-neutral" data-aw-action="add-set" data-ex="${exIdx}">+ Подход</button>
                ${ex.sets.length > 1 ? `<button type="button" class="btn btn-sm btn-neutral" data-aw-action="rem-set" data-ex="${exIdx}">− Подход</button>` : ''}
              </div>
              <button type="button" class="btn btn-sm btn-secondary" data-aw-action="open-add">+ Упражнение</button>
            </div>
            <input type="text" class="input small" placeholder="Заметка к упражнению…" value="${escapeHTML(ex.notes || '')}" data-aw-exnote="${exIdx}" />
          `
          }
        </div>

        ${
          nextEx
            ? `<div class="exercise-rich-card" data-aw-action="focus-ex" data-ex="${exIdx + 1}">
                 ${nextThumb ? `<div class="ex-thumb-box img-frame"><img src="${escapeHTML(nextThumb)}" alt="" loading="lazy" decoding="async" /></div>` : ''}
                 <div style="flex:1;min-width:0">
                   <div class="xs bold" style="color:var(--accent)">СЛЕДУЮЩЕЕ УПРАЖНЕНИЕ</div>
                   <div class="bold small">${escapeHTML(nextEx.exerciseName)}</div>
                   <div class="xs muted">${nextEx.sets.length} подх. • ${MUSCLE_GROUPS[nextEx.primaryMuscle]?.short || ''}</div>
                 </div>
                 <span class="badge badge-accent">→</span>
               </div>`
            : ''
        }
      `;
    }

    let subModalHTML = '';
    if (this.subModal === 'swap' && d.exercises[this.swapIndex]) {
      const curEx = exById[d.exercises[this.swapIndex].exerciseId] || d.exercises[this.swapIndex];
      const alts = ExerciseSubstitutionEngine.suggest(
        curEx,
        catalog,
        state.profile.availableEquipment,
        state.profile.limitations,
        this.swapStrict,
        15
      );
      subModalHTML = `
        <div class="modal-backdrop">
          <div class="sheet anim-enter">
            <div class="sheet-grabber"></div>
            <div class="sheet-header">
              <h3 class="sheet-title">Замена: ${escapeHTML(curEx.name || curEx.exerciseName)}</h3>
              <button type="button" class="sheet-close-btn" data-aw-action="close-sub" aria-label="Закрыть">✕</button>
            </div>
            <div class="sheet-body">
              <div class="row-between small card">
                <span>Фильтр по моему оборудованию</span>
                <label class="ios-switch"><input type="checkbox" ${this.swapStrict ? 'checked' : ''} data-aw-action="toggle-swap-strict" /><span class="ios-switch-track"></span></label>
              </div>
              <div class="banner banner-info">
                <div class="banner-title">Умная замена</div>
                <div class="banner-body">При смене оборудования или механики рабочий вес не переносится автоматически.</div>
              </div>
              ${
                alts.length === 0
                  ? '<div class="small muted">Нет замен с текущим фильтром. Отключите фильтр оборудования выше.</div>'
                  : alts
                      .map(
                        (a) => `
                    <div class="exercise-rich-card" data-aw-action="pick-swap" data-exid="${escapeHTML(a.exercise.id)}" data-reset="${a.shouldResetWeight ? '1' : '0'}">
                      ${a.exercise.startImage ? `<div class="ex-thumb-box img-frame"><img src="${escapeHTML(a.exercise.startImage)}" alt="" loading="lazy" decoding="async" /></div>` : ''}
                      <div style="flex:1;min-width:0">
                        <div class="row-between"><span class="bold small">${escapeHTML(a.exercise.name)}</span><span class="badge badge-success">${a.compatibilityScore}%</span></div>
                        <div class="xs muted">${escapeHTML(EQUIPMENT_LIST[a.exercise.equipment]?.name || '')} • ${escapeHTML(a.reason)}</div>
                        <div class="xs" style="color:var(--warning)">${escapeHTML(a.weightWarning)}</div>
                      </div>
                    </div>
                  `
                      )
                      .join('')
              }
            </div>
          </div>
        </div>
      `;
    } else if (this.subModal === 'add') {
      const q = this.addSearch.trim().toLowerCase();
      const filtered = catalog.filter((e) => !q || e.name.toLowerCase().includes(q)).slice(0, 50);
      subModalHTML = `
        <div class="modal-backdrop">
          <div class="sheet anim-enter">
            <div class="sheet-grabber"></div>
            <div class="sheet-header">
              <h3 class="sheet-title">Добавить упражнение</h3>
              <button type="button" class="sheet-close-btn" data-aw-action="close-sub" aria-label="Закрыть">✕</button>
            </div>
            <div class="sheet-body">
              <input type="search" class="input" placeholder="Поиск упражнения…" value="${escapeHTML(this.addSearch)}" data-aw-input="add-search" />
              ${filtered
                .map(
                  (e) => `
                <div class="exercise-rich-card" data-aw-action="pick-add" data-exid="${escapeHTML(e.id)}">
                  ${e.startImage ? `<div class="ex-thumb-box img-frame"><img src="${escapeHTML(e.startImage)}" alt="" loading="lazy" decoding="async" /></div>` : ''}
                  <div style="flex:1;min-width:0">
                    <div class="bold small">${escapeHTML(e.name)}</div>
                    <div class="xs muted">${escapeHTML(MUSCLE_GROUPS[e.primaryMuscle]?.name || '')} • ${escapeHTML(EQUIPMENT_LIST[e.equipment]?.name || '')}</div>
                  </div>
                  <span class="badge badge-accent">+</span>
                </div>
              `
                )
                .join('')}
            </div>
          </div>
        </div>
      `;
    } else if (this.subModal === 'info' && d.exercises[this.activeExerciseIdx]) {
      const cur = exById[d.exercises[this.activeExerciseIdx].exerciseId];
      if (cur) {
        subModalHTML = `
          <div class="modal-backdrop">
            <div class="sheet anim-enter">
              <div class="sheet-grabber"></div>
              <div class="sheet-header">
                <h3 class="sheet-title">${escapeHTML(cur.name)}</h3>
                <button type="button" class="sheet-close-btn" data-aw-action="close-sub" aria-label="Закрыть">✕</button>
              </div>
              <div class="sheet-body">
                <div class="card stack-sm">
                  <div class="bold">Правильная техника</div>
                  ${(cur.techniqueSteps || []).map((s, i) => `<div class="small">${i + 1}. ${escapeHTML(s)}</div>`).join('')}
                </div>
                <div class="card stack-sm">
                  <div class="bold">Частые ошибки</div>
                  ${(cur.commonMistakes || []).map((m) => `<div class="small">• ${escapeHTML(m)}</div>`).join('')}
                </div>
                ${cur.safetyNotes ? `<div class="banner banner-warning"><div class="banner-title">Безопасность</div><div class="banner-body">${escapeHTML(cur.safetyNotes)}</div></div>` : ''}
              </div>
            </div>
          </div>
        `;
      }
    } else if (this.subModal === 'finish') {
      const tonnage = Math.round(StrengthMetricsCalculator.sessionTonnage(d.exercises));
      subModalHTML = `
        <div class="modal-backdrop">
          <div class="sheet">
            <div class="sheet-header">
              <h3 class="sheet-title">Завершение тренировки</h3>
              <button type="button" class="btn btn-sm btn-neutral" data-aw-action="close-sub">Назад</button>
            </div>
            <div class="sheet-body">
              <div class="grid-2">
                <div class="metric-tile"><span class="metric-label">Длительность</span><span class="metric-val">${this.formatDuration(this.getElapsedSeconds())}</span></div>
                <div class="metric-tile"><span class="metric-label">Тоннаж</span><span class="metric-val">${tonnage} кг</span></div>
              </div>
              <div class="card field">
                <label>Субъективная сложность (RPE): <span class="bold" id="aw-rpe-val">${this.finishRPE}</span> / 10</label>
                <input type="range" min="1" max="10" step="0.5" value="${this.finishRPE}" data-aw-input="finish-rpe" />
              </div>
              <div class="field">
                <label>Комментарий</label>
                <textarea class="textarea" rows="3" placeholder="Заметки о тренировке…" data-aw-input="finish-notes">${escapeHTML(this.finishNotes || d.notes || '')}</textarea>
              </div>
              <button type="button" class="btn btn-success btn-block" data-aw-action="confirm-finish">Сохранить тренировку</button>
              <button type="button" class="btn btn-danger btn-block" data-aw-action="discard">Удалить черновик без сохранения</button>
            </div>
          </div>
        </div>
      `;
    }

    root.innerHTML = `
      <div class="modal-backdrop">
        <div class="sheet fullscreen${justOpened ? ' anim-enter' : ''}">
          <div class="sheet-header">
            <button type="button" class="btn btn-sm btn-neutral" style="flex-shrink:0" data-aw-action="minimize">Свернуть</button>
            <div style="text-align:center;min-width:0;flex:1">
              <div class="bold small" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${escapeHTML(d.dayName)}</div>
              <div class="xs mono muted"><span id="aw-elapsed">${this.formatDuration(this.getElapsedSeconds())}</span> • Упр. ${doneExCount}/${d.exercises.length}</div>
            </div>
            <button type="button" class="btn btn-sm btn-success" style="flex-shrink:0" data-aw-action="open-finish">Готово</button>
          </div>
          <div style="padding:5px 16px;background:var(--surface)">
            <div class="progress-track"><div class="progress-fill green" style="width:${pct}%"></div></div>
          </div>
          ${stepperHTML}
          ${restBarHTML}
          <div class="sheet-body" id="aw-sheet-body">
            <div class="row-between">
              <button type="button" class="btn btn-sm btn-neutral" data-aw-action="toggle-pause">${d.isPaused ? '▶ Возобновить' : '⏸ Пауза'}</button>
              <span class="xs muted mono">Общий прогресс: ${pct}%</span>
            </div>
            ${mainCockpitHTML}
            <div class="card field">
              <label>Общая заметка к тренировке</label>
              <textarea class="textarea" rows="2" placeholder="Самочувствие, сон, заметки…" data-aw-input="session-notes">${escapeHTML(d.notes || '')}</textarea>
            </div>
          </div>
        </div>
      </div>
      ${subModalHTML}
    `;
    if (savedScrollTop > 0) {
      const nextBody = document.getElementById('aw-sheet-body');
      if (nextBody) nextBody.scrollTop = savedScrollTop;
    }
    this.ctx.onOverlayRendered?.(root);
  }

  handleDOMEvent(e) {
    const root = document.getElementById('active-workout-root');
    if (!root || !root.contains(e.target)) return false;

    const actionEl = e.target.closest('[data-aw-action]');
    if (e.type === 'click' && actionEl) {
      const act = actionEl.dataset.awAction;
      const exIdx = Number(actionEl.dataset.ex);
      const setIdx = Number(actionEl.dataset.set);

      if (act === 'minimize') { this.isOpen = false; this.ctx.rerender(); return true; }
      if (act === 'focus-ex') { this.activeExerciseIdx = exIdx; this.demoFrame = 0; this.renderOnlyActiveOverlay(); return true; }
      if (act === 'toggle-demo') { this.demoPlaying = !this.demoPlaying; this.renderOnlyActiveOverlay(); return true; }
      if (act === 'open-info') { this.subModal = 'info'; this.renderOnlyActiveOverlay(); return true; }
      if (act === 'toggle-pause') { this.togglePause(); return true; }
      if (act === 'toggle-set') { this.toggleSet(exIdx, setIdx); return true; }
      if (act === 'cycle-type') { this.cycleSetType(exIdx, setIdx); return true; }
      if (act === 'add-set') { this.addSet(exIdx); return true; }
      if (act === 'rem-set') { this.removeSet(exIdx); return true; }
      if (act === 'move-ex') { this.moveExercise(exIdx, Number(actionEl.dataset.dir)); return true; }
      if (act === 'toggle-skip') { this.toggleSkip(exIdx); return true; }
      if (act === 'apply-weight') { this.applySuggestedWeight(exIdx, Number(actionEl.dataset.weight)); return true; }
      if (act === 'rest-adj') { this.adjustRest(Number(actionEl.dataset.delta)); return true; }
      if (act === 'rest-stop') { this.stopRest(); return true; }
      if (act === 'open-swap') { this.swapIndex = exIdx; this.subModal = 'swap'; this.renderOnlyActiveOverlay(); return true; }
      if (act === 'toggle-swap-strict') { this.swapStrict = !this.swapStrict; this.renderOnlyActiveOverlay(); return true; }
      if (act === 'pick-swap') {
        const catalog = [...this.ctx.getSeed().exercises, ...this.ctx.getState().customExercises];
        const rep = catalog.find((x) => x.id === actionEl.dataset.exid);
        if (rep) this.replaceExercise(this.swapIndex, rep, actionEl.dataset.reset === '1');
        return true;
      }
      if (act === 'open-add') { this.addSearch = ''; this.subModal = 'add'; this.renderOnlyActiveOverlay(); return true; }
      if (act === 'pick-add') {
        const catalog = [...this.ctx.getSeed().exercises, ...this.ctx.getState().customExercises];
        const picked = catalog.find((x) => x.id === actionEl.dataset.exid);
        if (picked) this.addExerciseFromCatalog(picked);
        return true;
      }
      if (act === 'open-finish') {
        this.finishNotes = this.ctx.getState().activeDraft?.notes || '';
        this.subModal = 'finish';
        this.renderOnlyActiveOverlay();
        return true;
      }
      if (act === 'close-sub') { this.subModal = null; this.renderOnlyActiveOverlay(); return true; }
      if (act === 'confirm-finish') { this.finishWorkout(); return true; }
      if (act === 'discard') { this.discardWorkout(); return true; }
    }

    if (e.type === 'input') {
      const inp = e.target;
      if (inp.dataset.awInput === 'weightKg' || inp.dataset.awInput === 'reps') {
        this.updateSetField(Number(inp.dataset.ex), Number(inp.dataset.set), inp.dataset.awInput, inp.value);
        return true;
      }
      if (inp.dataset.awExnote !== undefined) {
        const d = this.ctx.getState().activeDraft;
        if (d?.exercises[Number(inp.dataset.awExnote)]) {
          d.exercises[Number(inp.dataset.awExnote)].notes = inp.value;
          (this.ctx.scheduleSave || this.ctx.save)();
        }
        return true;
      }
      if (inp.dataset.awInput === 'session-notes') {
        const d = this.ctx.getState().activeDraft;
        if (d) { d.notes = inp.value; (this.ctx.scheduleSave || this.ctx.save)(); }
        return true;
      }
      if (inp.dataset.awInput === 'add-search') {
        this.addSearch = inp.value;
        this.renderOnlyActiveOverlay();
        const searchEl = document.querySelector('[data-aw-input="add-search"]');
        if (searchEl) { searchEl.focus(); searchEl.setSelectionRange(this.addSearch.length, this.addSearch.length); }
        return true;
      }
      if (inp.dataset.awInput === 'finish-rpe') {
        this.finishRPE = Number(inp.value);
        const lbl = document.getElementById('aw-rpe-val');
        if (lbl) lbl.textContent = String(this.finishRPE);
        return true;
      }
      if (inp.dataset.awInput === 'finish-notes') {
        this.finishNotes = inp.value;
        return true;
      }
    }
    return false;
  }
}
