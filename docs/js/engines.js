import {
  ACTIVITY_LEVELS,
  BUDGET_TIERS,
  EQUIPMENT_LIST,
  EXPERIENCE_LEVELS,
  MUSCLE_GROUPS,
  MOVEMENT_PATTERNS,
  PERIODIZATION_TYPES,
  SPLIT_TYPES,
  TRAINING_GOALS
} from './constants.js';

export function formatWeight(val) {
  const num = Number(val) || 0;
  return Math.abs(num % 1) < 0.01 ? String(Math.round(num)) : num.toFixed(1);
}

export function dayKeyForDate(date = new Date()) {
  const d = new Date(date);
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

export function uid(prefix = 'id') {
  return `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 7)}`;
}

// MARK: - Periodization Engine

export const PeriodizationEngine = {
  prescription(periodizationType, week, totalWeeks, isMinor) {
    const total = Math.max(1, Number(totalWeeks) || 8);
    const cur = Math.min(Math.max(1, Number(week) || 1), total);
    const progress = cur / total;

    const isDeload =
      periodizationType === 'deload' ||
      (total >= 8 && cur === total) ||
      (total === 12 && cur === 6);

    if (isDeload) {
      return {
        weekNumber: cur,
        totalWeeks: total,
        phaseName: 'Разгрузочная неделя (Deload)',
        phaseGoal: 'Снятие накопленной усталости связок и ЦНС при сохранении техники',
        volumeMultiplier: 0.6,
        intensityDescription: 'Уменьшите число подходов на 35–40% или снизьте рабочий вес на 10–15%',
        recommendedRIR: '3–4',
        isDeloadWeek: true
      };
    }

    const minRIR = isMinor ? 2 : 1;

    if (periodizationType === 'undulating') {
      const wave = (cur - 1) % 3;
      if (wave === 0) {
        return {
          weekNumber: cur, totalWeeks: total,
          phaseName: 'Объёмно-метаболическая волна',
          phaseGoal: 'Увеличение времени под нагрузкой и силовой выносливости',
          volumeMultiplier: 1.1,
          intensityDescription: `Умеренные веса, верхняя граница повторений, ${minRIR + 1} RIR`,
          recommendedRIR: `${minRIR + 1}–${minRIR + 2}`,
          isDeloadWeek: false
        };
      }
      if (wave === 1) {
        return {
          weekNumber: cur, totalWeeks: total,
          phaseName: 'Смешанная волна гипертрофии',
          phaseGoal: 'Баланс механического напряжения и объёма',
          volumeMultiplier: 1.0,
          intensityDescription: `Средний диапазон повторений, ${minRIR}–${minRIR + 1} RIR`,
          recommendedRIR: `${minRIR}–${minRIR + 1}`,
          isDeloadWeek: false
        };
      }
      return {
        weekNumber: cur, totalWeeks: total,
        phaseName: 'Силовая волна',
        phaseGoal: 'Рост рабочих весов в базовых движениях',
        volumeMultiplier: 0.9,
        intensityDescription: `Нижняя граница повторений, фокус на технике (${minRIR} RIR)`,
        recommendedRIR: `${minRIR}–${minRIR + 1}`,
        isDeloadWeek: false
      };
    }

    if (periodizationType === 'block') {
      if (progress <= 0.4) {
        return {
          weekNumber: cur, totalWeeks: total,
          phaseName: 'Блок 1: Накопление объёма',
          phaseGoal: 'Постепенный рост числа качественных рабочих подходов',
          volumeMultiplier: 1.1,
          intensityDescription: 'Запас 2–3 RIR для хорошей переносимости объёма',
          recommendedRIR: '2–3',
          isDeloadWeek: false
        };
      }
      if (progress <= 0.78) {
        return {
          weekNumber: cur, totalWeeks: total,
          phaseName: 'Блок 2: Трансформация',
          phaseGoal: 'Перевод объёма в рост рабочих весов',
          volumeMultiplier: 1.0,
          intensityDescription: `Снижение повторений и плавный рост веса (${minRIR}–2 RIR)`,
          recommendedRIR: `${minRIR}–2`,
          isDeloadWeek: false
        };
      }
      return {
        weekNumber: cur, totalWeeks: total,
        phaseName: 'Блок 3: Реализация',
        phaseGoal: 'Закрепление силового и гипертрофийного результата цикла',
        volumeMultiplier: 0.85,
        intensityDescription: `Сниженный объём, точные рабочие подходы (${minRIR} RIR)`,
        recommendedRIR: `${minRIR}–${minRIR + 1}`,
        isDeloadWeek: false
      };
    }

    // linear / strengthCycle / hypertrophyCycle
    if (progress <= 0.4) {
      return {
        weekNumber: cur, totalWeeks: total,
        phaseName: 'Базовая адаптация',
        phaseGoal: 'Закрепление техники и накопление базового объёма',
        volumeMultiplier: 1.0,
        intensityDescription: `Умеренная интенсивность, запас ${minRIR + 1}–${minRIR + 2} повторения`,
        recommendedRIR: `${minRIR + 1}–${minRIR + 2}`,
        isDeloadWeek: false
      };
    }
    if (progress <= 0.8) {
      return {
        weekNumber: cur, totalWeeks: total,
        phaseName: 'Прогрессивный рост',
        phaseGoal: 'Плавное повышение рабочих весов и повторений',
        volumeMultiplier: 1.05,
        intensityDescription: `Целевое усилие ${minRIR}–${minRIR + 1} RIR`,
        recommendedRIR: `${minRIR}–${minRIR + 1}`,
        isDeloadWeek: false
      };
    }
    return {
      weekNumber: cur, totalWeeks: total,
      phaseName: 'Пиковая реализация',
      phaseGoal: 'Фиксация новых рабочих максимумов в выбранном диапазоне',
      volumeMultiplier: 0.95,
      intensityDescription: `Высокая концентрация в подходах с запасом ${minRIR} RIR`,
      recommendedRIR: `${minRIR}–${minRIR + 1}`,
      isDeloadWeek: false
    };
  }
};

// MARK: - Smart Exercise Substitution

export const ExerciseSubstitutionEngine = {
  suggest(original, catalog, availableEquipment = [], limitations = [], strictEquipment = true, limit = 12) {
    const equipSet = new Set(availableEquipment);
    const limitSet = new Set(limitations);
    const origRank = EXPERIENCE_LEVELS[original.difficulty]?.rank ?? 1;
    const results = [];

    for (const cand of catalog) {
      if (cand.id === original.id) continue;
      if ((cand.jointStressTags || []).some((t) => limitSet.has(t))) continue;

      const hasEquip = equipSet.size === 0 || equipSet.has(cand.equipment);
      if (strictEquipment && !hasEquip) continue;

      const isExplicitAlt = (original.alternativeIds || []).includes(cand.id);
      const samePrimary = cand.primaryMuscle === original.primaryMuscle;
      const samePattern = cand.movementPattern === original.movementPattern;
      const secOverlap = (cand.secondaryMuscles || []).filter((m) =>
        (original.secondaryMuscles || []).includes(m)
      );

      if (!samePrimary && !isExplicitAlt && !(samePattern && secOverlap.length > 0)) {
        continue;
      }

      let score = 0;
      if (samePrimary) score += 45;
      if (samePattern) score += 25;
      if (isExplicitAlt) score += 15;
      if (cand.isCompound === original.isCompound) score += 10;
      score += Math.min(10, secOverlap.length * 5);
      if (hasEquip) score += 10;
      if ((EXPERIENCE_LEVELS[cand.difficulty]?.rank ?? 1) <= origRank) score += 5;

      const shouldResetWeight =
        cand.equipment !== original.equipment ||
        cand.movementPattern !== original.movementPattern ||
        cand.id !== original.id;

      const reasons = [];
      if (samePrimary) reasons.push(`та же целевая группа (${MUSCLE_GROUPS[cand.primaryMuscle]?.short || cand.primaryMuscle})`);
      if (samePattern) reasons.push(`аналогичная биомеханика (${(MOVEMENT_PATTERNS[cand.movementPattern] || '').toLowerCase()})`);
      if (cand.equipment !== original.equipment) {
        reasons.push(`оборудование «${(EQUIPMENT_LIST[cand.equipment]?.name || cand.equipment).toLowerCase()}»`);
      }

      const weightWarning =
        cand.equipment === original.equipment && samePattern
          ? 'Механика близка, но проверьте вес первым разминочным подходом.'
          : 'Другой инвентарь или рычаг — рабочий вес не переносится автоматически.';

      results.push({
        exercise: cand,
        compatibilityScore: score,
        reason: reasons.join(', ') || 'подходящая альтернатива',
        shouldResetWeight,
        weightWarning
      });
    }

    results.sort((a, b) => b.compatibilityScore - a.compatibilityScore || a.exercise.name.localeCompare(b.exercise.name, 'ru'));
    return results.slice(0, limit);
  }
};

// MARK: - Workout Program Generator

export const WorkoutProgramGenerator = {
  generate({ profile, preferredSplit = null, daysOverride = null, durationOverride = null, goalOverride = null, periodizationOverride = null, durationWeeks = 8 }, catalog) {
    const isMinor = Number(profile.age) < 18;
    const expRank = Math.min(
      EXPERIENCE_LEVELS[profile.experienceLevel]?.rank ?? 0,
      EXPERIENCE_LEVELS[profile.fitnessLevel]?.rank ?? 0
    );
    const effectiveExp = expRank === 0 ? 'beginner' : expRank === 1 ? 'intermediate' : 'advanced';
    let goal = goalOverride || profile.primaryGoal || 'generalFitness';
    if (isMinor && goal === 'bodyRecomposition') goal = 'generalFitness';

    let daysCount = Math.min(6, Math.max(2, Number(daysOverride || profile.trainingDaysPerWeek || 3)));
    if ((isMinor || effectiveExp === 'beginner') && daysCount > 4) daysCount = 4;

    const sessionMinutes = Math.min(120, Math.max(30, Number(durationOverride || profile.sessionDurationMinutes || 60)));

    let split = preferredSplit;
    if (!split || split === 'custom') {
      if (goal === 'strength') split = daysCount <= 3 ? 'fullBody' : 'upperLower';
      else if (effectiveExp === 'beginner' || isMinor || daysCount <= 2) split = (daysCount === 4 && effectiveExp !== 'beginner') ? 'upperLower' : 'fullBody';
      else if (daysCount === 3) split = effectiveExp === 'advanced' ? 'pushPullLegs' : 'fullBody';
      else if (daysCount === 4) split = 'upperLower';
      else if (daysCount === 5) split = 'combined';
      else split = 'pushPullLegs';
    }
    if (split === 'pushPullLegs' && daysCount < 3) split = 'fullBody';
    if (split === 'broSplit' && (daysCount < 3 || effectiveExp === 'beginner')) split = 'fullBody';

    const periodization = periodizationOverride || (goal === 'strength' ? (effectiveExp === 'advanced' ? 'block' : 'linear') : (effectiveExp === 'beginner' ? 'linear' : 'undulating'));

    const equipSet = new Set(profile.availableEquipment || []);
    const limitSet = new Set(profile.limitations || []);
    const excludedSet = new Set(profile.excludedExerciseIds || []);
    const preferredSet = new Set(profile.preferredExerciseIds || []);

    const safePool = catalog.filter((ex) => {
      if (excludedSet.has(ex.id)) return false;
      if ((ex.jointStressTags || []).some((t) => limitSet.has(t))) return false;
      if (equipSet.size > 0 && !equipSet.has(ex.equipment)) return false;
      if (effectiveExp === 'beginner' && ex.difficulty === 'advanced') return false;
      return true;
    });

    const pool = safePool.length > 0
      ? safePool
      : catalog.filter((ex) => !excludedSet.has(ex.id) && !(ex.jointStressTags || []).some((t) => limitSet.has(t)));

    let weeklyTarget = effectiveExp === 'beginner' ? 9 : effectiveExp === 'intermediate' ? 12 : 15;
    if (isMinor) weeklyTarget = Math.min(weeklyTarget, 10);
    else if (Number(profile.age) >= 50) weeklyTarget = Math.max(7, weeklyTarget - 2);
    if (profile.recoveryLevel === 'low') weeklyTarget = Math.max(6, weeklyTarget - 2);
    if (profile.recoveryLevel === 'high') weeklyTarget = Math.min(16, weeklyTarget + 1);
    if (goal === 'returnAfterBreak' || goal === 'maintenance') weeklyTarget = Math.max(6, weeklyTarget - 3);

    const maxExPerDay = sessionMinutes < 40 ? 4 : sessionMinutes < 55 ? 5 : sessionMinutes < 75 ? 6 : 7;
    const baseRIR = (isMinor || effectiveExp === 'beginner' || goal === 'returnAfterBreak') ? 3 : 2;
    const repProfile = isMinor
      ? { cMin: 8, cMax: 12, iMin: 10, iMax: 15, cRest: 120, iRest: 60 }
      : goal === 'strength'
      ? { cMin: 4, cMax: 6, iMin: 8, iMax: 10, cRest: 180, iRest: 90 }
      : goal === 'endurance'
      ? { cMin: 12, cMax: 15, iMin: 15, iMax: 20, cRest: 60, iRest: 45 }
      : goal === 'powerbuilding'
      ? { cMin: 5, cMax: 8, iMin: 10, iMax: 14, cRest: 150, iRest: 75 }
      : (goal === 'hypertrophy' || goal === 'bodyRecomposition')
      ? { cMin: 6, cMax: 10, iMin: 10, iMax: 15, cRest: 120, iRest: 60 }
      : { cMin: 8, cMax: 12, iMin: 10, iMax: 14, cRest: 105, iRest: 60 };

    const blueprints = this._blueprints(split, daysCount);
    const usedGlobal = new Set();
    const days = [];

    blueprints.forEach((bp, dayIdx) => {
      const usedInDay = new Set();
      const dayExercises = [];

      for (const slot of bp.slots.slice(0, maxExPerDay)) {
        const candidates = pool.filter((ex) => ex.primaryMuscle === slot.muscle && !usedInDay.has(ex.id));
        if (candidates.length === 0) continue;

        candidates.sort((a, b) => {
          const sa = this._scoreEx(a, slot, preferredSet, usedGlobal, dayIdx > 0);
          const sb = this._scoreEx(b, slot, preferredSet, usedGlobal, dayIdx > 0);
          return sb - sa || a.name.localeCompare(b.name, 'ru');
        });

        const picked = candidates[0];
        usedInDay.add(picked.id);
        usedGlobal.add(picked.id);

        const freq = Math.max(1, blueprints.filter((b) => b.slots.some((s) => s.muscle === slot.muscle)).length);
        let workingSets = Math.round(weeklyTarget / freq);
        if (!MUSCLE_GROUPS[slot.muscle]?.large && !picked.isCompound) workingSets = Math.min(workingSets, 3);
        if (sessionMinutes < 45) workingSets = Math.min(workingSets, 3);
        workingSets = Math.min(4, Math.max(2, workingSets));

        const isPrimaryComp = picked.isCompound && dayExercises.length < 2;
        const repMin = isPrimaryComp ? repProfile.cMin : repProfile.iMin;
        const repMax = isPrimaryComp ? repProfile.cMax : repProfile.iMax;
        const restSeconds = isPrimaryComp ? repProfile.cRest : repProfile.iRest;
        const warmupSets = isPrimaryComp ? (effectiveExp === 'beginner' ? 1 : 2) : 0;

        dayExercises.push({
          exerciseId: picked.id,
          exerciseName: picked.name,
          primaryMuscle: picked.primaryMuscle,
          equipment: picked.equipment,
          warmupSets,
          workingSets,
          repMin,
          repMax,
          recommendedWeightKg: this._estimateStartWeight(picked, profile.currentWorkingWeights || {}),
          restSeconds,
          targetRIR: baseRIR,
          supersetGroup: null,
          hasDropSet: false,
          notes: picked.safetyNotes || ''
        });
      }

      days.push({ name: bp.name, exercises: dayExercises });
    });

    const avgMin = Math.max(30, Math.round(
      days.reduce((acc, d) => acc + d.exercises.reduce((ea, ex) => ea + (ex.warmupSets + ex.workingSets) * (45 + ex.restSeconds), 300) / 60, 0) / Math.max(1, days.length)
    ));

    const parts = [
      `Программа «${SPLIT_TYPES[split] || split}» на ${daysCount} дн/нед подобрана под цель «${TRAINING_GOALS[goal] || goal}» и уровень «${EXPERIENCE_LEVELS[effectiveExp].name}».`,
      `Целевой недельный объём — около ${weeklyTarget} рабочих подходов на крупную группу мышц с учётом возраста (${profile.age} лет) и восстановления.`,
      `Используется ${(PERIODIZATION_TYPES[periodization] || '').toLowerCase()}, ориентировочное время занятия — ${avgMin} мин.`
    ];
    if (isMinor) {
      parts.push('Включён безопасный подростковый режим: обязательный запас 2–3 RIR, ограничение предельной нагрузки и акцент на технике.');
    }

    return {
      id: uid('gen_prog'),
      name: `Персональный план: ${SPLIT_TYPES[split] || split} (${daysCount} дн.)`,
      description: `Автоматический план на ${durationWeeks} нед., ${daysCount} трен/нед (~${avgMin} мин/занятие).`,
      rationale: parts.join(' '),
      difficulty: effectiveExp,
      goal,
      splitType: split,
      periodizationType: periodization,
      durationWeeks,
      daysPerWeek: daysCount,
      requiredEquipment: [...equipSet],
      progressionPrinciple: isMinor
        ? 'Щадящая двойная прогрессия с запасом 2–3 RIR и контролем техники.'
        : `Двойная прогрессия: выход на верхнюю границу повторений во всех подходах с RIR ${baseRIR}, затем шаг веса.`,
      adultOnly: false,
      sourceType: 'generated',
      days
    };
  },

  _scoreEx(ex, slot, preferredSet, usedGlobal, preferFresh) {
    let s = 0;
    if (preferredSet.has(ex.id)) s += 40;
    if (ex.isCompound === slot.compound) s += 25;
    if (slot.pattern && ex.movementPattern === slot.pattern) s += 20;
    if (preferFresh && !usedGlobal.has(ex.id)) s += 15;
    if (ex.equipment === 'barbell' || ex.equipment === 'dumbbell' || ex.equipment === 'cable') s += 5;
    return s;
  },

  _estimateStartWeight(ex, weights) {
    if (weights[ex.id] > 0) return weights[ex.id];
    const step = ex.minWeightIncrementKg || 2.5;
    const round = (v) => (step > 0 ? Math.round(v / step) * step : Math.round(v * 2) / 2);
    if (ex.id.includes('incline_bench') && weights.bench_press_barbell > 0) return round(weights.bench_press_barbell * 0.78);
    if (ex.id === 'bench_press_dumbbell' && weights.bench_press_barbell > 0) return round(weights.bench_press_barbell * 0.35);
    if (ex.id === 'romanian_deadlift_barbell' && weights.conventional_deadlift > 0) return round(weights.conventional_deadlift * 0.72);
    if (ex.id === 'leg_press_45' && weights.back_squat_barbell > 0) return round(weights.back_squat_barbell * 1.35);
    return null;
  },

  _blueprints(split, daysCount) {
    if (split === 'upperLower') {
      const cycle = [
        { name: 'Верх А — База', slots: [
          { muscle: 'chest', pattern: 'horizontalPush', compound: true },
          { muscle: 'upperBack', pattern: 'horizontalPull', compound: true },
          { muscle: 'frontDelts', pattern: 'verticalPush', compound: true },
          { muscle: 'lats', pattern: 'verticalPull', compound: true },
          { muscle: 'biceps', pattern: 'armFlexion', compound: false },
          { muscle: 'triceps', pattern: 'armExtension', compound: false }
        ]},
        { name: 'Низ А — Квадрицепс и кор', slots: [
          { muscle: 'quads', pattern: 'quadDominant', compound: true },
          { muscle: 'hamstrings', pattern: 'hipHinge', compound: true },
          { muscle: 'glutes', pattern: 'gluteIsolation', compound: true },
          { muscle: 'calves', pattern: 'calfRaise', compound: false },
          { muscle: 'abs', pattern: 'coreFlexion', compound: false }
        ]},
        { name: 'Верх Б — Объём', slots: [
          { muscle: 'lats', pattern: 'verticalPull', compound: true },
          { muscle: 'chest', pattern: 'horizontalPush', compound: true },
          { muscle: 'upperBack', pattern: 'horizontalPull', compound: true },
          { muscle: 'sideDelts', pattern: 'shoulderIsolation', compound: false },
          { muscle: 'rearDelts', pattern: 'shoulderIsolation', compound: false },
          { muscle: 'triceps', pattern: 'armExtension', compound: false }
        ]},
        { name: 'Низ Б — Задняя цепь', slots: [
          { muscle: 'hamstrings', pattern: 'hipHinge', compound: true },
          { muscle: 'glutes', pattern: 'gluteIsolation', compound: true },
          { muscle: 'quads', pattern: 'quadDominant', compound: true },
          { muscle: 'calves', pattern: 'calfRaise', compound: false },
          { muscle: 'core', pattern: 'coreStability', compound: false }
        ]}
      ];
      return Array.from({ length: daysCount }, (_, i) => cycle[i % cycle.length]);
    }

    if (split === 'pushPullLegs' || split === 'combined') {
      const push = { name: 'Push — Грудь, плечи, трицепс', slots: [
        { muscle: 'chest', pattern: 'horizontalPush', compound: true },
        { muscle: 'frontDelts', pattern: 'verticalPush', compound: true },
        { muscle: 'chest', pattern: 'horizontalPush', compound: false },
        { muscle: 'sideDelts', pattern: 'shoulderIsolation', compound: false },
        { muscle: 'triceps', pattern: 'armExtension', compound: false }
      ]};
      const pull = { name: 'Pull — Спина, задние дельты, бицепс', slots: [
        { muscle: 'lats', pattern: 'verticalPull', compound: true },
        { muscle: 'upperBack', pattern: 'horizontalPull', compound: true },
        { muscle: 'rearDelts', pattern: 'shoulderIsolation', compound: false },
        { muscle: 'biceps', pattern: 'armFlexion', compound: false },
        { muscle: 'forearms', pattern: 'armFlexion', compound: false }
      ]};
      const legs = { name: 'Legs — Ноги, ягодицы, пресс', slots: [
        { muscle: 'quads', pattern: 'quadDominant', compound: true },
        { muscle: 'hamstrings', pattern: 'hipHinge', compound: true },
        { muscle: 'glutes', pattern: 'gluteIsolation', compound: true },
        { muscle: 'calves', pattern: 'calfRaise', compound: false },
        { muscle: 'abs', pattern: 'coreFlexion', compound: false }
      ]};
      const ppl = [push, pull, legs];
      return Array.from({ length: daysCount }, (_, i) => {
        const bp = ppl[i % 3];
        return daysCount > 3 ? { ...bp, name: `${bp.name} (${Math.floor(i / 3) + 1})` } : bp;
      });
    }

    if (split === 'broSplit') {
      const base = [
        { name: 'Грудь и бицепс', slots: [
          { muscle: 'chest', pattern: 'horizontalPush', compound: true },
          { muscle: 'chest', pattern: 'horizontalPush', compound: true },
          { muscle: 'chest', pattern: 'horizontalPush', compound: false },
          { muscle: 'biceps', pattern: 'armFlexion', compound: false },
          { muscle: 'biceps', pattern: 'armFlexion', compound: false }
        ]},
        { name: 'Спина и трицепс', slots: [
          { muscle: 'lats', pattern: 'verticalPull', compound: true },
          { muscle: 'upperBack', pattern: 'horizontalPull', compound: true },
          { muscle: 'triceps', pattern: 'armExtension', compound: false },
          { muscle: 'triceps', pattern: 'armExtension', compound: false }
        ]},
        { name: 'Ноги и плечи', slots: [
          { muscle: 'quads', pattern: 'quadDominant', compound: true },
          { muscle: 'hamstrings', pattern: 'hipHinge', compound: true },
          { muscle: 'frontDelts', pattern: 'verticalPush', compound: true },
          { muscle: 'sideDelts', pattern: 'shoulderIsolation', compound: false },
          { muscle: 'calves', pattern: 'calfRaise', compound: false }
        ]},
        { name: 'Дельты, руки и кор', slots: [
          { muscle: 'sideDelts', pattern: 'shoulderIsolation', compound: false },
          { muscle: 'rearDelts', pattern: 'shoulderIsolation', compound: false },
          { muscle: 'biceps', pattern: 'armFlexion', compound: false },
          { muscle: 'core', pattern: 'coreStability', compound: false }
        ]}
      ];
      return Array.from({ length: daysCount }, (_, i) => base[i % base.length]);
    }

    // Full Body default
    return Array.from({ length: daysCount }, (_, idx) => {
      if (idx % 2 === 0) {
        return {
          name: `День ${idx + 1} — Всё тело (акцент А)`,
          slots: [
            { muscle: 'quads', pattern: 'quadDominant', compound: true },
            { muscle: 'chest', pattern: 'horizontalPush', compound: true },
            { muscle: 'lats', pattern: 'verticalPull', compound: true },
            { muscle: 'hamstrings', pattern: 'hipHinge', compound: true },
            { muscle: 'sideDelts', pattern: 'shoulderIsolation', compound: false },
            { muscle: 'abs', pattern: 'coreFlexion', compound: false }
          ]
        };
      }
      return {
        name: `День ${idx + 1} — Всё тело (акцент Б)`,
        slots: [
          { muscle: 'hamstrings', pattern: 'hipHinge', compound: true },
          { muscle: 'frontDelts', pattern: 'verticalPush', compound: true },
          { muscle: 'upperBack', pattern: 'horizontalPull', compound: true },
          { muscle: 'glutes', pattern: 'gluteIsolation', compound: true },
          { muscle: 'biceps', pattern: 'armFlexion', compound: false },
          { muscle: 'triceps', pattern: 'armExtension', compound: false }
        ]
      };
    });
  }
};

// MARK: - Progression Analyzer

export const ProgressionAnalyzer = {
  analyze({ exerciseId, repMin, repMax, workingSetsCount, minWeightStepKg, sessions, isMinor, progressionMode, customStepKg = 2.5 }) {
    const step = progressionMode === 'customStep'
      ? Math.max(0.5, Number(customStepKg) || 2.5)
      : (minWeightStepKg > 0 ? minWeightStepKg : 2.5);

    const round = (v) => (step > 0 ? Math.round(v / step) * step : Math.round(v * 2) / 2);

    const entries = [...sessions]
      .sort((a, b) => new Date(b.finishedAt) - new Date(a.finishedAt))
      .map((s) => {
        const ex = (s.exercises || []).find((e) => e.exerciseId === exerciseId && !e.isSkipped);
        if (!ex) return null;
        const done = (ex.sets || []).filter((st) => st.setType !== 'warmup' && st.isCompleted);
        return done.length ? { date: new Date(s.finishedAt), sets: done } : null;
      })
      .filter(Boolean);

    if (entries.length === 0) {
      return {
        type: 'maintain',
        title: 'Первая фиксация упражнения',
        explanation: 'Выполните рабочие подходы в комфортном весе с запасом 2–3 повторения.',
        requiresConfirmation: false,
        suggestedWeightKg: null
      };
    }

    const latest = entries[0];
    const daysSince = Math.floor((Date.now() - latest.date.getTime()) / 86400000);
    if (daysSince > 14) {
      const lastW = Math.max(...latest.sets.map((s) => Number(s.weightKg) || 0));
      const reduced = round(lastW * 0.9);
      return {
        type: 'deload',
        title: `Мягкий возврат после паузы (${daysSince} дн.)`,
        explanation: `После перерыва более 2 недель начните с ${formatWeight(reduced)} кг (−10%) для безопасной адаптации.`,
        requiresConfirmation: true,
        suggestedWeightKg: reduced
      };
    }

    if (entries.length >= 3) {
      const vols = entries.slice(0, 3).map((e) => e.sets.reduce((acc, s) => acc + s.weightKg * s.reps, 0));
      if (vols[0] < vols[1] && vols[1] < vols[2]) {
        return {
          type: 'checkRecovery',
          title: 'Снижение результатов 2+ тренировки подряд',
          explanation: 'Проверьте сон, питание и усталость — при необходимости проведите разгрузочную неделю.',
          requiresConfirmation: false,
          suggestedWeightKg: null
        };
      }
    }

    const workingWeight = Math.max(...latest.sets.map((s) => Number(s.weightKg) || 0));
    const allHitMax = latest.sets.length >= workingSetsCount && latest.sets.every((s) => s.reps >= repMax);
    const rirs = latest.sets.map((s) => s.rir).filter((r) => r !== null && r !== undefined);
    const avgRIR = rirs.length ? rirs.reduce((a, b) => a + b, 0) / rirs.length : (isMinor ? 2 : 1.5);
    const minAllowedRIR = isMinor ? 2 : 1;

    if (allHitMax && avgRIR >= minAllowedRIR) {
      if (minWeightStepKg <= 0 && workingWeight === 0) {
        return {
          type: 'increaseReps',
          title: 'Прогрессия повторениями',
          explanation: `Цель ${repMax} повторений закрыта — попробуйте добавить 1–2 повторения.`,
          requiresConfirmation: false,
          suggestedWeightKg: null
        };
      }
      const nextWeight = round(workingWeight + step);
      return {
        type: 'increaseWeight',
        title: `Готовность к повышению веса: ${formatWeight(nextWeight)} кг`,
        explanation: `Все подходы закрыты на ${repMax}+ повт. с достаточным запасом. Подтвердите шаг +${formatWeight(step)} кг и начните с ${repMin} повт.`,
        requiresConfirmation: true,
        suggestedWeightKg: nextWeight
      };
    }

    if (allHitMax && avgRIR < minAllowedRIR) {
      return {
        type: 'maintain',
        title: `Сохранить вес ${formatWeight(workingWeight)} кг`,
        explanation: isMinor
          ? 'Повторения закрыты, но запас меньше 2 RIR. Закрепите вес с чистой техникой.'
          : 'Цель закрыта на пределе запаса — закрепите текущий вес перед повышением.',
        requiresConfirmation: false,
        suggestedWeightKg: null
      };
    }

    const avgReps = Math.round(latest.sets.reduce((acc, s) => acc + s.reps, 0) / Math.max(1, latest.sets.length));
    const targetNext = Math.min(repMax, Math.max(repMin, avgReps + 1));
    return {
      type: 'increaseReps',
      title: `Сохранить вес ${formatWeight(workingWeight)} кг`,
      explanation: `Двойная прогрессия: удерживайте ${formatWeight(workingWeight)} кг и стремитесь к ${targetNext} повторениям.`,
      requiresConfirmation: false,
      suggestedWeightKg: null
    };
  }
};

// MARK: - Strength Metrics

export const StrengthMetricsCalculator = {
  estimated1RM(weightKg, reps) {
    const w = Number(weightKg) || 0;
    const r = Number(reps) || 0;
    if (w <= 0 || r < 1) return { epleyKg: 0, brzyckiKg: null, averageKg: 0, note: 'Недостаточно данных' };
    if (r === 1) return { epleyKg: w, brzyckiKg: w, averageKg: w, note: 'Фактический 1ПМ.' };
    const epley = w * (1 + r / 30);
    const brzycki = r < 13 ? (w * 36) / (37 - r) : null;
    const avg = brzycki !== null ? (epley + brzycki) / 2 : epley;
    const note =
      r <= 6
        ? 'Высокая точность расчёта (2–6 повт.). Это оценка, а не фактически поднятый максимум.'
        : r <= 10
        ? 'Умеренная точность расчёта (7–10 повт.). Не выдаётся за фактический 1ПМ.'
        : 'Пониженная точность при >10 повторениях — используйте только как ориентир.';
    return {
      epleyKg: Math.round(epley * 10) / 10,
      brzyckiKg: brzycki !== null ? Math.round(brzycki * 10) / 10 : null,
      averageKg: Math.round(avg * 10) / 10,
      note
    };
  },

  sessionTonnage(exercises) {
    return (exercises || [])
      .filter((ex) => !ex.isSkipped)
      .reduce(
        (sum, ex) =>
          sum +
          (ex.sets || [])
            .filter((s) => s.isCompleted && s.setType !== 'warmup')
            .reduce((acc, s) => acc + (Number(s.weightKg) || 0) * (Number(s.reps) || 0), 0),
        0
      );
  },

  weeklySetsByMuscle(sessions) {
    const cutoff = Date.now() - 7 * 86400000;
    const map = {};
    for (const s of sessions || []) {
      if (new Date(s.finishedAt).getTime() < cutoff) continue;
      for (const ex of s.exercises || []) {
        if (ex.isSkipped) continue;
        const setsDone = (ex.sets || []).filter((st) => st.isCompleted && st.setType !== 'warmup').length;
        if (setsDone <= 0) continue;
        map[ex.primaryMuscle] = (map[ex.primaryMuscle] || 0) + setsDone;
        for (const sec of ex.secondaryMuscles || []) {
          map[sec] = (map[sec] || 0) + setsDone * 0.5;
        }
      }
    }
    return map;
  },

  adherencePercent(sessions, plannedDaysPerWeek, weeks = 4) {
    if (!plannedDaysPerWeek || plannedDaysPerWeek <= 0) return 0;
    const cutoff = Date.now() - weeks * 7 * 86400000;
    const count = (sessions || []).filter((s) => new Date(s.finishedAt).getTime() >= cutoff).length;
    return Math.min(100, (count / (plannedDaysPerWeek * weeks)) * 100);
  }
};

// MARK: - Nutrition Calculator (with strict <18 safe mode)

export const NutritionCalculator = {
  calculateTargets(profile, showCaloriesForAdult = true) {
    const age = Number(profile.age) || 25;
    const weight = Number(profile.weightKg) || 75;
    const height = Number(profile.heightCm) || 175;
    const isMinor = age < 18;
    const waterMl = Math.max(1600, Math.min(4000, Math.round((weight * 33) / 50) * 50));
    const fiber = isMinor ? 26 : Math.max(25, Math.min(38, Math.round(weight * 0.38)));

    if (isMinor) {
      return {
        isMinorSafeMode: true,
        targetKcal: null,
        proteinGrams: null,
        fatGrams: null,
        carbsGrams: null,
        fiberGrams: fiber,
        waterMilliliters: waterMl,
        headlineNote: 'Безопасный режим питания для пользователей младше 18 лет',
        detailedGuidance:
          'В период роста отключены расчёт дефицита калорий, ограничительные диеты и цели похудения. Фокусируйтесь на регулярном разнообразном питании. Индивидуальные потребности рекомендуется обсудить со специалистом по питанию подростков.',
        teenChecklist: [
          'Регулярные завтрак, обед и ужин + 1–2 питательных перекуса',
          'Источник качественного белка в каждом основном приёме пищи',
          'Сложные углеводы (крупы, хлеб, картофель) для энергии и роста',
          'Овощи, фрукты, молочные или обогащённые продукты',
          'Достаточно воды в течение дня без жёстких ограничений'
        ]
      };
    }

    const genderOffset = profile.gender === 'male' ? 5 : profile.gender === 'female' ? -161 : -78;
    const bmr = 10 * weight + 6.25 * height - 5 * age + genderOffset;
    const mult = (ACTIVITY_LEVELS[profile.activityLevel]?.mult || 1.55) + Math.max(0, (profile.trainingDaysPerWeek || 3) - 2) * 0.03;
    const tdee = bmr * mult;

    let delta = 0;
    if (profile.primaryGoal === 'hypertrophy') delta = 220;
    else if (profile.primaryGoal === 'strength' || profile.primaryGoal === 'powerbuilding') delta = 150;
    else if (profile.primaryGoal === 'bodyRecomposition') delta = -300;

    const kcal = Math.max(1400, Math.round((tdee + delta) / 10) * 10);
    const pPerKg = ['hypertrophy', 'bodyRecomposition', 'strength'].includes(profile.primaryGoal) ? 1.8 : 1.5;
    const protein = Math.round(weight * pPerKg);
    const fat = Math.round(weight * 0.9);
    const carbs = Math.round(Math.max(200, kcal - (protein * 4 + fat * 9)) / 4);

    return {
      isMinorSafeMode: false,
      targetKcal: showCaloriesForAdult ? kcal : null,
      proteinGrams: protein,
      fatGrams: fat,
      carbsGrams: carbs,
      fiberGrams: fiber,
      waterMilliliters: waterMl,
      headlineNote: 'Ориентировочный расчёт по формуле Миффлина — Сан-Жеора (18+)',
      detailedGuidance: 'Значения КБЖУ являются приблизительным научным ориентиром и корректируются по реальной динамике веса и самочувствия.',
      teenChecklist: []
    };
  },

  macrosForGrams(food, grams) {
    const f = Math.max(0, Number(grams) || 0) / 100;
    return {
      kcal: Math.round(food.kcalPer100g * f * 10) / 10,
      protein: Math.round(food.proteinPer100g * f * 10) / 10,
      fat: Math.round(food.fatPer100g * f * 10) / 10,
      carbs: Math.round(food.carbsPer100g * f * 10) / 10,
      fiber: Math.round((food.fiberPer100g || 0) * f * 10) / 10
    };
  }
};

// MARK: - Meal Plan Generator

export const MealPlanGenerator = {
  filterRecipes(recipes, profile, maxPrepTime = 60) {
    const allergies = new Set(profile.allergies || []);
    const prefs = new Set(profile.dietaryPreferences || []);
    const maxBudgetRank = BUDGET_TIERS[profile.budgetTier]?.rank ?? 1;

    return recipes.filter((r) => {
      if (r.prepTimeMinutes > maxPrepTime) return false;
      if ((r.allergens || []).some((a) => allergies.has(a))) return false;
      if ((BUDGET_TIERS[r.budgetTier]?.rank ?? 1) > maxBudgetRank) return false;
      if (prefs.has('vegan') && !(r.dietaryTags || []).includes('vegan')) return false;
      if (prefs.has('vegetarian') && !(r.dietaryTags || []).includes('vegetarian')) return false;
      if (prefs.has('glutenFree') && !(r.dietaryTags || []).includes('glutenFree')) return false;
      if (prefs.has('lactoseFree') && !(r.dietaryTags || []).includes('lactoseFree')) return false;
      return true;
    });
  },

  generateDay({ profile, recipes, preferredIngredients = [], maxPrepTime = 60, dayTitle = 'План на день', excludeKeys = new Set(), favoriteIds = new Set() }) {
    const filtered = this.filterRecipes(recipes, profile, maxPrepTime);
    const pool = filtered.length ? filtered : recipes;
    const isMinor = Number(profile.age) < 18;
    const count = Number(profile.mealCountPerDay) || 4;
    const slots = count <= 3 ? ['breakfast', 'lunch', 'dinner'] : count === 4 ? ['breakfast', 'lunch', 'dinner', 'snack'] : ['breakfast', 'lunch', 'snack', 'dinner', 'snack'];
    const targets = NutritionCalculator.calculateTargets(profile, true);
    const dailyKcal = targets.targetKcal || 2200;
    const prefs = preferredIngredients.map((s) => s.trim().toLowerCase()).filter(Boolean);

    const used = new Set(excludeKeys);
    const entries = [];

    for (const slot of slots) {
      let candidates = pool.filter((r) => r.categories.includes(slot) || (slot === 'snack' && (r.categories.includes('smoothie') || r.categories.includes('dessert'))));
      if (!candidates.length) candidates = pool;
      const fresh = candidates.filter((r) => !used.has(r.id));
      const finalPool = fresh.length ? fresh : candidates;

      finalPool.sort((a, b) => this._score(b, prefs, isMinor, dailyKcal / slots.length, favoriteIds) - this._score(a, prefs, isMinor, dailyKcal / slots.length, favoriteIds));
      const picked = finalPool[0];
      if (!picked) continue;
      used.add(picked.id);

      const share = slot === 'breakfast' ? 0.25 : slot === 'lunch' ? 0.35 : slot === 'dinner' ? 0.28 : 0.12;
      const servings = isMinor ? 1 : Math.min(2, Math.max(1, Math.round(((dailyKcal * share) / Math.max(100, picked.kcalPerServing)) * 2) / 2));

      entries.push({
        id: uid('mp'),
        slot,
        recipeId: picked.id,
        title: picked.name,
        servings,
        kcal: Math.round(picked.kcalPerServing * servings),
        protein: Math.round(picked.proteinPerServing * servings * 10) / 10,
        fat: Math.round(picked.fatPerServing * servings * 10) / 10,
        carbs: Math.round(picked.carbsPerServing * servings * 10) / 10,
        fiber: Math.round(picked.fiberPerServing * servings * 10) / 10,
        prepTimeMinutes: picked.prepTimeMinutes,
        ingredients: picked.ingredients.map((ing) => ({
          ...ing,
          grams: Math.round((ing.grams / Math.max(1, picked.servings)) * servings)
        }))
      });
    }

    return { id: uid('mpd'), dayTitle, entries };
  },

  generateWeek(opts) {
    const names = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
    const recent = new Set();
    return names.map((dayTitle, idx) => {
      const day = this.generateDay({ ...opts, dayTitle, excludeKeys: recent });
      day.entries.forEach((e) => recent.add(e.recipeId));
      if (idx % 2 === 1) recent.clear();
      return day;
    });
  },

  aggregateShoppingList(days) {
    const map = {};
    for (const d of days) {
      for (const e of d.entries) {
        for (const ing of e.ingredients || []) {
          map[ing.foodName] = (map[ing.foodName] || 0) + (Number(ing.grams) || 0);
        }
      }
    }
    return Object.entries(map)
      .map(([name, grams]) => ({ id: uid('shop'), name, grams: Math.round(grams), isChecked: false }))
      .sort((a, b) => a.name.localeCompare(b.name, 'ru'));
  },

  _score(rec, prefs, isMinor, targetKcal, favoriteIds) {
    let s = 0;
    if (prefs.length) {
      const hits = rec.ingredients.filter((i) => prefs.some((p) => i.foodName.toLowerCase().includes(p))).length;
      s += hits * 35;
    }
    if (favoriteIds.has(rec.id)) s += 15;
    if (rec.proteinPerServing >= 22) s += 10;
    if (isMinor) {
      if (rec.kcalPerServing >= 300) s += 10;
      if (rec.fiberPerServing >= 4) s += 8;
    } else {
      s += Math.max(0, 20 - Math.abs(rec.kcalPerServing - targetKcal) / 30);
    }
    return s;
  }
};

// MARK: - Open Food Facts Client (Web)

export const OpenFoodFactsClient = {
  async fetchByBarcode(barcode) {
    const code = String(barcode || '').trim();
    if (!code) throw new Error('Введите штрихкод.');
    let res;
    try {
      res = await fetch(`https://world.openfoodfacts.org/api/v2/product/${encodeURIComponent(code)}.json`);
    } catch {
      throw new Error('Нет подключения к интернету. Выберите продукт из локальной базы или введите данные с упаковки вручную.');
    }
    if (!res.ok) throw new Error('Сервис Open Food Facts временно недоступен.');
    const json = await res.json();
    if (json.status !== 1 || !json.product) {
      throw new Error('Продукт не найден в Open Food Facts. Добавьте его вручную.');
    }
    return this._mapProduct(json.product, code);
  },

  async search(query) {
    const q = String(query || '').trim();
    if (!q) return [];
    let res;
    try {
      res = await fetch(
        `https://world.openfoodfacts.org/cgi/search.pl?search_terms=${encodeURIComponent(q)}&search_simple=1&action=process&json=1&page_size=15&lc=ru`
      );
    } catch {
      throw new Error('Нет подключения к интернету.');
    }
    if (!res.ok) throw new Error('Ошибка поиска в Open Food Facts.');
    const json = await res.json();
    return (json.products || []).map((p) => {
      try {
        return this._mapProduct(p, p.code);
      } catch {
        return null;
      }
    }).filter(Boolean);
  },

  _mapProduct(p, code) {
    const name = (p.product_name_ru || p.product_name || '').trim();
    const n = p.nutriments || {};
    const kcal = n['energy-kcal_100g'];
    if (!name || kcal === undefined || kcal === null) {
      throw new Error('Неполные данные КБЖУ в Open Food Facts — введите значения с упаковки вручную.');
    }
    return {
      id: `off_${code || uid('off')}`,
      barcode: code || null,
      name,
      brand: p.brands || '',
      category: 'Open Food Facts',
      kcalPer100g: Math.max(0, Number(kcal) || 0),
      proteinPer100g: Math.max(0, Number(n.proteins_100g) || 0),
      fatPer100g: Math.max(0, Number(n.fat_100g) || 0),
      carbsPer100g: Math.max(0, Number(n.carbohydrates_100g) || 0),
      fiberPer100g: Math.max(0, Number(n.fiber_100g) || 0),
      defaultServingGrams: 100,
      defaultServingName: '100 г',
      allergens: [],
      isCustom: false,
      source: 'openFoodFacts'
    };
  }
};

// MARK: - AI Assistant (Offline-first + Optional Proxy)

export const LocalFitnessAdvisor = {
  respond(query, { profile, activeProgram, sessions, exercises, recipes, allowPersonalData }) {
    const q = String(query || '').trim().toLowerCase();
    const isMinor = Number(profile.age) < 18;

    const medicalKeys = ['боль', 'болит', 'травм', 'прострел', 'воспал', 'грыж', 'диагноз', 'лекарств', 'стероид', 'фарма', 'анабол'];
    if (medicalKeys.some((k) => q.includes(k))) {
      return '⚠️ Важно для безопасности: я не ставлю медицинские диагнозы, не назначаю препараты и не советую тренироваться через боль.\n\nПри острой или суставной боли прекратите упражнение и обратитесь к врачу (спортивному врачу или травматологу). Затем отметьте ограничение в Профиле, чтобы исключить нагружающие движения.';
    }

    if (isMinor && (q.includes('похуд') || q.includes('сушк') || q.includes('дефицит'))) {
      return 'Для пользователей младше 18 лет дефицит калорий и программы снижения веса отключены. В период роста важны полноценные приёмы пищи, белок, сложные углеводы, овощи и сон. По индивидуальным вопросам обратитесь к педиатру или специалисту по питанию подростков.';
    }

    if (q.includes('замен') || q.includes('альтернатив')) {
      const matched = this._findExercise(q, exercises);
      if (matched) {
        const alts = ExerciseSubstitutionEngine.suggest(matched, exercises, profile.availableEquipment, profile.limitations, true, 4);
        if (alts.length) {
          const lines = alts.map((a) => `• ${a.exercise.name} (${EQUIPMENT_LIST[a.exercise.equipment]?.name}) — ${a.reason}`).join('\n');
          return `Подходящие замены для «${matched.name}»:\n${lines}\n\nНапоминание: при смене инвентаря не переносите рабочий вес автоматически.`;
        }
      }
      return 'Во время тренировки нажмите «Замена» на карточке любого упражнения — система подберёт аналоги с учётом основной мышцы, инвентаря и ваших ограничений.';
    }

    if (q.includes('проанализ') || q.includes('месяц') || q.includes('истори') || q.includes('результ')) {
      if (!allowPersonalData) {
        return 'Чтобы я мог анализировать вашу тренировочную историю, включите переключатель «Разрешить анализ моих тренировок» выше. По умолчанию данные остаются полностью приватными.';
      }
      const monthCutoff = Date.now() - 30 * 86400000;
      const month = sessions.filter((s) => new Date(s.finishedAt).getTime() >= monthCutoff);
      if (!month.length) {
        return 'За последние 30 дней пока нет завершённых тренировок. Завершите первое занятие, и я сделаю подробный разбор.';
      }
      const tonnage = Math.round(month.reduce((acc, s) => acc + (s.totalVolumeKg || 0), 0));
      const avgMin = Math.round(month.reduce((acc, s) => acc + (s.durationSeconds || 0), 0) / month.length / 60);
      const setsMap = StrengthMetricsCalculator.weeklySetsByMuscle(month);
      const top = Object.entries(setsMap).sort((a, b) => b[1] - a[1]).slice(0, 3).map(([m, v]) => `${MUSCLE_GROUPS[m]?.short || m} (${Math.round(v)} подх.)`).join(', ');
      return `Анализ за последние 30 дней:\n• Тренировок: ${month.length}\n• Суммарный тоннаж: ${tonnage} кг\n• Средняя длительность: ${avgMin} мин\n• Топ групп за неделю: ${top || 'нет данных'}\n\nСовет: держите сон 7–9 часов и используйте двойную прогрессию без форсирования весов.`;
    }

    if (q.includes('перестал') || q.includes('плато') || q.includes('не раст') || q.includes('застрял')) {
      return 'Основные причины плато в жиме или других базовых движениях:\n1. Недосып (<7 ч) или накопленная усталость — попробуйте разгрузочную неделю (−35% подходов).\n2. Постоянная работа в отказ (0 RIR) — оставьте 1–2 RIR.\n3. Недостаточный недельный объём (ориентир 10–16 подходов на крупную группу в неделю).\n4. Проверьте стабильность техники и паузы в нижней точке.';
    }

    if (q.includes('достаточно') || q.includes('спин') || q.includes('объём') || q.includes('объем')) {
      if (allowPersonalData && activeProgram) {
        let backSets = 0;
        for (const d of activeProgram.days || []) {
          for (const ex of d.exercises || []) {
            if (['lats', 'upperBack', 'rearDelts'].includes(ex.primaryMuscle)) backSets += ex.workingSets || 0;
          }
        }
        return `В вашей активной программе «${activeProgram.name}» запланировано ${backSets} прямых рабочих подходов на спину и задние дельты в неделю. Оптимальный диапазон для большинства атлетов — 10–16 подходов (сочетание вертикальных и горизонтальных тяг).`;
      }
      return 'Для спины оптимально 10–16 рабочих подходов в неделю, сочетая вертикальные тяги (широчайшие) и горизонтальные тяги (толщина спины и задние дельты).';
    }

    if (q.includes('распредел') || q.includes('три дня') || q.includes('3 дня')) {
      return 'Для 3 тренировок в неделю отлично подходят:\n1. Full Body 3 дня — высокая частота (3 раза в неделю на мышцу) и стабильная техника.\n2. Push / Pull / Legs или ротация Верх/Низ.\n\nВы можете автоматически сгенерировать такой план в разделе «Тренировки → Авто-подбор».';
    }

    if (q.includes('белок') || q.includes('белка') || q.includes('протеин') || q.includes('бжу') || q.includes('кбжу')) {
      const w = Number(profile.weightKg) || 75;
      if (allowPersonalData && Number(profile.age) >= 18) {
        const minP = Math.round(w * 1.6);
        const maxP = Math.round(w * 2.2);
        return `При силовых тренировках научный ориентир по белку — 1.6–2.2 г на 1 кг массы тела.\n\nДля вашего текущего веса (${w} кг) это примерно ${minP}–${maxP} г белка в сутки, распределённых на 3–5 приёмов пищи (птица, рыба, яйца, творог, бобовые, тофу).`;
      }
      return 'Научный ориентир по белку при силовых тренировках — 1.6–2.2 г на 1 кг массы тела в сутки, распределённых на 3–5 приёмов пищи (мясо, птица, рыба, молочные продукты, яйца, бобовые). Для точного расчёта под ваш вес включите доступ к профилю или откройте раздел «Питание».';
    }

    if (q.includes('обед') || q.includes('питан') || q.includes('рецепт')) {
      const allergies = new Set(profile.allergies || []);
      const safe = recipes.find((r) => r.categories.includes('highProtein') && !(r.allergens || []).some((a) => allergies.has(a)));
      if (safe) {
        return `После силовой тренировки хорошо подойдёт блюдо с 25–40 г белка и сложными углеводами.\n\nНапример, из вашей библиотеки: «${safe.name}» (${safe.prepTimeMinutes} мин, Б ${Math.round(safe.proteinPerServing)} г, У ${Math.round(safe.carbsPerServing)} г).`;
      }
      return 'Соберите приём пищи из источника белка (птица, рыба, творог, яйца, тофу), сложного гарнира (гречка, рис, картофель) и овощей.';
    }

    if (q.includes('техник')) {
      const matched = this._findExercise(q, exercises);
      if (matched) {
        const steps = matched.techniqueSteps.map((s, i) => `${i + 1}. ${s}`).join('\n');
        return `Техника «${matched.name}»:\n${steps}\n\nБезопасность: ${matched.safetyNotes}`;
      }
    }

    return 'Я помогу с техникой упражнений, заменой инвентаря, плато в жиме, объёмом программы и сбалансированным питанием. Выберите быстрый вопрос выше или напишите свой запрос.';
  },

  _findExercise(q, exercises) {
    const exact = exercises.find((e) => q.includes(e.name.toLowerCase()));
    if (exact) return exact;
    const words = q.split(/\s+/).filter((w) => w.length >= 4);
    let best = null;
    let bestHits = 0;
    for (const ex of exercises) {
      const low = ex.name.toLowerCase();
      const hits = words.filter((w) => low.includes(w)).length;
      if (hits >= 2 && hits > bestHits) {
        best = ex;
        bestHits = hits;
      }
    }
    return best;
  }
};
