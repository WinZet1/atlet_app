import { ActiveWorkoutController } from './activeWorkout.js';
import {
  MealPlanGenerator,
  NutritionCalculator,
  OpenFoodFactsClient,
  WorkoutProgramGenerator,
  LocalFitnessAdvisor,
  dayKeyForDate,
  uid
} from './engines.js';
import {
  applyTheme,
  defaultProfile,
  defaultUserState,
  downloadTextFile,
  exportFullBackupJSON,
  importFullBackupJSON,
  loadUserState,
  saveUserState
} from './storage.js';
import { renderActiveModal, renderMainApp, renderOnboarding } from './views.js';

const seed = {
  exercises: [],
  programs: [],
  foods: [],
  recipes: [],
  articles: []
};

let state = loadUserState();

const now = new Date();
const ui = {
  tab: 'home',
  modal: null,
  detailId: null,
  mapSide: 'front',
  selectedMuscle: null,
  exSearch: '',
  exMuscle: '',
  exEquip: '',
  exDiff: '',
  exOnlyFav: false,
  showExBodyMap: true,
  progLevel: '',
  progDays: '',
  progDetailDayIdx: 0,
  detailDemoFrame: 0,
  detailDemoPlaying: true,
  diaryDateKey: dayKeyForDate(),
  foodSlot: 'lunch',
  foodSearch: '',
  foodOnlyFav: false,
  foodGrams: 100,
  offResults: [],
  recSearch: '',
  recCat: '',
  recSafe: true,
  recMaxTime: '',
  recipeServings: 1,
  kbSearch: '',
  calYear: now.getFullYear(),
  calMonth: now.getMonth(),
  selectedCalDate: null,
  analyticsExerciseId: '',
  mealPlan: { weekly: false, leftovers: '', days: [] },
  autogen: {
    goal: state.profile.primaryGoal || 'hypertrophy',
    split: 'fullBody',
    days: state.profile.trainingDaysPerWeek || 3,
    weeks: 8,
    preview: null
  },
  builder: null,
  builderTargetDay: 0,
  onboarding: {
    step: 0,
    name: '',
    age: 24,
    gender: 'notSpecified',
    heightCm: 176,
    weightKg: 75,
    experienceLevel: 'beginner',
    fitnessLevel: 'beginner',
    primaryGoal: 'hypertrophy',
    trainingDaysPerWeek: 3,
    sessionDurationMinutes: 60,
    preferredDays: ['mon', 'wed', 'fri'],
    availableEquipment: ['barbell', 'dumbbell', 'machine', 'cable', 'bodyweight'],
    limitations: [],
    lifts: {},
    previewProgram: null
  }
};

let cameraStream = null;

function toast(msg) {
  const root = document.getElementById('toast-root');
  if (!root) return;
  const el = document.createElement('div');
  el.className = 'toast';
  el.textContent = msg;
  root.innerHTML = '';
  root.appendChild(el);
  setTimeout(() => {
    if (el.parentNode) el.remove();
  }, 2600);
}

function save() {
  saveUserState(state);
}

const activeWorkout = new ActiveWorkoutController({
  getState: () => state,
  getSeed: () => seed,
  save,
  rerender,
  toast
});

function stopCamera() {
  if (cameraStream) {
    cameraStream.getTracks().forEach((t) => t.stop());
    cameraStream = null;
  }
}

function rerender() {
  applyTheme(state.settings.themeMode);
  const appEl = document.getElementById('app');
  const modalRoot = document.getElementById('modal-root');
  if (!appEl || !modalRoot) return;

  if (!state.profile.hasCompletedOnboarding) {
    appEl.innerHTML = renderOnboarding(ui, state);
    modalRoot.innerHTML = '';
  } else {
    appEl.innerHTML = renderMainApp(ui, state, seed, activeWorkout);
    modalRoot.innerHTML = renderActiveModal(ui, state, seed);
  }
  activeWorkout.renderOnlyActiveOverlay();
}

async function bootstrap() {
  applyTheme(state.settings.themeMode);
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.register('./sw.js').catch(() => {});
  }

  try {
    const [exercises, programs, foods, recipes, articles] = await Promise.all([
      fetch('./data/exercises.json').then((r) => r.json()),
      fetch('./data/programs.json').then((r) => r.json()),
      fetch('./data/foods_ru.json').then((r) => r.json()),
      fetch('./data/recipes.json').then((r) => r.json()),
      fetch('./data/articles.json').then((r) => r.json())
    ]);
    seed.exercises = exercises;
    seed.programs = programs;
    seed.foods = foods;
    seed.recipes = recipes;
    seed.articles = articles;
  } catch (err) {
    console.error('Ошибка загрузки базы данных:', err);
    toast('Ошибка загрузки локальной базы данных');
  }

  activeWorkout.initFromSavedDraft();
  setInterval(() => {
    if (ui.modal !== 'exercise-detail' || !ui.detailDemoPlaying) return;
    const img0 = document.getElementById('detail-demo-0');
    const img1 = document.getElementById('detail-demo-1');
    if (!img0 || !img1) return;
    ui.detailDemoFrame = ui.detailDemoFrame === 0 ? 1 : 0;
    img0.style.opacity = ui.detailDemoFrame === 0 ? '1' : '0';
    img1.style.opacity = ui.detailDemoFrame === 1 ? '1' : '0';
    const lbl = document.getElementById('detail-demo-phase');
    if (lbl) lbl.textContent = ui.detailDemoFrame === 0 ? 'Исходное положение' : 'Конечное положение';
  }, 1600);
  rerender();
}

// MARK: - Event Delegation

document.addEventListener('click', async (e) => {
  if (activeWorkout.handleDOMEvent(e)) return;

  // Allow opening active workout from mini bar or home recovery banner
  const awOpen = e.target.closest('[data-aw-action="open"]');
  if (awOpen) {
    activeWorkout.isOpen = true;
    rerender();
    return;
  }

  const backdrop = e.target.closest('[data-modal-backdrop]');
  if (backdrop && e.target === backdrop) {
    stopCamera();
    ui.modal = null;
    rerender();
    return;
  }

  const el = e.target.closest('[data-action]');
  if (!el) return;
  const act = el.dataset.action;

  // Onboarding actions
  if (act === 'ob-pick') {
    ui.onboarding[el.dataset.key] = el.dataset.val;
    rerender();
    return;
  }
  if (act === 'ob-pick-num') {
    ui.onboarding[el.dataset.key] = Number(el.dataset.val);
    rerender();
    return;
  }
  if (act === 'ob-toggle-arr') {
    const arr = ui.onboarding[el.dataset.key];
    const val = el.dataset.val;
    const idx = arr.indexOf(val);
    if (idx >= 0) arr.splice(idx, 1);
    else arr.push(val);
    rerender();
    return;
  }
  if (act === 'ob-prev') {
    ui.onboarding.step = Math.max(0, ui.onboarding.step - 1);
    rerender();
    return;
  }
  if (act === 'ob-next') {
    if (ui.onboarding.step === 4) {
      const tempProfile = {
        ...defaultProfile(),
        ...ui.onboarding,
        currentWorkingWeights: ui.onboarding.lifts,
        preferredDays: ui.onboarding.preferredDays.length ? ui.onboarding.preferredDays : ['mon', 'wed', 'fri'],
        availableEquipment: ui.onboarding.availableEquipment.length ? ui.onboarding.availableEquipment : ['bodyweight']
      };
      ui.onboarding.previewProgram = WorkoutProgramGenerator.generate({ profile: tempProfile }, seed.exercises);
    }
    ui.onboarding.step = Math.min(5, ui.onboarding.step + 1);
    rerender();
    return;
  }
  if (act === 'ob-finish') {
    const ob = ui.onboarding;
    state.profile = {
      ...defaultProfile(),
      name: ob.name.trim() || 'Атлет',
      age: Number(ob.age) || 24,
      gender: ob.gender,
      heightCm: Number(ob.heightCm) || 176,
      weightKg: Number(ob.weightKg) || 75,
      experienceLevel: ob.experienceLevel,
      fitnessLevel: ob.fitnessLevel,
      primaryGoal: Number(ob.age) < 18 && ob.primaryGoal === 'bodyRecomposition' ? 'generalFitness' : ob.primaryGoal,
      trainingDaysPerWeek: Number(ob.trainingDaysPerWeek) || 3,
      sessionDurationMinutes: Number(ob.sessionDurationMinutes) || 60,
      preferredDays: ob.preferredDays.length ? ob.preferredDays : ['mon', 'wed', 'fri'],
      availableEquipment: ob.availableEquipment.length ? ob.availableEquipment : ['bodyweight'],
      limitations: ob.limitations,
      currentWorkingWeights: ob.lifts,
      hasCompletedOnboarding: true
    };
    state.bodyMeasurements.push({ date: new Date().toISOString(), weightKg: state.profile.weightKg, waistCm: null });
    if (ob.previewProgram) {
      state.customPrograms.unshift(ob.previewProgram);
      state.activeProgramId = ob.previewProgram.id;
    }
    save();
    rerender();
    return;
  }

  // Navigation & Modals
  if (act === 'switch-tab') { ui.tab = el.dataset.tab; rerender(); return; }
  if (act === 'hide-install-banner') { state.settings.hideInstallBanner = true; save(); rerender(); return; }
  if (act === 'open-modal') {
    ui.modal = el.dataset.modal;
    ui.offResults = [];
    rerender();
    return;
  }
  if (act === 'close-modal') {
    stopCamera();
    ui.modal = null;
    rerender();
    return;
  }
  if (act === 'set-ui') { ui[el.dataset.key] = el.dataset.key === 'progDetailDayIdx' ? Number(el.dataset.val) : el.dataset.val; rerender(); return; }
  if (act === 'toggle-ui') { ui[el.dataset.key] = !ui[el.dataset.key]; rerender(); return; }
  if (act === 'set-map-side') { ui.mapSide = el.dataset.side; rerender(); return; }
  if (act === 'select-muscle') { ui.selectedMuscle = ui.selectedMuscle === el.dataset.muscle ? null : el.dataset.muscle; rerender(); return; }
  if (act === 'explore-muscle') { const m = el.dataset.muscle; ui.exMuscle = ui.exMuscle === m ? '' : m; rerender(); return; }

  // Workouts & Programs
  if (act === 'start-free') { activeWorkout.startQuickFree(); return; }
  if (act === 'start-day') {
    const allPrograms = [...state.customPrograms, ...seed.programs];
    const prog = allPrograms.find((p) => p.id === el.dataset.prog);
    const day = prog?.days[Number(el.dataset.day)];
    if (prog && day) {
      ui.modal = null;
      activeWorkout.startFromDay(prog, day);
    }
    return;
  }
  if (act === 'add-ex-to-workout') {
    const allEx = [...seed.exercises, ...state.customExercises];
    const ex = allEx.find((x) => x.id === el.dataset.id);
    if (ex) {
      ui.modal = null;
      activeWorkout.addExerciseFromCatalog(ex);
      activeWorkout.isOpen = true;
      rerender();
    }
    return;
  }
  if (act === 'open-ex-detail') { ui.detailId = el.dataset.id; ui.detailDemoFrame = 0; ui.detailDemoPlaying = true; ui.modal = 'exercise-detail'; rerender(); return; }
  if (act === 'toggle-detail-demo') { ui.detailDemoPlaying = !ui.detailDemoPlaying; rerender(); return; }
  if (act === 'step-detail-demo') { ui.detailDemoPlaying = false; ui.detailDemoFrame = ui.detailDemoFrame === 0 ? 1 : 0; rerender(); return; }
  if (act === 'toggle-fav-ex') {
    const id = el.dataset.id;
    const idx = state.favoriteExerciseIds.indexOf(id);
    if (idx >= 0) state.favoriteExerciseIds.splice(idx, 1);
    else state.favoriteExerciseIds.push(id);
    save();
    rerender();
    return;
  }
  if (act === 'save-custom-ex') {
    const name = document.getElementById('ce-name')?.value.trim();
    if (!name) { toast('Введите название упражнения'); return; }
    const equip = document.getElementById('ce-equip').value;
    state.customExercises.unshift({
      id: uid('cex'),
      name,
      primaryMuscle: document.getElementById('ce-muscle').value,
      secondaryMuscles: [],
      equipment: equip,
      movementPattern: 'horizontalPush',
      difficulty: 'beginner',
      isCompound: true,
      minWeightIncrementKg: equip === 'dumbbell' ? 2 : 2.5,
      jointStressTags: [],
      techniqueSteps: [document.getElementById('ce-tech')?.value.trim() || 'Выполняйте упражнение под контролем в комфортной амплитуде.'],
      commonMistakes: ['Резкие рывки и потеря контроля.'],
      safetyNotes: '',
      alternativeIds: []
    });
    save();
    toast('Упражнение создано');
    ui.modal = 'exercises';
    rerender();
    return;
  }

  if (act === 'open-program') { ui.detailId = el.dataset.id; ui.progDetailDayIdx = 0; ui.modal = 'program-detail'; rerender(); return; }
  if (act === 'activate-program') { state.activeProgramId = el.dataset.id; save(); toast('Программа активирована'); rerender(); return; }
  if (act === 'shift-cycle-week') {
    const allPrograms = [...state.customPrograms, ...seed.programs];
    const prog = allPrograms.find((p) => p.id === el.dataset.id);
    if (prog) {
      const cur = state.cycleWeeksByProgram[prog.id] || 1;
      state.cycleWeeksByProgram[prog.id] = Math.min(prog.durationWeeks, Math.max(1, cur + Number(el.dataset.delta)));
      save();
      rerender();
    }
    return;
  }
  if (act === 'export-program') {
    const allPrograms = [...state.customPrograms, ...seed.programs];
    const prog = allPrograms.find((p) => p.id === el.dataset.id);
    if (prog) downloadTextFile(`${prog.name}.json`, JSON.stringify(prog, null, 2));
    return;
  }
  if (act === 'clone-edit-program') {
    const allPrograms = [...state.customPrograms, ...seed.programs];
    const prog = allPrograms.find((p) => p.id === el.dataset.id);
    if (!prog) return;
    const allEx = [...seed.exercises, ...state.customExercises];
    const exById = Object.fromEntries(allEx.map((e) => [e.id, e]));
    const isEditable = state.customPrograms.some((c) => c.id === prog.id);
    ui.builder = {
      id: isEditable ? prog.id : null,
      name: isEditable ? prog.name : `${prog.name} (Копия)`,
      durationWeeks: prog.durationWeeks,
      goal: prog.goal,
      days: JSON.parse(JSON.stringify(prog.days)).map((d) => ({
        ...d,
        exercises: d.exercises.map((ex) => ({ ...ex, exerciseName: exById[ex.exerciseId]?.name || ex.exerciseName || ex.exerciseId }))
      }))
    };
    ui.modal = 'builder';
    rerender();
    return;
  }
  if (act === 'open-builder') {
    ui.builder = {
      id: null,
      name: 'Моя программа',
      durationWeeks: 8,
      goal: state.profile.primaryGoal || 'hypertrophy',
      days: [{ name: 'Тренировочный день 1', exercises: [] }]
    };
    ui.modal = 'builder';
    rerender();
    return;
  }
  if (act === 'b-add-day') { ui.builder.days.push({ name: `День ${ui.builder.days.length + 1}`, exercises: [] }); rerender(); return; }
  if (act === 'b-dup-day') {
    const idx = Number(el.dataset.day);
    const copy = JSON.parse(JSON.stringify(ui.builder.days[idx]));
    copy.name = `${copy.name} (Копия)`;
    ui.builder.days.splice(idx + 1, 0, copy);
    rerender();
    return;
  }
  if (act === 'b-del-day') { ui.builder.days.splice(Number(el.dataset.day), 1); rerender(); return; }
  if (act === 'b-move-ex') {
    const d = ui.builder.days[Number(el.dataset.day)];
    const i = Number(el.dataset.ex);
    const t = i + Number(el.dataset.dir);
    if (t >= 0 && t < d.exercises.length) { [d.exercises[i], d.exercises[t]] = [d.exercises[t], d.exercises[i]]; }
    rerender();
    return;
  }
  if (act === 'b-del-ex') { ui.builder.days[Number(el.dataset.day)].exercises.splice(Number(el.dataset.ex), 1); rerender(); return; }
  if (act === 'b-pick-ex') { ui.builderTargetDay = Number(el.dataset.day); ui.exSearch = ''; ui.modal = 'builder-pick-ex'; rerender(); return; }
  if (act === 'b-add-picked-ex') {
    const allEx = [...seed.exercises, ...state.customExercises];
    const picked = allEx.find((x) => x.id === el.dataset.id);
    if (picked && ui.builder) {
      ui.builder.days[ui.builderTargetDay].exercises.push({
        exerciseId: picked.id,
        exerciseName: picked.name,
        primaryMuscle: picked.primaryMuscle,
        equipment: picked.equipment,
        warmupSets: picked.isCompound ? 1 : 0,
        workingSets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: picked.isCompound ? 120 : 60,
        targetRIR: 2
      });
      ui.modal = 'builder';
      rerender();
    }
    return;
  }
  if (act === 'b-save') {
    const b = ui.builder;
    if (!b || !b.name.trim()) { toast('Укажите название'); return; }
    const obj = {
      id: b.id || uid('cprog'),
      name: b.name.trim(),
      description: `Пользовательская программа (${b.days.length} дн/нед).`,
      rationale: '',
      difficulty: state.profile.experienceLevel,
      goal: b.goal,
      splitType: 'custom',
      periodizationType: 'linear',
      durationWeeks: Number(b.durationWeeks) || 8,
      daysPerWeek: b.days.length,
      requiredEquipment: [],
      progressionPrinciple: 'Двойная прогрессия',
      adultOnly: false,
      sourceType: 'custom',
      days: b.days
    };
    const existingIdx = state.customPrograms.findIndex((c) => c.id === obj.id);
    if (existingIdx >= 0) state.customPrograms[existingIdx] = obj;
    else state.customPrograms.unshift(obj);
    state.activeProgramId = obj.id;
    save();
    toast('Программа сохранена и активирована');
    ui.modal = null;
    rerender();
    return;
  }

  // Autogen
  if (act === 'run-autogen') {
    ui.autogen.preview = WorkoutProgramGenerator.generate(
      {
        profile: state.profile,
        preferredSplit: ui.autogen.split,
        daysOverride: Number(ui.autogen.days),
        goalOverride: ui.autogen.goal,
        durationWeeks: Number(ui.autogen.weeks)
      },
      [...seed.exercises, ...state.customExercises]
    );
    rerender();
    return;
  }
  if (act === 'save-autogen' && ui.autogen.preview) {
    state.customPrograms.unshift(ui.autogen.preview);
    state.activeProgramId = ui.autogen.preview.id;
    ui.autogen.preview = null;
    save();
    toast('Персональная программа активирована');
    ui.modal = null;
    rerender();
    return;
  }

  // History & Calendar
  if (act === 'shift-cal') {
    let m = ui.calMonth + Number(el.dataset.delta);
    let y = ui.calYear;
    if (m < 0) { m = 11; y--; } else if (m > 11) { m = 0; y++; }
    ui.calMonth = m; ui.calYear = y;
    rerender();
    return;
  }
  if (act === 'pick-cal-date') {
    ui.selectedCalDate = ui.selectedCalDate === el.dataset.date ? null : el.dataset.date;
    rerender();
    return;
  }
  if (act === 'clear-cal-date') { ui.selectedCalDate = null; rerender(); return; }
  if (act === 'open-session') { ui.detailId = el.dataset.id; ui.modal = 'session-detail'; rerender(); return; }
  if (act === 'del-session') {
    state.sessions = state.sessions.filter((s) => s.id !== el.dataset.id);
    save();
    toast('Запись удалена');
    ui.modal = 'history';
    rerender();
    return;
  }

  // Nutrition & Diary
  if (act === 'add-water') {
    const k = ui.diaryDateKey;
    state.waterByDay[k] = Math.max(0, (state.waterByDay[k] || 0) + Number(el.dataset.delta));
    save();
    rerender();
    return;
  }
  if (act === 'open-add-food') {
    ui.foodSlot = el.dataset.slot;
    ui.foodSearch = '';
    ui.offResults = [];
    ui.modal = 'add-food';
    rerender();
    return;
  }
  if (act === 'copy-yesterday-meal') {
    const d = new Date(ui.diaryDateKey + 'T12:00:00');
    d.setDate(d.getDate() - 1);
    const prevKey = dayKeyForDate(d);
    const prev = state.nutritionEntries.filter((n) => n.dateDayKey === prevKey && n.mealSlot === el.dataset.slot);
    if (!prev.length) { toast('Вчера в этом приёме пищи не было записей'); return; }
    for (const item of prev) {
      state.nutritionEntries.push({ ...item, id: uid('ne'), dateDayKey: ui.diaryDateKey, loggedAt: new Date().toISOString() });
    }
    save();
    toast(`Скопировано позиций: ${prev.length}`);
    rerender();
    return;
  }
  if (act === 'del-food-entry') {
    state.nutritionEntries = state.nutritionEntries.filter((n) => n.id !== el.dataset.id);
    save();
    rerender();
    return;
  }
  if (act === 'open-food-portion') {
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const food = allFoods.find((f) => f.id === el.dataset.id);
    ui.detailId = el.dataset.id;
    ui.foodGrams = food?.defaultServingGrams || 100;
    ui.modal = 'food-portion';
    rerender();
    return;
  }
  if (act === 'set-food-grams') { ui.foodGrams = Number(el.dataset.val) || 100; rerender(); return; }
  if (act === 'toggle-fav-food') {
    const id = el.dataset.id;
    const idx = state.favoriteFoodIds.indexOf(id);
    if (idx >= 0) state.favoriteFoodIds.splice(idx, 1);
    else state.favoriteFoodIds.push(id);
    save();
    rerender();
    return;
  }
  if (act === 'confirm-add-food') {
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const food = allFoods.find((f) => f.id === el.dataset.id);
    if (!food) return;
    const g = Number(document.getElementById('fp-grams')?.value || ui.foodGrams) || 100;
    const m = NutritionCalculator.macrosForGrams(food, g);
    state.nutritionEntries.push({
      id: uid('ne'),
      dateDayKey: ui.diaryDateKey,
      loggedAt: new Date().toISOString(),
      mealSlot: ui.foodSlot,
      itemName: food.name,
      foodId: food.id,
      grams: g,
      ...m
    });
    save();
    toast('Продукт добавлен в дневник');
    ui.modal = null;
    rerender();
    return;
  }
  if (act === 'save-custom-food') {
    const name = document.getElementById('cf-name')?.value.trim();
    if (!name) { toast('Укажите название'); return; }
    const food = {
      id: uid('cfood'),
      name,
      category: 'Мои продукты',
      kcalPer100g: Number(document.getElementById('cf-kcal')?.value) || 0,
      proteinPer100g: Number(document.getElementById('cf-p')?.value) || 0,
      fatPer100g: Number(document.getElementById('cf-f')?.value) || 0,
      carbsPer100g: Number(document.getElementById('cf-c')?.value) || 0,
      fiberPer100g: 0,
      defaultServingGrams: 100,
      defaultServingName: '100 г',
      allergens: [],
      isCustom: true
    };
    state.customFoods.unshift(food);
    save();
    ui.detailId = food.id;
    ui.foodGrams = 100;
    ui.modal = 'food-portion';
    rerender();
    return;
  }
  if (act === 'search-off') {
    if (!ui.foodSearch.trim()) { toast('Введите название для поиска'); return; }
    toast('Поиск в Open Food Facts…');
    try {
      ui.offResults = await OpenFoodFactsClient.search(ui.foodSearch);
      if (!ui.offResults.length) toast('Ничего не найдено');
      rerender();
    } catch (err) {
      toast(err.message);
    }
    return;
  }
  if (act === 'pick-off-food') {
    const item = ui.offResults.find((r) => r.id === el.dataset.id);
    if (item) {
      if (!state.cachedRemoteFoods.some((c) => c.id === item.id)) {
        state.cachedRemoteFoods.unshift(item);
        save();
      }
      ui.detailId = item.id;
      ui.foodGrams = 100;
      ui.modal = 'food-portion';
      rerender();
    }
    return;
  }
  if (act === 'lookup-manual-barcode') {
    const code = document.getElementById('manual-barcode')?.value.trim();
    if (!code) { toast('Введите цифры штрихкода'); return; }
    try {
      const prod = await OpenFoodFactsClient.fetchByBarcode(code);
      if (!state.cachedRemoteFoods.some((c) => c.id === prod.id)) {
        state.cachedRemoteFoods.unshift(prod);
        save();
      }
      stopCamera();
      ui.detailId = prod.id;
      ui.foodGrams = 100;
      ui.modal = 'food-portion';
      rerender();
    } catch (err) {
      toast(err.message);
    }
    return;
  }
  if (act === 'start-camera-scan') {
    const video = document.getElementById('barcode-video');
    const status = document.getElementById('barcode-status');
    try {
      cameraStream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' } });
      if (video) video.srcObject = cameraStream;
      if ('BarcodeDetector' in window) {
        const detector = new window.BarcodeDetector({ formats: ['ean_13', 'ean_8', 'upc_e', 'code_128'] });
        if (status) status.textContent = 'Наведите камеру на штрихкод…';
        const scanTick = async () => {
          if (!cameraStream || !video) return;
          try {
            const codes = await detector.detect(video);
            if (codes.length && codes[0].rawValue) {
              stopCamera();
              const inp = document.getElementById('manual-barcode');
              if (inp) inp.value = codes[0].rawValue;
              toast(`Распознан код: ${codes[0].rawValue}`);
              return;
            }
          } catch {}
          if (cameraStream) requestAnimationFrame(scanTick);
        };
        requestAnimationFrame(scanTick);
      } else if (status) {
        status.textContent = 'Камера включена, но авто-распознавание штрихкода в этом браузере недоступно — введите цифры ниже.';
      }
    } catch {
      if (status) status.textContent = 'Не удалось получить доступ к камере — введите штрихкод вручную.';
    }
    return;
  }

  // Recipes
  if (act === 'open-recipe-detail') { ui.detailId = el.dataset.id; ui.recipeServings = 1; ui.modal = 'recipe-detail'; rerender(); return; }
  if (act === 'shift-rec-servings') { ui.recipeServings = Math.max(0.5, Math.min(6, (ui.recipeServings || 1) + Number(el.dataset.delta))); rerender(); return; }
  if (act === 'toggle-fav-recipe') {
    const id = el.dataset.id;
    const idx = state.favoriteRecipeIds.indexOf(id);
    if (idx >= 0) state.favoriteRecipeIds.splice(idx, 1);
    else state.favoriteRecipeIds.push(id);
    save();
    rerender();
    return;
  }
  if (act === 'log-recipe-diary') {
    const r = seed.recipes.find((x) => x.id === el.dataset.id);
    if (!r) return;
    const s = ui.recipeServings || 1;
    const slot = document.getElementById('rec-diary-slot')?.value || 'lunch';
    const factor = s / Math.max(1, r.servings);
    state.nutritionEntries.push({
      id: uid('ne'),
      dateDayKey: ui.diaryDateKey,
      loggedAt: new Date().toISOString(),
      mealSlot: slot,
      itemName: r.name,
      recipeId: r.id,
      grams: Math.round(r.ingredients.reduce((a, i) => a + i.grams * factor, 0)),
      kcal: Math.round(r.kcalPerServing * s * 10) / 10,
      protein: Math.round(r.proteinPerServing * s * 10) / 10,
      fat: Math.round(r.fatPerServing * s * 10) / 10,
      carbs: Math.round(r.carbsPerServing * s * 10) / 10,
      fiber: Math.round(r.fiberPerServing * s * 10) / 10
    });
    save();
    toast('Рецепт добавлен в дневник');
    ui.modal = null;
    rerender();
    return;
  }

  // Meal Plan & Shopping
  if (act === 'mp-set-mode') { ui.mealPlan.weekly = el.dataset.val === '1'; rerender(); return; }
  if (act === 'generate-mealplan') {
    const leftText = document.getElementById('mp-leftovers')?.value || '';
    ui.mealPlan.leftovers = leftText;
    const prefs = leftText.split(',').map((s) => s.trim()).filter(Boolean);
    const favSet = new Set(state.favoriteRecipeIds);
    ui.mealPlan.days = ui.mealPlan.weekly
      ? MealPlanGenerator.generateWeek({ profile: state.profile, recipes: seed.recipes, preferredIngredients: prefs, favoriteIds: favSet })
      : [MealPlanGenerator.generateDay({ profile: state.profile, recipes: seed.recipes, preferredIngredients: prefs, favoriteIds: favSet })];
    rerender();
    return;
  }
  if (act === 'mp-swap') {
    const dIdx = Number(el.dataset.day);
    const eIdx = Number(el.dataset.entry);
    const cur = ui.mealPlan.days[dIdx]?.entries[eIdx];
    if (!cur) return;
    const pool = MealPlanGenerator.filterRecipes(seed.recipes, state.profile, 60);
    const candidates = (pool.length ? pool : seed.recipes).filter((r) => r.id !== cur.recipeId && r.categories.includes(cur.slot));
    const pickPool = candidates.length ? candidates : seed.recipes.filter((r) => r.id !== cur.recipeId);
    const next = pickPool[Math.floor(Math.random() * pickPool.length)];
    if (!next) return;
    const s = Number(state.profile.age) < 18 ? 1 : cur.servings;
    ui.mealPlan.days[dIdx].entries[eIdx] = {
      ...cur,
      recipeId: next.id,
      title: next.name,
      servings: s,
      kcal: Math.round(next.kcalPerServing * s),
      protein: Math.round(next.proteinPerServing * s * 10) / 10,
      fat: Math.round(next.fatPerServing * s * 10) / 10,
      carbs: Math.round(next.carbsPerServing * s * 10) / 10,
      ingredients: next.ingredients.map((i) => ({ ...i, grams: Math.round((i.grams / Math.max(1, next.servings)) * s) }))
    };
    rerender();
    return;
  }
  if (act === 'save-mealplan') {
    state.savedMealPlans.unshift({ id: uid('plan'), createdAt: new Date().toISOString(), days: ui.mealPlan.days });
    save();
    toast('Рацион сохранён');
    return;
  }
  if (act === 'mp-to-shopping') {
    const agg = MealPlanGenerator.aggregateShoppingList(ui.mealPlan.days);
    for (const item of agg) {
      const existing = state.shoppingList.find((s) => s.name === item.name && !s.isChecked);
      if (existing) existing.grams += item.grams;
      else state.shoppingList.push(item);
    }
    save();
    toast(`Список покупок обновлён (${agg.length} поз.)`);
    return;
  }
  if (act === 'shop-add') {
    const name = document.getElementById('shop-new-name')?.value.trim();
    if (!name) return;
    state.shoppingList.push({ id: uid('shop'), name, grams: 0, isChecked: false });
    save();
    rerender();
    return;
  }
  if (act === 'shop-toggle') {
    const item = state.shoppingList.find((s) => s.id === el.dataset.id);
    if (item) { item.isChecked = !item.isChecked; save(); rerender(); }
    return;
  }
  if (act === 'shop-clear-done') {
    state.shoppingList = state.shoppingList.filter((s) => !s.isChecked);
    save();
    rerender();
    return;
  }

  // Weight, Knowledge, AI, Profile, Settings
  if (act === 'save-weight') {
    const w = Number(document.getElementById('wm-weight')?.value);
    const waist = document.getElementById('wm-waist')?.value;
    if (!w || w < 25) return;
    state.bodyMeasurements.push({ date: new Date().toISOString(), weightKg: w, waistCm: waist ? Number(waist) : null });
    state.profile.weightKg = w;
    save();
    toast('Замер сохранён');
    ui.modal = null;
    rerender();
    return;
  }
  if (act === 'open-article') { ui.detailId = el.dataset.id; ui.modal = 'article-detail'; rerender(); return; }
  if (act === 'toggle-ai-consent') { state.settings.shareTrainingDataWithAI = !state.settings.shareTrainingDataWithAI; save(); rerender(); return; }
  if (act === 'ai-quick') { await sendAIChat(el.dataset.q); return; }
  if (act === 'ai-send') {
    const inp = document.getElementById('ai-input');
    const txt = inp?.value.trim();
    if (txt) { inp.value = ''; await sendAIChat(txt); }
    return;
  }
  if (act === 'save-profile') {
    const age = Number(document.getElementById('ep-age')?.value) || 24;
    let goal = document.getElementById('ep-goal')?.value || 'generalFitness';
    if (age < 18 && goal === 'bodyRecomposition') goal = 'generalFitness';
    state.profile.name = document.getElementById('ep-name')?.value.trim() || 'Атлет';
    state.profile.age = age;
    state.profile.heightCm = Number(document.getElementById('ep-height')?.value) || 175;
    state.profile.weightKg = Number(document.getElementById('ep-weight')?.value) || 75;
    state.profile.experienceLevel = document.getElementById('ep-exp')?.value || 'beginner';
    state.profile.primaryGoal = goal;
    state.profile.trainingDaysPerWeek = Math.min(6, Math.max(2, Number(document.getElementById('ep-days')?.value) || 3));
    state.profile.budgetTier = document.getElementById('ep-budget')?.value || 'standard';
    save();
    toast('Профиль обновлён');
    ui.modal = null;
    rerender();
    return;
  }
  if (act === 'toggle-setting') {
    const k = el.dataset.key;
    state.settings[k] = !state.settings[k];
    save();
    rerender();
    return;
  }
  if (act === 'save-ai-url') {
    state.settings.aiBackendURL = document.getElementById('set-ai-url')?.value.trim() || '';
    save();
    toast('Адрес сохранён');
    return;
  }
  if (act === 'export-backup') {
    downloadTextFile(`Atlet-Backup-${dayKeyForDate()}.json`, exportFullBackupJSON(state));
    toast('Резервная копия выгружена');
    return;
  }
  if (act === 'reset-all-data') {
    if (confirm('Удалить всю историю тренировок, дневник питания, профиль и созданные программы?')) {
      state = defaultUserState();
      save();
      ui.modal = null;
      ui.onboarding.step = 0;
      rerender();
    }
    return;
  }
});

document.addEventListener('change', async (e) => {
  const el = e.target;
  if (el.dataset.action === 'set-diary-date') { ui.diaryDateKey = el.value || dayKeyForDate(); rerender(); return; }
  if (el.dataset.action === 'select-analytics-ex') { ui.analyticsExerciseId = el.value; rerender(); return; }
  if (el.dataset.action === 'set-theme') { state.settings.themeMode = el.value; save(); rerender(); return; }
  if (el.dataset.action === 'set-prog-mode') { state.settings.progressionMode = el.value; save(); rerender(); return; }
  if (el.dataset.agField) { ui.autogen[el.dataset.agField] = el.value; return; }
  if (el.dataset.bField && ui.builder) { ui.builder[el.dataset.bField] = el.value; return; }
  if (el.dataset.obField) { ui.onboarding[el.dataset.obField] = el.dataset.obField === 'age' || el.dataset.obField === 'heightCm' || el.dataset.obField === 'weightKg' ? Number(el.value) : el.value; if (el.dataset.obField === 'age') rerender(); return; }

  if (el.dataset.action === 'import-backup-file' && el.files?.[0]) {
    try {
      const txt = await el.files[0].text();
      state = importFullBackupJSON(txt);
      save();
      toast('Данные успешно восстановлены');
      ui.modal = null;
      rerender();
    } catch (err) {
      toast(err.message || 'Ошибка чтения файла');
    }
    return;
  }
  if (el.dataset.action === 'import-program-file' && el.files?.[0]) {
    try {
      const parsed = JSON.parse(await el.files[0].text());
      if (!parsed?.name || !Array.isArray(parsed.days)) throw new Error();
      const prog = { ...parsed, id: uid('imp_prog'), sourceType: 'custom' };
      state.customPrograms.unshift(prog);
      state.activeProgramId = prog.id;
      save();
      toast(`Импортирована программа «${prog.name}»`);
      rerender();
    } catch {
      toast('Некорректный JSON файл программы');
    }
    return;
  }
});

document.addEventListener('input', (e) => {
  if (activeWorkout.handleDOMEvent(e)) return;
  const el = e.target;

  if (el.dataset.obField) {
    const k = el.dataset.obField;
    ui.onboarding[k] = (k === 'age' || k === 'heightCm' || k === 'weightKg') ? Number(el.value) : el.value;
    return;
  }
  if (el.dataset.obLift) {
    const val = Number(el.value);
    if (val > 0) ui.onboarding.lifts[el.dataset.obLift] = val;
    else delete ui.onboarding.lifts[el.dataset.obLift];
    return;
  }
  if (el.dataset.bField && ui.builder) { ui.builder[el.dataset.bField] = el.value; return; }
  if (el.dataset.bDayname !== undefined && ui.builder) { ui.builder.days[Number(el.dataset.bDayname)].name = el.value; return; }
  if (el.dataset.bEx && ui.builder) {
    const [dIdx, eIdx, key] = el.dataset.bEx.split(':');
    ui.builder.days[Number(dIdx)].exercises[Number(eIdx)][key] = Number(el.value) || 1;
    return;
  }

  if (el.dataset.uiInput) {
    const key = el.dataset.uiInput;
    ui[key] = key === 'foodGrams' ? Number(el.value) : el.value;
    const caret = el.selectionStart;
    rerender();
    const restored = document.querySelector(`[data-ui-input="${key}"]`);
    if (restored && typeof restored.focus === 'function') {
      restored.focus();
      if (typeof caret === 'number' && restored.type !== 'number') {
        try { restored.setSelectionRange(caret, caret); } catch {}
      }
    }
  }
});

async function sendAIChat(text) {
  state.aiMessages.push({ isUser: true, text });
  let reply = null;

  const endpoint = (state.settings.aiBackendURL || '').trim();
  if (endpoint.toLowerCase().startsWith('https://')) {
    try {
      const res = await fetch(endpoint, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          message: text,
          userContext: state.settings.shareTrainingDataWithAI
            ? `Тренировок: ${state.sessions.length}, цель: ${state.profile.primaryGoal}`
            : null
        })
      });
      if (res.ok) {
        const json = await res.json();
        reply = json.reply || json.answer || null;
      }
    } catch {}
  }

  if (!reply) {
    const allPrograms = [...state.customPrograms, ...seed.programs];
    const activeProgram = allPrograms.find((p) => p.id === state.activeProgramId) || null;
    reply = LocalFitnessAdvisor.respond(text, {
      profile: state.profile,
      activeProgram,
      sessions: state.sessions,
      exercises: [...seed.exercises, ...state.customExercises],
      recipes: seed.recipes,
      allowPersonalData: state.settings.shareTrainingDataWithAI
    });
  }

  state.aiMessages.push({ isUser: false, text: reply });
  save();
  rerender();
  const chat = document.getElementById('ai-chat-list');
  if (chat?.lastElementChild) chat.lastElementChild.scrollIntoView({ behavior: 'smooth' });
}

bootstrap();
