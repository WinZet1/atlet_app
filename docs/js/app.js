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
  debouncedSaveUserState,
  defaultProfile,
  defaultUserState,
  exportFullBackupJSON,
  flushPendingSave,
  importFullBackupJSON,
  loadUserState,
  saveUserState,
  shareOrDownloadBackupFile
} from './storage.js';
import {
  createProfileAccount,
  createSnapshot,
  decodeProfileTransferCode,
  deleteProfileAccount,
  encodeProfileTransferCode,
  eraseAllProfilesData,
  getProtectionStatus,
  hydrateAndRecoverActiveProfile,
  listProfiles,
  listSnapshots,
  pullProfileFromCloud,
  pushProfileToCloud,
  restoreSnapshot,
  switchProfileAccount,
  updateActiveProfileAuth
} from './profileStore.js';
import {
  getMainHeaderMeta,
  renderActiveModal,
  renderMainApp,
  renderMainTabContent,
  renderOnboarding
} from './views.js';
import {
  FoodVisionClient,
  LocalTextMealParser,
  PantryRecipeMatcher,
  SmartRecipeAdvisor,
  VerifiedNutritionResolver,
  buildExtraIngredientFromHint,
  calculateWithUncertainty,
  compressImageFile,
  parseStepTimerMinutes,
  reconcileWeightsToTotal
} from './foodVision.js';
import {
  analyzeFoodPhotoLocal,
  clearAllCachedVisionModels,
  getEngineStatus,
  preloadVisionModels,
  resolveTaxonomySwap,
  runOfflineLabelOCR
} from './localVisionEngine.js';
import {
  clearPersonalMemory,
  deletePersonalMeal,
  getAllPersonalMeals,
  saveConfirmedMealEmbedding
} from './visionStorage.js';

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
  exLimit: 36,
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
  recFridge: '',
  recOnlyFav: false,
  recSafe: true,
  recMaxTime: '',
  recLimit: 36,
  recipeServings: 1,
  usdaResults: [],
  aiHealth: null,
  vision: {
    imageDataUrl: '',
    base64: '',
    mimeType: 'image/jpeg',
    sideImageDataUrl: '',
    sideBase64: '',
    side2ImageDataUrl: '',
    side2Base64: '',
    totalGrams: 300,
    cookingMethod: 'unknown',
    notes: '',
    mealSlot: 'lunch',
    loading: false,
    error: '',
    dishName: '',
    confidence: 0,
    modelsAgree: true,
    needsConfirmation: false,
    uncertaintyReason: '',
    dualCandidates: [],
    isBlurry: false,
    unreadableReason: '',
    quality: null,
    segments: [],
    selectedSegIdx: 0,
    fullEmbedding: null,
    engineStatus: null,
    downloadProgress: 0,
    usedBackend: '',
    latencyMs: 0,
    lowConfidenceCloudHint: false,
    isPackagedDetected: false,
    alternatives: [],
    clarifyingQuestions: [],
    ingredients: []
  },
  labelOcr: {
    imageDataUrl: '',
    base64: '',
    mimeType: 'image/jpeg',
    loading: false,
    ocrPct: 0,
    error: '',
    name: '',
    brand: '',
    kcal: 0,
    protein: 0,
    fat: 0,
    carbs: 0,
    fiber: 0,
    servingGrams: 100
  },
  textMeal: {
    text: '',
    loading: false,
    error: ''
  },
  customRecipeDraft: null,
  kbSearch: '',
  calYear: now.getFullYear(),
  calMonth: now.getMonth(),
  selectedCalDate: null,
  analyticsExerciseId: '',
  mealPlan: { weekly: false, leftovers: '', days: [] },
  cooking: { recipeId: null, stepIdx: 0, servings: 1, timerTotalSec: 0, timerLeftSec: 0, timerRunning: false },
  advisorHistory: [],
  personalMeals: [],
  protectionStatus: null,
  profilesList: null,
  profileSnapshots: [],
  pinPromptProfileId: null,
  pinError: '',
  editProfileColor: '',
  syncModal: { generatedCode: '', serverUrl: '', username: '', password: '' },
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
    creatingAdditional: false,
    name: '',
    username: '',
    pin: '',
    avatarColor: '#FF4528',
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
let cookTimerInterval = null;
let prevTab = null;

function clearCookingTimer() {
  if (cookTimerInterval) {
    clearInterval(cookTimerInterval);
    cookTimerInterval = null;
  }
  if (ui?.cooking) ui.cooking.timerRunning = false;
}

function playCookDoneChime() {
  try { navigator.vibrate?.([120, 80, 120]); } catch {}
  try {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (AudioCtx) {
      const ctx = new AudioCtx();
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.value = 880;
      gain.gain.value = 0.08;
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start();
      setTimeout(() => { osc.stop(); ctx.close().catch(() => {}); }, 280);
    }
  } catch {}
}

function startCookingTimerInterval() {
  clearCookingTimer();
  ui.cooking.timerRunning = true;
  cookTimerInterval = setInterval(() => {
    if (!ui.cooking.timerRunning || ui.modal !== 'cooking-mode') {
      clearCookingTimer();
      return;
    }
    ui.cooking.timerLeftSec = Math.max(0, (ui.cooking.timerLeftSec || 0) - 1);
    if (ui.cooking.timerLeftSec <= 0) {
      clearCookingTimer();
      playCookDoneChime();
      toast('Таймер шага завершён!');
    }
    if (ui.modal === 'cooking-mode') rerender({ scope: 'modal' });
  }, 1000);
}

function recordRecentCooked(recipeId) {
  if (!recipeId) return;
  const list = (state.recentCookedRecipes || []).filter((x) => x.recipeId !== recipeId);
  list.unshift({ recipeId, cookedAt: new Date().toISOString() });
  state.recentCookedRecipes = list.slice(0, 12);
}

async function createMiniThumbDataUrl(dataUrl) {
  try {
    const im = await new Promise((resolve, reject) => {
      const i = new Image();
      i.onload = () => resolve(i);
      i.onerror = reject;
      i.src = dataUrl;
    });
    const maxS = 144;
    const sc = Math.min(1, maxS / Math.max(im.width || 1, im.height || 1));
    const c = document.createElement('canvas');
    c.width = Math.max(16, Math.round((im.width || 1) * sc));
    c.height = Math.max(16, Math.round((im.height || 1) * sc));
    c.getContext('2d').drawImage(im, 0, 0, c.width, c.height);
    return c.toDataURL('image/jpeg', 0.65);
  } catch {
    return '';
  }
}
let prevModal = null;
let loadMoreObserver = null;
let searchInputTimer = null;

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

function scheduleSave() {
  debouncedSaveUserState(state, 250);
}

function markLoadedImages(root) {
  if (!root) return;
  root.querySelectorAll('img').forEach((img) => {
    if (img.complete) {
      img.closest('.img-frame')?.classList.add('is-loaded');
    }
  });
}

document.addEventListener(
  'load',
  (e) => {
    const f = e.target?.closest?.('.img-frame');
    if (f) f.classList.add('is-loaded');
  },
  true
);
document.addEventListener(
  'error',
  (e) => {
    const f = e.target?.closest?.('.img-frame');
    if (f) f.classList.add('is-loaded');
  },
  true
);

function attachLoadMoreObserver() {
  if (loadMoreObserver) {
    loadMoreObserver.disconnect();
    loadMoreObserver = null;
  }
  const modalRoot = document.getElementById('modal-root');
  const sentinel = modalRoot?.querySelector('[data-auto-more]');
  const scroller = modalRoot?.querySelector('.sheet-body');
  if (!sentinel || !scroller || typeof IntersectionObserver !== 'function') return;

  loadMoreObserver = new IntersectionObserver(
    (entries) => {
      if (!entries.some((e) => e.isIntersecting)) return;
      const act = sentinel.dataset.autoMore;
      loadMoreObserver?.disconnect();
      loadMoreObserver = null;
      if (act === 'load-more-ex') {
        ui.exLimit = (ui.exLimit || 36) + 48;
        rerender({ scope: 'modal' });
      } else if (act === 'load-more-rec') {
        ui.recLimit = (ui.recLimit || 36) + 48;
        rerender({ scope: 'modal' });
      }
    },
    { root: scroller, rootMargin: '220px' }
  );
  loadMoreObserver.observe(sentinel);
}

const activeWorkout = new ActiveWorkoutController({
  getState: () => state,
  getSeed: () => seed,
  save,
  scheduleSave,
  rerender,
  toast,
  onOverlayRendered: (root) => markLoadedImages(root)
});

function stopCamera() {
  if (cameraStream) {
    cameraStream.getTracks().forEach((t) => t.stop());
    cameraStream = null;
  }
}

function syncHeaderScrolled() {
  const hdr = document.getElementById('top-header');
  if (hdr) hdr.classList.toggle('is-scrolled', window.scrollY > 10);
}

function syncAutogenDefaultsFromProfile() {
  ui.autogen.goal = state.profile.primaryGoal || 'hypertrophy';
  ui.autogen.days = state.profile.trainingDaysPerWeek || 3;
}

async function refreshProfileMeta({ renderScope = null } = {}) {
  try {
    ui.profilesList = listProfiles();
    const activeId = ui.profilesList?.activeProfileId || 'prof_default_1';
    const [prot, snaps] = await Promise.all([
      getProtectionStatus(),
      listSnapshots(activeId)
    ]);
    ui.protectionStatus = prot;
    ui.profileSnapshots = snaps;
    if (renderScope && (ui.tab === 'profile' || ui.modal === 'profiles' || ui.modal === 'profile-sync')) {
      rerender({ scope: renderScope });
    }
  } catch {}
}

function rerender({ scope = 'all' } = {}) {
  applyTheme(state.settings.themeMode);
  const appEl = document.getElementById('app');
  const modalRoot = document.getElementById('modal-root');
  if (!appEl || !modalRoot) return;

  if (!state.profile.hasCompletedOnboarding || ui.onboarding.creatingAdditional) {
    appEl.innerHTML = renderOnboarding(ui, state);
    const modalChanged = ui.modal !== prevModal;
    modalRoot.innerHTML = ui.modal ? renderActiveModal(ui, state, seed, { animateModal: modalChanged }) : '';
    prevTab = null;
    prevModal = ui.modal;
  } else {
    if (scope === 'all' || scope === 'main') {
      const tabChanged = ui.tab !== prevTab;
      const savedWinY = !tabChanged ? window.scrollY : 0;
      const tabBarEl = document.getElementById('tab-bar');
      const mainEl = document.getElementById('main-content');
      if (tabBarEl && mainEl) {
        const meta = getMainHeaderMeta(ui.tab);
        const miniBar = activeWorkout.renderMiniBar();
        const hdrTitle = document.getElementById('top-header-title');
        const hdrActions = document.getElementById('top-header-actions');
        const miniSlot = document.getElementById('mini-bar-slot');
        if (hdrTitle) hdrTitle.textContent = meta.title;
        if (hdrActions) hdrActions.innerHTML = meta.actionHTML;
        tabBarEl.style.setProperty('--tab-idx', String(meta.tabIdx));
        tabBarEl.querySelectorAll('.tab-btn').forEach((btn) => {
          btn.classList.toggle('active', btn.dataset.tab === ui.tab);
        });
        mainEl.className = `main-scroll${miniBar ? ' has-mini-bar' : ''}`;
        if (tabChanged) {
          void mainEl.offsetWidth;
          mainEl.classList.add('anim-enter');
        }
        mainEl.innerHTML = renderMainTabContent(ui, state, seed, activeWorkout);
        if (miniSlot) miniSlot.innerHTML = miniBar;
        markLoadedImages(mainEl);
      } else {
        appEl.innerHTML = renderMainApp(ui, state, seed, activeWorkout, { animateMain: tabChanged });
        markLoadedImages(appEl);
      }
      if (tabChanged) window.scrollTo(0, 0);
      else if (savedWinY > 0) window.scrollTo(0, savedWinY);
      syncHeaderScrolled();
      prevTab = ui.tab;
    }
    if (scope === 'all' || scope === 'modal') {
      const modalChanged = ui.modal !== prevModal;
      const prevBody = !modalChanged ? modalRoot.querySelector('.sheet-body') : null;
      const savedSheetScroll = prevBody ? prevBody.scrollTop : 0;
      modalRoot.innerHTML = renderActiveModal(ui, state, seed, { animateModal: modalChanged });
      markLoadedImages(modalRoot);
      if (!modalChanged && savedSheetScroll > 0) {
        const nextBody = modalRoot.querySelector('.sheet-body');
        if (nextBody) nextBody.scrollTop = savedSheetScroll;
      }
      prevModal = ui.modal;
      attachLoadMoreObserver();
    }
  }
  document.body.classList.toggle('modal-open', Boolean(ui.modal || activeWorkout.isOpen));
  if (scope === 'all') {
    activeWorkout.renderOnlyActiveOverlay();
  }
}

async function bootstrap() {
  applyTheme(state.settings.themeMode);
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.register('./sw.js').catch(() => {});
    navigator.serviceWorker.addEventListener('controllerchange', () => {
      flushPendingSave();
      toast('Приложение обновлено — прогресс сохранён');
    });
  }

  try {
    const rec = await hydrateAndRecoverActiveProfile(state, defaultUserState);
    if (rec.restored && rec.state) {
      state = rec.state;
      syncAutogenDefaultsFromProfile();
      applyTheme(state.settings.themeMode);
      toast('Профиль автоматически восстановлен из локальной защиты');
    }
    if (rec.persistenceGranted && ui.protectionStatus) {
      ui.protectionStatus.persistenceGranted = true;
    }
  } catch {}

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
  refreshProfileMeta();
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
    clearCookingTimer();
    ui.modal = null;
    rerender({ scope: 'modal' });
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
    if (ui.onboarding.step === 0 && ui.onboarding.pin && !/^\d{4}$/.test(ui.onboarding.pin.trim())) {
      toast('PIN-код должен состоять ровно из 4 цифр (или оставьте поле пустым)');
      return;
    }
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
    const baseState = ob.creatingAdditional ? defaultUserState() : state;
    const targetAge = Number(ob.age) || 24;
    const targetGoal = targetAge < 18 && ob.primaryGoal === 'bodyRecomposition' ? 'generalFitness' : ob.primaryGoal;
    const profPayload = {
      ...defaultProfile(),
      name: ob.name.trim() || 'Атлет',
      username: ob.username.trim() || ob.name.trim() || 'atlet',
      avatarColor: ob.avatarColor || '#FF4528',
      age: targetAge,
      gender: ob.gender,
      heightCm: Number(ob.heightCm) || 176,
      weightKg: Number(ob.weightKg) || 75,
      experienceLevel: ob.experienceLevel,
      fitnessLevel: ob.fitnessLevel,
      primaryGoal: targetGoal,
      trainingDaysPerWeek: Number(ob.trainingDaysPerWeek) || 3,
      sessionDurationMinutes: Number(ob.sessionDurationMinutes) || 60,
      preferredDays: ob.preferredDays.length ? ob.preferredDays : ['mon', 'wed', 'fri'],
      availableEquipment: ob.availableEquipment.length ? ob.availableEquipment : ['bodyweight'],
      limitations: ob.limitations,
      currentWorkingWeights: ob.lifts,
      hasCompletedOnboarding: true
    };
    baseState.profile = profPayload;
    baseState.bodyMeasurements.push({ date: new Date().toISOString(), weightKg: profPayload.weightKg, waistCm: null });
    if (ob.previewProgram) {
      baseState.customPrograms.unshift(ob.previewProgram);
      baseState.activeProgramId = ob.previewProgram.id;
    }

    const pinClean = String(ob.pin || '').trim();
    const { state: savedState } = await createProfileAccount({
      displayName: profPayload.name,
      username: profPayload.username,
      pin: pinClean,
      avatarColor: profPayload.avatarColor,
      initialState: baseState,
      defaultStateFn: defaultUserState
    });
    state = savedState;
    ob.creatingAdditional = false;
    ob.pin = '';
    activeWorkout.isOpen = false;
    activeWorkout.initFromSavedDraft();
    syncAutogenDefaultsFromProfile();
    ui.tab = 'home';
    ui.modal = null;
    toast(`Профиль «${state.profile.name}» создан`);
    rerender();
    refreshProfileMeta({ renderScope: 'main' });
    return;
  }

  // Navigation & Modals
  if (act === 'switch-tab') {
    ui.tab = el.dataset.tab;
    rerender({ scope: 'main' });
    if (ui.tab === 'profile') refreshProfileMeta({ renderScope: 'main' });
    return;
  }
  if (act === 'hide-install-banner') { state.settings.hideInstallBanner = true; save(); rerender({ scope: 'main' }); return; }
  if (act === 'open-modal') {
    ui.modal = el.dataset.modal;
    ui.offResults = [];
    ui.exLimit = 36;
    ui.recLimit = 36;
    ui.pinPromptProfileId = null;
    ui.pinError = '';
    if (ui.modal === 'edit-profile') ui.editProfileColor = state.profile.avatarColor || '#FF4528';
    if (ui.modal === 'profiles' || ui.modal === 'profile-sync') {
      ui.profilesList = listProfiles();
    }
    rerender({ scope: 'modal' });
    if (ui.modal === 'settings' || ui.modal === 'food-vision') {
      getEngineStatus().then((st) => { ui.vision.engineStatus = st; if (ui.modal === 'settings' || ui.modal === 'food-vision') rerender({ scope: 'modal' }); }).catch(() => {});
    }
    if (ui.modal === 'personal-memory') {
      getAllPersonalMeals().then((list) => {
        ui.personalMeals = list.slice().sort((a, b) => String(b.updatedAt).localeCompare(String(a.updatedAt)));
        if (ui.modal === 'personal-memory') rerender({ scope: 'modal' });
      }).catch(() => {});
    }
    if (ui.modal === 'profiles' || ui.modal === 'profile-sync' || ui.modal === 'settings') {
      refreshProfileMeta({ renderScope: 'modal' });
    }
    return;
  }
  if (act === 'close-modal') {
    stopCamera();
    clearCookingTimer();
    ui.modal = null;
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'load-more-ex') { ui.exLimit = (ui.exLimit || 36) + 48; rerender({ scope: 'modal' }); return; }
  if (act === 'load-more-rec') { ui.recLimit = (ui.recLimit || 36) + 48; rerender({ scope: 'modal' }); return; }
  if (act === 'set-ui') {
    const k = el.dataset.key;
    ui[k] = k === 'progDetailDayIdx' ? Number(el.dataset.val) : el.dataset.val;
    if (k.startsWith('ex')) ui.exLimit = 36;
    if (k.startsWith('rec')) ui.recLimit = 36;
    rerender({ scope: ui.modal ? 'modal' : 'main' });
    return;
  }
  if (act === 'toggle-ui') {
    const k = el.dataset.key;
    ui[k] = !ui[k];
    if (k.startsWith('ex')) ui.exLimit = 36;
    if (k.startsWith('rec')) ui.recLimit = 36;
    rerender({ scope: ui.modal ? 'modal' : 'main' });
    return;
  }
  if (act === 'set-map-side') { ui.mapSide = el.dataset.side; rerender({ scope: ui.modal ? 'modal' : 'main' }); return; }
  if (act === 'select-muscle') { ui.selectedMuscle = ui.selectedMuscle === el.dataset.muscle ? null : el.dataset.muscle; rerender({ scope: ui.modal ? 'modal' : 'main' }); return; }
  if (act === 'explore-muscle') { const m = el.dataset.muscle; ui.exMuscle = ui.exMuscle === m ? '' : m; ui.exLimit = 36; rerender({ scope: 'modal' }); return; }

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
  if (act === 'open-ex-detail') { ui.detailId = el.dataset.id; ui.detailDemoFrame = 0; ui.detailDemoPlaying = true; ui.modal = 'exercise-detail'; rerender({ scope: 'modal' }); return; }
  if (act === 'toggle-detail-demo') { ui.detailDemoPlaying = !ui.detailDemoPlaying; rerender({ scope: 'modal' }); return; }
  if (act === 'step-detail-demo') { ui.detailDemoPlaying = false; ui.detailDemoFrame = ui.detailDemoFrame === 0 ? 1 : 0; rerender({ scope: 'modal' }); return; }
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

  if (act === 'open-program') { ui.detailId = el.dataset.id; ui.progDetailDayIdx = 0; ui.modal = 'program-detail'; rerender({ scope: 'modal' }); return; }
  if (act === 'activate-program') { state.activeProgramId = el.dataset.id; save(); toast('Программа активирована'); rerender(); return; }
  if (act === 'shift-cycle-week') {
    const allPrograms = [...state.customPrograms, ...seed.programs];
    const prog = allPrograms.find((p) => p.id === el.dataset.id);
    if (prog) {
      const cur = state.cycleWeeksByProgram[prog.id] || 1;
      state.cycleWeeksByProgram[prog.id] = Math.min(prog.durationWeeks, Math.max(1, cur + Number(el.dataset.delta)));
      save();
      rerender({ scope: ui.modal ? 'modal' : 'main' });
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
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'pick-cal-date') {
    ui.selectedCalDate = ui.selectedCalDate === el.dataset.date ? null : el.dataset.date;
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'clear-cal-date') { ui.selectedCalDate = null; rerender({ scope: 'modal' }); return; }
  if (act === 'open-session') { ui.detailId = el.dataset.id; ui.modal = 'session-detail'; rerender({ scope: 'modal' }); return; }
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

  // Recipes, Food Vision, Label OCR, Text Meal & Custom Dishes
  if (act === 'open-food-vision') {
    ui.modal = 'food-vision';
    rerender({ scope: 'modal' });
    getEngineStatus().then((st) => { ui.vision.engineStatus = st; if (ui.modal === 'food-vision') rerender({ scope: 'modal' }); }).catch(() => {});
    return;
  }
  if (act === 'set-vision-mode') {
    state.settings.visionMode = el.dataset.mode || 'offline';
    save();
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'download-vision-models') {
    const mode = state.settings.visionMode || 'offline';
    const includeEnsemble = mode === 'maxAccuracy';
    ui.vision.loading = true;
    ui.vision.downloadProgress = 1;
    ui.vision.error = '';
    rerender({ scope: 'modal' });
    try {
      const st = await preloadVisionModels({
        includeEnsemble,
        onProgress: ({ pct }) => {
          ui.vision.downloadProgress = Math.max(1, pct);
          if (ui.modal === 'food-vision') rerender({ scope: 'modal' });
        }
      });
      ui.vision.engineStatus = st;
      toast('Офлайн-модели загружены и готовы к работе без интернета');
    } catch (err) {
      ui.vision.error = err?.message || 'Не удалось загрузить модели в IndexedDB';
    } finally {
      ui.vision.loading = false;
      ui.vision.downloadProgress = 0;
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (act === 'clear-vision-models') {
    await clearAllCachedVisionModels();
    ui.vision.engineStatus = await getEngineStatus().catch(() => null);
    toast('Кэш офлайн-моделей очищен');
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'clear-vision-memory') {
    await clearPersonalMemory();
    ui.vision.engineStatus = await getEngineStatus().catch(() => null);
    toast('Личная память блюд очищена');
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-clear-side-photo') {
    ui.vision.sideImageDataUrl = '';
    ui.vision.sideBase64 = '';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-clear-side2-photo') {
    ui.vision.side2ImageDataUrl = '';
    ui.vision.side2Base64 = '';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'delete-personal-meal') {
    await deletePersonalMeal(el.dataset.id);
    ui.personalMeals = (ui.personalMeals || []).filter((x) => x.id !== el.dataset.id);
    ui.vision.engineStatus = await getEngineStatus().catch(() => ui.vision.engineStatus);
    toast('Запись удалена из личной памяти');
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-select-seg') {
    ui.vision.selectedSegIdx = Number(el.dataset.idx) || 0;
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-pick-calibrated') {
    const cid = el.dataset.cid;
    if (!cid) return;
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const sw = await resolveTaxonomySwap({ classId: cid, grams: ui.vision.totalGrams || 300, segIdx: 0, allFoods });
    if (!sw) return;
    ui.vision.dishName = sw.tax.nameRu;
    ui.vision.needsConfirmation = false;
    ui.vision.confidence = Math.max(ui.vision.confidence || 0.7, 0.85);
    if (ui.vision.segments?.length === 1) {
      ui.vision.segments[0].classId = cid;
      ui.vision.segments[0].nameRu = sw.tax.nameRu;
      ui.vision.ingredients = [sw.ingredient];
    } else if (ui.vision.segments?.length) {
      ui.vision.segments[0].classId = cid;
      ui.vision.segments[0].nameRu = sw.tax.nameRu;
    }
    toast(`Подтверждено: ${sw.tax.nameRu}`);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-swap-seg-alt') {
    const segIdx = Number(el.dataset.idx);
    const cid = el.dataset.cid;
    const seg = ui.vision.segments?.[segIdx];
    if (!seg || !cid) return;
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const sw = await resolveTaxonomySwap({ classId: cid, grams: seg.grams, segIdx, allFoods });
    if (!sw) return;
    seg.classId = cid;
    seg.nameRu = sw.tax.nameRu;
    seg.cookingState = sw.tax.cookingState;
    const ingIdx = ui.vision.ingredients.findIndex((i) => i.segIdx === segIdx);
    if (ingIdx >= 0) ui.vision.ingredients[ingIdx] = sw.ingredient;
    else ui.vision.ingredients.push(sw.ingredient);
    if (ui.vision.segments.length === 1) ui.vision.dishName = sw.tax.nameRu;
    toast(`Область #${segIdx + 1}: ${sw.tax.nameRu}`);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'open-fridge-recipes') {
    ui.modal = 'fridge';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'fridge-add-item') {
    const nameEl = document.getElementById('fridge-item-name');
    const gramsEl = document.getElementById('fridge-item-grams');
    const name = nameEl?.value.trim();
    if (!name) { toast('Введите название продукта'); return; }
    const grams = Math.max(10, Number(gramsEl?.value) || 200);
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const hit = allFoods.find((f) => f.name.toLowerCase() === name.toLowerCase()) || allFoods.find((f) => f.name.toLowerCase().includes(name.toLowerCase()));
    state.fridgeItems = state.fridgeItems || [];
    state.fridgeItems.unshift({
      id: uid('fr'),
      name: hit?.name || name,
      foodId: hit?.id || null,
      grams,
      addedAt: new Date().toISOString()
    });
    save();
    toast(`Добавлено в холодильник: ${hit?.name || name}`);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'fridge-quick-add') {
    const name = el.dataset.val;
    if (!name) return;
    state.fridgeItems = state.fridgeItems || [];
    if (!state.fridgeItems.some((x) => x.name.toLowerCase() === name.toLowerCase())) {
      state.fridgeItems.unshift({ id: uid('fr'), name, foodId: null, grams: 300, addedAt: new Date().toISOString() });
      save();
    }
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'fridge-remove-item') {
    state.fridgeItems = (state.fridgeItems || []).filter((x) => x.id !== el.dataset.id);
    save();
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'fridge-add-exclude') {
    const inp = document.getElementById('fridge-exclude-input');
    const val = inp?.value.trim();
    if (!val) return;
    state.excludedIngredients = state.excludedIngredients || [];
    if (!state.excludedIngredients.some((x) => x.toLowerCase() === val.toLowerCase())) {
      state.excludedIngredients.push(val);
      save();
    }
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'fridge-remove-exclude') {
    const idx = Number(el.dataset.idx);
    if (Array.isArray(state.excludedIngredients)) {
      state.excludedIngredients.splice(idx, 1);
      save();
    }
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'fridge-add-missing-shopping') {
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const r = allRecipes.find((x) => x.id === el.dataset.id);
    if (!r) return;
    const pantryText = (state.fridgeItems || []).map((x) => x.name).join(', ');
    const groups = PantryRecipeMatcher.parsePantry(pantryText);
    const exGroups = (state.excludedIngredients || []).map((x) => [x.toLowerCase()]);
    const m = PantryRecipeMatcher.matchRecipe(r, groups, exGroups);
    const existing = new Set((state.shoppingList || []).map((x) => x.name));
    let added = 0;
    for (const ing of m.missingIngredients || []) {
      if (!existing.has(ing.foodName)) {
        state.shoppingList.push({ id: uid('sh'), name: ing.foodName, grams: ing.grams, checked: false });
        existing.add(ing.foodName);
        added += 1;
      }
    }
    save();
    toast(added ? `Добавлено в покупки: ${added} поз.` : 'Недостающие продукты уже в списке покупок');
    rerender();
    return;
  }
  if (act === 'advisor-quick' || act === 'advisor-send') {
    const q = act === 'advisor-quick' ? el.dataset.q : document.getElementById('advisor-input')?.value.trim();
    if (!q) { toast('Введите вопрос или список продуктов'); return; }
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const res = SmartRecipeAdvisor.answerQuery({
      query: q,
      recipes: allRecipes,
      foods: allFoods,
      profile: state.profile,
      fridgeItems: state.fridgeItems || [],
      excludedIngredients: state.excludedIngredients || []
    });
    ui.advisorHistory.push({ id: uid('advu'), isUser: true, text: q });
    ui.advisorHistory.push({
      id: uid('adva'),
      isUser: false,
      text: res.replyText,
      recipes: res.matchedRecipes,
      composedRecipe: res.composedRecipe,
      needsWeeklyRedirect: res.needsWeeklyRedirect
    });
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'advisor-open-week-plan') {
    ui.mealPlan.weekly = true;
    ui.modal = 'mealplan';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'advisor-save-composed') {
    const msg = (ui.advisorHistory || []).find((m) => m.id === el.dataset.msgId);
    if (!msg?.composedRecipe) return;
    const rec = msg.composedRecipe;
    if (!state.customRecipes.some((x) => x.id === rec.id)) {
      state.customRecipes.unshift(rec);
      save();
    }
    ui.detailId = rec.id;
    ui.recipeServings = 1;
    ui.modal = 'recipe-detail';
    toast(`Рецепт «${rec.name}» сохранён`);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'open-recipe-cat') {
    ui.recCat = el.dataset.cat || '';
    ui.recLimit = 36;
    ui.modal = 'recipes';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'open-create-recipe') {
    ui.customRecipeDraft = {
      name: '',
      servings: 2,
      prepTimeMinutes: 20,
      categories: ['lunch', 'homeStyle'],
      ingredients: [],
      steps: '',
      dishImage: ''
    };
    ui.modal = 'create-recipe';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'quick-log-popular') {
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const key = el.dataset.key;
    const food = allFoods.find((f) => f.id === key || f.name === key);
    if (food) {
      ui.detailId = food.id;
      ui.foodGrams = food.defaultServingGrams || 150;
      ui.modal = 'food-portion';
      rerender({ scope: 'modal' });
      return;
    }
    const prev = state.nutritionEntries.slice().reverse().find((e) => (e.foodId || e.itemName) === key);
    if (prev) {
      state.nutritionEntries.push({
        id: uid('ne'),
        dateDayKey: ui.diaryDateKey,
        loggedAt: new Date().toISOString(),
        mealSlot: ui.foodSlot || 'lunch',
        itemName: prev.itemName,
        foodId: prev.foodId || null,
        grams: prev.grams,
        kcal: prev.kcal,
        protein: prev.protein,
        fat: prev.fat,
        carbs: prev.carbs,
        fiber: prev.fiber || 0
      });
      save();
      toast(`Добавлено: ${prev.itemName}`);
      rerender({ scope: 'main' });
    }
    return;
  }
  if (act === 'open-saved-vision') {
    const saved = (state.savedRecognizedDishes || []).find((d) => d.id === el.dataset.id);
    if (!saved) return;
    ui.vision = {
      ...ui.vision,
      dishName: saved.dishName,
      totalGrams: saved.totalGrams,
      cookingMethod: saved.cookingMethod || 'unknown',
      confidence: saved.confidence || 0.85,
      ingredients: (saved.ingredients || []).map((x) => ({ ...x })),
      alternatives: [],
      clarifyingQuestions: [],
      isBlurry: false,
      error: ''
    };
    ui.modal = 'food-vision';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-set-grams') {
    ui.vision.totalGrams = Number(el.dataset.val) || 300;
    if (ui.vision.ingredients.length) {
      ui.vision.ingredients = reconcileWeightsToTotal(ui.vision.ingredients, ui.vision.totalGrams);
    }
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'run-vision-analyze') {
    const v = ui.vision;
    if (!v.imageDataUrl) {
      toast('Сначала выберите или сделайте фотографию блюда');
      return;
    }
    const mode = state.settings.visionMode || 'offline';
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    v.loading = true;
    v.error = '';
    v.isBlurry = false;
    v.lowConfidenceCloudHint = false;
    v.isPackagedDetected = false;
    v.downloadProgress = 1;
    rerender({ scope: 'modal' });
    try {
      const resp = await analyzeFoodPhotoLocal({
        imageDataUrl: v.imageDataUrl,
        sideImageDataUrls: [v.sideImageDataUrl, v.side2ImageDataUrl].filter(Boolean),
        totalGrams: v.totalGrams,
        cookingMethodHint: v.cookingMethod,
        allFoods,
        mode,
        allowSelfLearning: state.settings.allowVisionSelfLearning !== false,
        onProgress: ({ pct }) => {
          v.downloadProgress = pct;
          if (ui.modal === 'food-vision') rerender({ scope: 'modal' });
        }
      });
      v.dishName = resp.dishName || 'Распознанное блюдо';
      v.confidence = Number(resp.confidence) || 0.7;
      v.modelsAgree = resp.modelsAgree !== false;
      v.needsConfirmation = Boolean(resp.needsConfirmation);
      v.uncertaintyReason = resp.uncertaintyReason || '';
      v.dualCandidates = Array.isArray(resp.dualCandidates) ? resp.dualCandidates : [];
      v.quality = resp.quality || null;
      v.isBlurry = Boolean(resp.isBlurryOrUnreadable);
      v.unreadableReason = resp.unreadableReason || '';
      v.isPackagedDetected = Boolean(resp.isPackagedDetected);
      v.segments = resp.segments || [];
      v.selectedSegIdx = 0;
      v.fullEmbedding = resp.fullEmbedding || null;
      v.usedBackend = resp.runtimeBackend || 'WASM';
      v.latencyMs = resp.latencyMs || 0;
      v.alternatives = Array.isArray(resp.alternatives) ? resp.alternatives : [];
      v.clarifyingQuestions = Array.isArray(resp.clarifyingQuestions) ? resp.clarifyingQuestions : [];
      if (resp.cookingMethod && v.cookingMethod === 'unknown') v.cookingMethod = resp.cookingMethod;
      v.ingredients = resp.ingredients || [];
      v.lowConfidenceCloudHint = mode !== 'offline' && (v.confidence < 0.65 || v.needsConfirmation);
      v.engineStatus = await getEngineStatus().catch(() => v.engineStatus);
    } catch (err) {
      v.error = err?.message || 'Ошибка локального ИИ распознавания';
    } finally {
      v.loading = false;
      v.downloadProgress = 0;
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (act === 'vision-cloud-verify') {
    const v = ui.vision;
    if (!v.base64) { toast('Сначала выберите фото'); return; }
    v.loading = true;
    v.error = '';
    rerender({ scope: 'modal' });
    try {
      const resp = await FoodVisionClient.analyzePhoto(
        {
          base64: v.base64,
          mimeType: v.mimeType,
          totalGrams: v.totalGrams,
          cookingMethodHint: v.cookingMethod,
          notes: v.notes,
          isMinor: Number(state.profile.age) < 18,
          localHypothesis: v.dishName
            ? { dishName: v.dishName, confidence: v.confidence, alternatives: v.alternatives || [] }
            : null
        },
        state.settings
      );
      const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
      v.dishName = resp.dishName || v.dishName;
      v.confidence = Number(resp.confidence) || 0.78;
      v.isBlurry = Boolean(resp.isBlurryOrUnreadable);
      v.unreadableReason = resp.unreadableReason || '';
      v.alternatives = Array.isArray(resp.alternatives) ? resp.alternatives : v.alternatives;
      v.clarifyingQuestions = Array.isArray(resp.clarifyingQuestions) ? resp.clarifyingQuestions : [];
      if (resp.cookingMethod && v.cookingMethod === 'unknown') v.cookingMethod = resp.cookingMethod;
      v.ingredients = VerifiedNutritionResolver.resolveAll(resp.ingredients || [], v.totalGrams, allFoods);
      v.lowConfidenceCloudHint = false;
      v.usedBackend = 'Cloud Hybrid';
      toast('Уточнено через облачный ИИ');
    } catch (err) {
      v.error = err?.message || 'Ошибка облачной проверки';
    } finally {
      v.loading = false;
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (act === 'vision-pick-alt') {
    ui.vision.dishName = el.dataset.val || ui.vision.dishName;
    toast(`Выбран вариант: ${ui.vision.dishName}`);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-add-extra') {
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const extra = buildExtraIngredientFromHint(el.dataset.hint, allFoods);
    if (extra) {
      ui.vision.ingredients.push(extra);
      ui.vision.totalGrams = ui.vision.ingredients.reduce((s, x) => s + (Number(x.grams) || 0), 0);
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (act === 'vision-add-custom-ing') {
    const name = document.getElementById('vision-add-name')?.value.trim();
    const grams = Math.max(1, Math.round(Number(document.getElementById('vision-add-grams')?.value) || 50));
    if (!name) {
      toast('Введите название продукта');
      return;
    }
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const resolved = VerifiedNutritionResolver.resolveIngredient(
      { nameRu: name, canonicalName: name, grams, cookingState: 'cooked' },
      allFoods
    );
    resolved.grams = grams;
    ui.vision.ingredients.push(resolved);
    ui.vision.totalGrams = ui.vision.ingredients.reduce((s, x) => s + (Number(x.grams) || 0), 0);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-del-ing') {
    const idx = Number(el.dataset.idx);
    ui.vision.ingredients.splice(idx, 1);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-reconcile') {
    ui.vision.ingredients = reconcileWeightsToTotal(ui.vision.ingredients, ui.vision.totalGrams);
    toast(`Веса подогнаны под ${ui.vision.totalGrams} г`);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'vision-save-dish') {
    const v = ui.vision;
    if (!v.ingredients.length) return;
    const calc = calculateWithUncertainty(v.ingredients, { cookingMethod: v.cookingMethod, confidence: v.confidence, profile: state.profile });
    state.savedRecognizedDishes.unshift({
      id: uid('svdish'),
      dishName: v.dishName || 'Сохранённое блюдо',
      totalGrams: calc.totalGrams,
      cookingMethod: v.cookingMethod,
      confidence: v.confidence,
      ingredients: v.ingredients.map((x) => ({ ...x })),
      totals: { kcal: calc.kcal, protein: calc.protein, fat: calc.fat, carbs: calc.carbs, fiber: calc.fiber },
      savedAt: new Date().toISOString()
    });
    if (state.savedRecognizedDishes.length > 30) state.savedRecognizedDishes.length = 30;
    save();
    toast('Блюдо сохранено для быстрого добавления');
    rerender({ scope: 'main' });
    return;
  }
  if (act === 'vision-log-diary') {
    const v = ui.vision;
    if (!v.ingredients.length) return;
    const calc = calculateWithUncertainty(v.ingredients, { cookingMethod: v.cookingMethod, confidence: v.confidence, profile: state.profile });
    state.nutritionEntries.push({
      id: uid('ne'),
      dateDayKey: ui.diaryDateKey,
      loggedAt: new Date().toISOString(),
      mealSlot: v.mealSlot || 'lunch',
      itemName: `${v.dishName || 'Блюдо'} (оценка)`,
      grams: calc.totalGrams,
      kcal: calc.kcal,
      protein: calc.protein,
      fat: calc.fat,
      carbs: calc.carbs,
      fiber: calc.fiber
    });
    if (state.settings.allowVisionSelfLearning !== false && v.fullEmbedding) {
      (async () => {
        const thumb = state.settings.saveVisionPhotoThumbnails && v.imageDataUrl
          ? await createMiniThumbDataUrl(v.imageDataUrl)
          : '';
        await saveConfirmedMealEmbedding({
          embedding: v.fullEmbedding,
          dishName: v.dishName || 'Блюдо',
          ingredients: v.ingredients,
          segments: v.segments,
          cookingMethod: v.cookingMethod,
          totalGrams: calc.totalGrams,
          sharpness: v.quality?.sharpness ?? 20,
          thumbnailDataUrl: thumb
        });
        ui.vision.engineStatus = await getEngineStatus().catch(() => ui.vision.engineStatus);
      })().catch(() => {});
    }
    save();
    toast('Блюдо добавлено в дневник');
    ui.modal = null;
    rerender();
    return;
  }
  if (act === 'run-label-ocr-offline') {
    const lo = ui.labelOcr;
    if (!lo.imageDataUrl) { toast('Сначала выберите фото этикетки'); return; }
    lo.loading = true;
    lo.ocrPct = 5;
    lo.error = '';
    rerender({ scope: 'modal' });
    try {
      const res = await runOfflineLabelOCR(lo.imageDataUrl, ({ pct }) => {
        lo.ocrPct = Math.max(5, pct);
        if (ui.modal === 'label-scan') rerender({ scope: 'modal' });
      });
      lo.rawOcrSnippet = String(res.text || '').replace(/\s+/g, ' ').trim().slice(0, 140);
      if (res.isUnreadable) {
        lo.error = lo.rawOcrSnippet
          ? `Не удалось разобрать таблицу БЖУ на фото (OCR увидел: «${lo.rawOcrSnippet}»). Проверьте чёткость или введите цифры вручную.`
          : 'Не удалось разобрать таблицу БЖУ на фото — проверьте освещение или введите цифры вручную.';
      } else {
        if (res.nameGuess && !lo.name) lo.name = res.nameGuess;
        lo.kcal = res.kcal || lo.kcal;
        lo.protein = res.protein || lo.protein;
        lo.fat = res.fat || lo.fat;
        lo.carbs = res.carbs || lo.carbs;
        lo.fiber = res.fiber || lo.fiber;
        lo.servingGrams = res.servingGrams || lo.servingGrams || 100;
        toast('Этикетка распознана офлайн — проверьте значения');
      }
    } catch (err) {
      lo.error = err?.message || 'Ошибка офлайн-OCR';
    } finally {
      lo.loading = false;
      lo.ocrPct = 0;
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (act === 'run-label-ocr') {
    const lo = ui.labelOcr;
    if (!lo.base64) { toast('Сначала выберите фото этикетки'); return; }
    lo.loading = true;
    lo.error = '';
    rerender({ scope: 'modal' });
    try {
      const data = await FoodVisionClient.analyzeLabel({ base64: lo.base64, mimeType: lo.mimeType }, state.settings);
      if (data.isUnreadable) {
        lo.error = data.unreadableReason || 'Этикетка плохо читается — введите цифры вручную ниже.';
      } else {
        lo.name = data.name || lo.name;
        lo.brand = data.brand || lo.brand;
        lo.kcal = Number(data.kcalPer100g) || 0;
        lo.protein = Number(data.proteinPer100g) || 0;
        lo.fat = Number(data.fatPer100g) || 0;
        lo.carbs = Number(data.carbsPer100g) || 0;
        lo.fiber = Number(data.fiberPer100g) || 0;
        lo.servingGrams = Number(data.servingGrams) || 100;
        toast('Значения распознаны — проверьте перед сохранением');
      }
    } catch (err) {
      lo.error = err?.message || 'Ошибка распознавания этикетки';
    } finally {
      lo.loading = false;
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (act === 'save-label-product') {
    const name = document.getElementById('lbl-name')?.value.trim();
    if (!name) { toast('Укажите название продукта'); return; }
    const brand = document.getElementById('lbl-brand')?.value.trim();
    const servingGrams = Math.max(1, Number(document.getElementById('lbl-serving')?.value) || 100);
    const food = {
      id: uid('lblfood'),
      name: brand ? `${name} (${brand})` : name,
      category: 'С упаковки',
      kcalPer100g: Number(document.getElementById('lbl-kcal')?.value) || 0,
      proteinPer100g: Number(document.getElementById('lbl-p')?.value) || 0,
      fatPer100g: Number(document.getElementById('lbl-f')?.value) || 0,
      carbsPer100g: Number(document.getElementById('lbl-c')?.value) || 0,
      fiberPer100g: Number(document.getElementById('lbl-fib')?.value) || 0,
      defaultServingGrams: servingGrams,
      defaultServingName: `${servingGrams} г`,
      allergens: [],
      state: 'ready',
      nutritionSource: 'Упаковка продукта (OCR / ручной ввод)',
      isCustom: true
    };
    state.customFoods.unshift(food);
    save();
    ui.detailId = food.id;
    ui.foodGrams = servingGrams;
    ui.modal = 'food-portion';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'parse-text-meal-local') {
    const txt = document.getElementById('text-meal-input')?.value.trim() || '';
    ui.textMeal.text = txt;
    ui.textMeal.error = '';
    if (!txt) { toast('Опишите приём пищи'); return; }
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const parsed = LocalTextMealParser.parse(txt, allFoods);
    if (!parsed.items.length) {
      ui.textMeal.error = 'Не удалось разобрать продукты. Пример: Курица варёная 180г, гречка варёная 150г.';
      rerender({ scope: 'modal' });
      return;
    }
    ui.vision = {
      ...ui.vision,
      dishName: parsed.dishName,
      totalGrams: parsed.totalGrams || 250,
      cookingMethod: 'mixed',
      confidence: 0.84,
      isBlurry: false,
      error: '',
      alternatives: [],
      clarifyingQuestions: [],
      ingredients: parsed.items
    };
    ui.modal = 'food-vision';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'parse-text-meal-ai') {
    const txt = document.getElementById('text-meal-input')?.value.trim() || '';
    ui.textMeal.text = txt;
    ui.textMeal.error = '';
    if (!txt) { toast('Опишите приём пищи'); return; }
    ui.textMeal.loading = true;
    rerender({ scope: 'modal' });
    try {
      const resp = await FoodVisionClient.analyzeText({ description: txt }, state.settings);
      const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
      const rawItems = resp.ingredients || [];
      const totalG = rawItems.reduce((s, i) => s + (Number(i.grams) || 100), 0) || 250;
      ui.vision = {
        ...ui.vision,
        dishName: resp.dishName || 'Блюдо из описания',
        totalGrams: totalG,
        cookingMethod: resp.cookingMethod || 'mixed',
        confidence: 0.86,
        isBlurry: false,
        error: '',
        alternatives: [],
        clarifyingQuestions: [],
        ingredients: rawItems.map((i) => {
          const res = VerifiedNutritionResolver.resolveIngredient(i, allFoods);
          res.grams = Math.max(1, Math.round(Number(i.grams) || 100));
          return res;
        })
      };
      ui.modal = 'food-vision';
    } catch (err) {
      ui.textMeal.error = err?.message || 'Ошибка ИИ-сервера — попробуйте локальный разбор.';
    } finally {
      ui.textMeal.loading = false;
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (act === 'cr-toggle-cat' && ui.customRecipeDraft) {
    const c = el.dataset.cat;
    const cats = ui.customRecipeDraft.categories;
    const idx = cats.indexOf(c);
    if (idx >= 0) cats.splice(idx, 1);
    else cats.push(c);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'cr-add-ing' && ui.customRecipeDraft) {
    ui.customRecipeDraft.name = document.getElementById('cr-name')?.value ?? ui.customRecipeDraft.name;
    ui.customRecipeDraft.servings = Number(document.getElementById('cr-servings')?.value) || ui.customRecipeDraft.servings;
    ui.customRecipeDraft.prepTimeMinutes = Number(document.getElementById('cr-time')?.value) || ui.customRecipeDraft.prepTimeMinutes;
    ui.customRecipeDraft.steps = document.getElementById('cr-steps')?.value ?? ui.customRecipeDraft.steps;
    const name = document.getElementById('cr-ing-name')?.value.trim();
    const grams = Math.max(1, Math.round(Number(document.getElementById('cr-ing-grams')?.value) || 100));
    if (!name) { toast('Укажите ингредиент'); return; }
    const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
    const resolved = VerifiedNutritionResolver.resolveIngredient({ nameRu: name, canonicalName: name, grams }, allFoods);
    resolved.grams = grams;
    ui.customRecipeDraft.ingredients.push(resolved);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'cr-del-ing' && ui.customRecipeDraft) {
    ui.customRecipeDraft.ingredients.splice(Number(el.dataset.idx), 1);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'save-custom-recipe' && ui.customRecipeDraft) {
    const d = ui.customRecipeDraft;
    const name = document.getElementById('cr-name')?.value.trim() || d.name;
    if (!name) { toast('Введите название блюда'); return; }
    if (!d.ingredients.length) { toast('Добавьте хотя бы один ингредиент'); return; }
    const servings = Math.max(1, Number(document.getElementById('cr-servings')?.value) || d.servings || 1);
    const prepTime = Math.max(5, Number(document.getElementById('cr-time')?.value) || d.prepTimeMinutes || 20);
    const stepsText = document.getElementById('cr-steps')?.value || d.steps || '';
    const steps = stepsText.split('\n').map((s) => s.trim()).filter(Boolean);
    const calc = calculateWithUncertainty(d.ingredients, { profile: state.profile });
    const w = Math.max(1, calc.totalGrams);
    const recipe = {
      id: uid('crec'),
      name,
      categories: d.categories.length ? [...d.categories] : ['homeStyle'],
      servings,
      prepTimeMinutes: prepTime,
      budgetTier: 'standard',
      ingredients: d.ingredients.map((i) => ({ foodId: i.matchedFoodId || i.id, foodName: i.nameRu, grams: i.grams })),
      steps: steps.length ? steps : ['Подготовьте ингредиенты и соедините в готовом блюде.'],
      substitutions: [],
      allergens: [],
      dietaryTags: [],
      totalWeightGrams: w,
      kcalPerServing: Number((calc.kcal / servings).toFixed(1)),
      proteinPerServing: Number((calc.protein / servings).toFixed(1)),
      fatPerServing: Number((calc.fat / servings).toFixed(1)),
      carbsPerServing: Number((calc.carbs / servings).toFixed(1)),
      fiberPerServing: Number((calc.fiber / servings).toFixed(1)),
      kcalPer100g: Number(((calc.kcal / w) * 100).toFixed(1)),
      proteinPer100g: Number(((calc.protein / w) * 100).toFixed(1)),
      fatPer100g: Number(((calc.fat / w) * 100).toFixed(1)),
      carbsPer100g: Number(((calc.carbs / w) * 100).toFixed(1)),
      fiberPer100g: Number(((calc.fiber / w) * 100).toFixed(1)),
      nutritionSource: 'Пользовательский рецепт (расчёт по базе БД)',
      isMealPrepFriendly: servings >= 2,
      dishImage: d.dishImage || './media/recipes/dish_chicken_buckwheat.jpg'
    };
    state.customRecipes.unshift(recipe);
    save();
    ui.customRecipeDraft = null;
    ui.detailId = recipe.id;
    ui.recipeServings = 1;
    ui.modal = 'recipe-detail';
    toast(`Блюдо «${recipe.name}» сохранено`);
    rerender();
    return;
  }
  if (act === 'search-usda') {
    const q = document.getElementById('usda-search-input')?.value.trim();
    if (!q) { toast('Введите запрос (например: chicken breast)'); return; }
    if (!(state.settings.aiBackendURL || '').trim()) {
      toast('Укажите URL серверного бэкенда в Настройках для поиска в USDA');
      return;
    }
    toast('Поиск в USDA FoodData Central…');
    ui.usdaResults = await FoodVisionClient.searchUSDA(q, state.settings);
    if (!ui.usdaResults.length) toast('В USDA ничего не найдено или сервер недоступен');
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'pick-usda-food') {
    const item = (ui.usdaResults || []).find((x) => x.id === el.dataset.id);
    if (item) {
      if (!state.cachedRemoteFoods.some((c) => c.id === item.id)) {
        state.cachedRemoteFoods.unshift(item);
        save();
      }
      ui.detailId = item.id;
      ui.foodGrams = 100;
      ui.modal = 'food-portion';
      rerender({ scope: 'modal' });
    }
    return;
  }

  // Recipes
  if (act === 'open-recipe-detail') { ui.detailId = el.dataset.id; ui.recipeServings = 1; ui.modal = 'recipe-detail'; rerender({ scope: 'modal' }); return; }
  if (act === 'shift-rec-servings') { ui.recipeServings = Math.max(0.5, Math.min(6, (ui.recipeServings || 1) + Number(el.dataset.delta))); rerender({ scope: 'modal' }); return; }
  if (act === 'toggle-fav-recipe') {
    const id = el.dataset.id;
    const idx = state.favoriteRecipeIds.indexOf(id);
    if (idx >= 0) state.favoriteRecipeIds.splice(idx, 1);
    else state.favoriteRecipeIds.push(id);
    save();
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'log-recipe-diary') {
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const r = allRecipes.find((x) => x.id === el.dataset.id);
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
    recordRecentCooked(r.id);
    save();
    toast('Рецепт добавлен в дневник');
    ui.modal = null;
    rerender();
    return;
  }
  if (act === 'recipe-to-shopping') {
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const r = allRecipes.find((x) => x.id === el.dataset.id);
    if (!r) return;
    const s = ui.recipeServings || 1;
    const factor = s / Math.max(1, r.servings);
    const existing = new Set((state.shoppingList || []).map((x) => x.name));
    let added = 0;
    for (const ing of r.ingredients || []) {
      if (!existing.has(ing.foodName)) {
        state.shoppingList.push({ id: uid('sh'), name: ing.foodName, grams: Math.round(ing.grams * factor), checked: false });
        existing.add(ing.foodName);
        added += 1;
      }
    }
    save();
    toast(added ? `Добавлено в покупки: ${added} поз.` : 'Ингредиенты уже в списке покупок');
    rerender();
    return;
  }
  if (act === 'start-cooking-mode') {
    clearCookingTimer();
    ui.cooking = {
      recipeId: el.dataset.id,
      stepIdx: 0,
      servings: ui.recipeServings || 1,
      timerTotalSec: 0,
      timerLeftSec: 0,
      timerRunning: false
    };
    ui.modal = 'cooking-mode';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'cook-step-prev') {
    clearCookingTimer();
    ui.cooking.stepIdx = Math.max(0, (ui.cooking.stepIdx || 0) - 1);
    ui.cooking.timerLeftSec = 0;
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'cook-step-next') {
    clearCookingTimer();
    ui.cooking.stepIdx = (ui.cooking.stepIdx || 0) + 1;
    ui.cooking.timerLeftSec = 0;
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'cook-timer-start') {
    if (!ui.cooking.timerLeftSec) {
      const mins = Math.max(1, Number(el.dataset.mins) || 5);
      ui.cooking.timerTotalSec = mins * 60;
      ui.cooking.timerLeftSec = mins * 60;
    }
    startCookingTimerInterval();
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'cook-timer-pause') {
    clearCookingTimer();
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'cook-timer-reset') {
    clearCookingTimer();
    ui.cooking.timerLeftSec = 0;
    ui.cooking.timerTotalSec = 0;
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'cook-timer-add') {
    const secs = Number(el.dataset.secs) || 60;
    ui.cooking.timerLeftSec = (ui.cooking.timerLeftSec || 0) + secs;
    ui.cooking.timerTotalSec = Math.max(ui.cooking.timerTotalSec || 0, ui.cooking.timerLeftSec);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'finish-cooking-log') {
    clearCookingTimer();
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const r = allRecipes.find((x) => x.id === ui.cooking?.recipeId);
    if (!r) return;
    const s = ui.cooking.servings || 1;
    const factor = s / Math.max(1, r.servings);
    state.nutritionEntries.push({
      id: uid('ne'),
      dateDayKey: ui.diaryDateKey,
      loggedAt: new Date().toISOString(),
      mealSlot: 'lunch',
      itemName: r.name,
      recipeId: r.id,
      grams: Math.round(r.ingredients.reduce((a, i) => a + i.grams * factor, 0)),
      kcal: Math.round(r.kcalPerServing * s * 10) / 10,
      protein: Math.round(r.proteinPerServing * s * 10) / 10,
      fat: Math.round(r.fatPerServing * s * 10) / 10,
      carbs: Math.round(r.carbsPerServing * s * 10) / 10,
      fiber: Math.round(r.fiberPerServing * s * 10) / 10
    });
    recordRecentCooked(r.id);
    save();
    ui.modal = null;
    toast(`Приготовлено: «${r.name}» добавлено в дневник`);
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
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    ui.mealPlan.days = ui.mealPlan.weekly
      ? MealPlanGenerator.generateWeek({ profile: state.profile, recipes: allRecipes, preferredIngredients: prefs, favoriteIds: favSet })
      : [MealPlanGenerator.generateDay({ profile: state.profile, recipes: allRecipes, preferredIngredients: prefs, favoriteIds: favSet })];
    rerender();
    return;
  }
  if (act === 'mp-swap') {
    const dIdx = Number(el.dataset.day);
    const eIdx = Number(el.dataset.entry);
    const cur = ui.mealPlan.days[dIdx]?.entries[eIdx];
    if (!cur) return;
    const allRecipes = [...(state.customRecipes || []), ...seed.recipes];
    const pool = MealPlanGenerator.filterRecipes(allRecipes, state.profile, 60);
    const candidates = (pool.length ? pool : allRecipes).filter((r) => r.id !== cur.recipeId && r.categories.includes(cur.slot));
    const pickPool = candidates.length ? candidates : allRecipes.filter((r) => r.id !== cur.recipeId);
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
  if (act === 'ob-pick-color') {
    ui.onboarding.avatarColor = el.dataset.val || '#FF4528';
    rerender();
    return;
  }
  if (act === 'ep-pick-color') {
    ui.editProfileColor = el.dataset.val || '#FF4528';
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'clear-profile-pin') {
    await updateActiveProfileAuth({ state, clearPin: true });
    toast('PIN-код снят');
    refreshProfileMeta({ renderScope: 'modal' });
    return;
  }
  if (act === 'save-profile') {
    const age = Number(document.getElementById('ep-age')?.value) || 24;
    let goal = document.getElementById('ep-goal')?.value || 'generalFitness';
    if (age < 18 && goal === 'bodyRecomposition') goal = 'generalFitness';
    const newPin = document.getElementById('ep-pin')?.value.trim() || '';
    if (newPin && newPin.length < 4) {
      toast('PIN-код должен содержать минимум 4 цифры');
      return;
    }
    state.profile.name = document.getElementById('ep-name')?.value.trim() || 'Атлет';
    const rawUser = document.getElementById('ep-username')?.value.trim();
    state.profile.age = age;
    state.profile.heightCm = Number(document.getElementById('ep-height')?.value) || 175;
    state.profile.weightKg = Number(document.getElementById('ep-weight')?.value) || 75;
    state.profile.experienceLevel = document.getElementById('ep-exp')?.value || 'beginner';
    state.profile.primaryGoal = goal;
    state.profile.trainingDaysPerWeek = Math.min(6, Math.max(2, Number(document.getElementById('ep-days')?.value) || 3));
    state.profile.budgetTier = document.getElementById('ep-budget')?.value || 'standard';
    await updateActiveProfileAuth({
      state,
      username: rawUser || state.profile.name,
      avatarColor: ui.editProfileColor || state.profile.avatarColor,
      newPin
    });
    toast('Профиль обновлён');
    ui.modal = null;
    rerender();
    refreshProfileMeta({ renderScope: 'main' });
    return;
  }
  if (act === 'start-new-profile') {
    ui.onboarding = {
      step: 0,
      creatingAdditional: true,
      name: '',
      username: '',
      pin: '',
      avatarColor: '#3B82F6',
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
    };
    ui.modal = null;
    rerender();
    return;
  }
  if (act === 'cancel-new-profile') {
    ui.onboarding.creatingAdditional = false;
    rerender();
    return;
  }
  if (act === 'switch-profile') {
    const pid = el.dataset.id;
    const reg = listProfiles();
    const acc = (reg.accounts || []).find((a) => a.id === pid);
    if (!acc) { toast('Профиль не найден'); return; }
    if (acc.pinHash) {
      ui.pinPromptProfileId = pid;
      ui.pinError = '';
      rerender({ scope: 'modal' });
      document.getElementById('pin-unlock-input')?.focus();
      return;
    }
    try {
      const sw = await switchProfileAccount(pid, '', defaultUserState);
      state = sw.state;
      ui.onboarding.creatingAdditional = false;
      activeWorkout.isOpen = false;
      activeWorkout.initFromSavedDraft();
      syncAutogenDefaultsFromProfile();
      ui.modal = null;
      toast(`Выполнен вход: ${state.profile.name}`);
      rerender();
      refreshProfileMeta({ renderScope: 'main' });
    } catch (err) {
      toast(err.message || 'Не удалось переключить профиль');
    }
    return;
  }
  if (act === 'confirm-pin-switch') {
    const pid = el.dataset.id;
    const pinVal = document.getElementById('pin-unlock-input')?.value.trim() || '';
    try {
      const sw = await switchProfileAccount(pid, pinVal, defaultUserState);
      state = sw.state;
      ui.pinPromptProfileId = null;
      ui.pinError = '';
      ui.onboarding.creatingAdditional = false;
      activeWorkout.isOpen = false;
      activeWorkout.initFromSavedDraft();
      syncAutogenDefaultsFromProfile();
      ui.modal = null;
      toast(`Выполнен вход: ${state.profile.name}`);
      rerender();
      refreshProfileMeta({ renderScope: 'main' });
    } catch (err) {
      ui.pinError = err.message || 'Неверный PIN-код';
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (act === 'delete-profile') {
    const pid = el.dataset.id;
    if (confirm('Удалить этот профиль с устройства?')) {
      try {
        await deleteProfileAccount(pid);
        ui.profilesList = listProfiles();
        toast('Профиль удалён');
        rerender({ scope: 'modal' });
      } catch (err) {
        toast(err.message || 'Не удалось удалить профиль');
      }
    }
    return;
  }
  if (act === 'generate-sync-code') {
    try {
      const code = await encodeProfileTransferCode(state);
      ui.syncModal.generatedCode = code;
      try {
        await navigator.clipboard?.writeText(code);
        toast('Код профиля создан и скопирован в буфер');
      } catch {
        toast('Код переноса создан — скопируйте его из поля ниже');
      }
      rerender({ scope: 'modal' });
    } catch (err) {
      toast(err.message || 'Не удалось сформировать код');
    }
    return;
  }
  if (act === 'copy-sync-code') {
    if (!ui.syncModal.generatedCode) return;
    try {
      await navigator.clipboard?.writeText(ui.syncModal.generatedCode);
      toast('Код скопирован в буфер обмена');
    } catch {
      toast('Выделите и скопируйте код вручную из текстового поля');
    }
    return;
  }
  if (act === 'restore-sync-code') {
    const rawCode = document.getElementById('import-sync-code-input')?.value.trim() || '';
    if (!rawCode) { toast('Вставьте код переноса профиля'); return; }
    try {
      const decodedState = await decodeProfileTransferCode(rawCode, defaultUserState);
      const { state: createdState } = await createProfileAccount({
        displayName: decodedState.profile.name,
        username: decodedState.profile.username,
        avatarColor: decodedState.profile.avatarColor,
        initialState: decodedState,
        defaultStateFn: defaultUserState
      });
      state = createdState;
      ui.onboarding.creatingAdditional = false;
      activeWorkout.isOpen = false;
      activeWorkout.initFromSavedDraft();
      syncAutogenDefaultsFromProfile();
      ui.syncModal.generatedCode = '';
      ui.modal = null;
      toast(`Профиль «${state.profile.name}» восстановлен по коду`);
      rerender();
      refreshProfileMeta({ renderScope: 'main' });
    } catch (err) {
      toast(err.message || 'Не удалось восстановить профиль из кода');
    }
    return;
  }
  if (act === 'create-snapshot') {
    const reg = listProfiles();
    const activeId = reg.activeProfileId || 'prof_default_1';
    const snap = await createSnapshot(activeId, state, 'manual');
    if (snap) toast('Снимок профиля сохранён в IndexedDB');
    else toast('Сначала завершите настройку профиля');
    await refreshProfileMeta({ renderScope: 'modal' });
    return;
  }
  if (act === 'restore-snapshot') {
    const sid = el.dataset.id;
    if (confirm('Восстановить профиль на момент выбранного снимка?')) {
      try {
        state = await restoreSnapshot(sid, defaultUserState);
        ui.onboarding.creatingAdditional = false;
        activeWorkout.isOpen = false;
        activeWorkout.initFromSavedDraft();
        syncAutogenDefaultsFromProfile();
        ui.modal = null;
        toast('Профиль восстановлен из снимка');
        rerender();
        refreshProfileMeta({ renderScope: 'main' });
      } catch (err) {
        toast(err.message || 'Не удалось откатить снимок');
      }
    }
    return;
  }
  if (act === 'cloud-profile-push') {
    const srv = document.getElementById('cloud-sync-url')?.value.trim() || '';
    const usr = document.getElementById('cloud-sync-user')?.value.trim() || '';
    const pwd = document.getElementById('cloud-sync-pass')?.value || '';
    ui.syncModal.serverUrl = srv;
    ui.syncModal.username = usr;
    ui.syncModal.password = pwd;
    if (!state.profile.hasCompletedOnboarding) { toast('Сначала создайте профиль'); return; }
    try {
      state.settings.syncBackendURL = srv;
      await pushProfileToCloud({
        state,
        username: usr || state.profile.username,
        syncPassword: pwd,
        serverUrl: srv,
        token: state.settings.aiToken
      });
      state.settings.lastCloudSyncAt = new Date().toISOString();
      save();
      toast('Профиль синхронизирован в облако');
      rerender({ scope: 'modal' });
    } catch (err) {
      toast(err.message || 'Ошибка облачной синхронизации');
    }
    return;
  }
  if (act === 'cloud-profile-pull') {
    const srv = document.getElementById('cloud-sync-url')?.value.trim() || '';
    const usr = document.getElementById('cloud-sync-user')?.value.trim() || '';
    const pwd = document.getElementById('cloud-sync-pass')?.value || '';
    ui.syncModal.serverUrl = srv;
    ui.syncModal.username = usr;
    ui.syncModal.password = pwd;
    try {
      const pulled = await pullProfileFromCloud({
        username: usr,
        syncPassword: pwd,
        serverUrl: srv,
        token: state.settings.aiToken,
        defaultStateFn: defaultUserState
      });
      pulled.state.settings.syncBackendURL = srv;
      pulled.state.settings.lastCloudSyncAt = pulled.savedAt || new Date().toISOString();
      const { state: savedState } = await createProfileAccount({
        displayName: pulled.state.profile.name,
        username: pulled.state.profile.username,
        avatarColor: pulled.state.profile.avatarColor,
        initialState: pulled.state,
        defaultStateFn: defaultUserState
      });
      state = savedState;
      ui.onboarding.creatingAdditional = false;
      activeWorkout.isOpen = false;
      activeWorkout.initFromSavedDraft();
      syncAutogenDefaultsFromProfile();
      ui.modal = null;
      toast(`Профиль «${state.profile.name}» загружен из облака`);
      rerender();
      refreshProfileMeta({ renderScope: 'main' });
    } catch (err) {
      toast(err.message || 'Не удалось загрузить профиль из облака');
    }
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
    state.settings.aiToken = document.getElementById('set-ai-token')?.value.trim() || '';
    ui.aiHealth = null;
    save();
    toast('Настройки сервера ИИ сохранены');
    return;
  }
  if (act === 'check-ai-health') {
    state.settings.aiBackendURL = document.getElementById('set-ai-url')?.value.trim() || state.settings.aiBackendURL;
    state.settings.aiToken = document.getElementById('set-ai-token')?.value.trim() || state.settings.aiToken;
    save();
    toast('Проверка подключения…');
    ui.aiHealth = await FoodVisionClient.checkHealth(state.settings);
    rerender({ scope: 'modal' });
    return;
  }
  if (act === 'export-backup') {
    state.settings.lastBackupAt = new Date().toISOString();
    save();
    const fname = `Atlet-Profile-${state.profile.username || 'backup'}-${dayKeyForDate()}.atlet.json`;
    const mode = await shareOrDownloadBackupFile(fname, exportFullBackupJSON(state));
    if (mode !== 'cancelled') toast('Резервная копия профиля сохранена');
    return;
  }
  if (act === 'reset-all-data') {
    if (confirm('Удалить все локальные профили, историю тренировок, дневник питания и созданные программы?')) {
      state = await eraseAllProfilesData(defaultUserState);
      activeWorkout.isOpen = false;
      activeWorkout.initFromSavedDraft();
      ui.onboarding.creatingAdditional = false;
      ui.modal = null;
      ui.onboarding.step = 0;
      rerender();
      refreshProfileMeta();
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

  if (el.dataset.visionField) {
    const k = el.dataset.visionField;
    ui.vision[k] = k === 'totalGrams' ? Math.max(1, Number(el.value) || 300) : el.value;
    if (k === 'cookingMethod' && ui.vision.ingredients.length) rerender({ scope: 'modal' });
    return;
  }
  if (el.dataset.visionIngGrams !== undefined) {
    const idx = Number(el.dataset.visionIngGrams);
    if (ui.vision.ingredients[idx]) {
      ui.vision.ingredients[idx].grams = Math.max(0, Math.round(Number(el.value) || 0));
      ui.vision.totalGrams = ui.vision.ingredients.reduce((s, x) => s + (Number(x.grams) || 0), 0);
      rerender({ scope: 'modal' });
    }
    return;
  }
  if (el.dataset.action === 'vision-photo-file' && el.files?.[0]) {
    try {
      const comp = await compressImageFile(el.files[0], { maxSide: 1024, quality: 0.82 });
      ui.vision.imageDataUrl = comp.dataUrl;
      ui.vision.base64 = comp.base64;
      ui.vision.mimeType = comp.mimeType;
      ui.vision.segments = [];
      ui.vision.quality = null;
      ui.vision.error = '';
      rerender({ scope: 'modal' });
    } catch (err) {
      toast(err.message || 'Не удалось обработать фото');
    }
    return;
  }
  if (el.dataset.action === 'vision-side-photo-file' && el.files?.[0]) {
    try {
      const comp = await compressImageFile(el.files[0], { maxSide: 640, quality: 0.80 });
      ui.vision.sideImageDataUrl = comp.dataUrl;
      ui.vision.sideBase64 = comp.base64;
      rerender({ scope: 'modal' });
    } catch (err) {
      toast(err.message || 'Не удалось обработать 2-е фото');
    }
    return;
  }
  if (el.dataset.action === 'vision-side2-photo-file' && el.files?.[0]) {
    try {
      const comp = await compressImageFile(el.files[0], { maxSide: 640, quality: 0.80 });
      ui.vision.side2ImageDataUrl = comp.dataUrl;
      ui.vision.side2Base64 = comp.base64;
      rerender({ scope: 'modal' });
    } catch (err) {
      toast(err.message || 'Не удалось обработать 3-е фото');
    }
    return;
  }
  if (el.dataset.action === 'fridge-photo-file' && el.files?.[0]) {
    try {
      toast('Распознаём продукты на фото…');
      const comp = await compressImageFile(el.files[0], { maxSide: 800, quality: 0.80 });
      const allFoods = [...state.customFoods, ...state.cachedRemoteFoods, ...seed.foods];
      const resp = await analyzeFoodPhotoLocal({
        imageDataUrl: comp.dataUrl,
        totalGrams: 400,
        allFoods,
        mode: state.settings.visionMode || 'offline',
        allowSelfLearning: false
      });
      state.fridgeItems = state.fridgeItems || [];
      let added = 0;
      for (const ing of resp.ingredients || []) {
        const nm = ing.matchedFoodName || ing.nameRu;
        if (nm && !state.fridgeItems.some((x) => x.name.toLowerCase() === nm.toLowerCase())) {
          state.fridgeItems.unshift({ id: uid('fr'), name: nm, foodId: ing.matchedFoodId || null, grams: ing.grams || 200, addedAt: new Date().toISOString() });
          added += 1;
        }
      }
      save();
      toast(added ? `Добавлено в холодильник по фото: ${added}` : 'Новых продуктов не найдено');
      rerender({ scope: 'modal' });
    } catch (err) {
      toast(err.message || 'Ошибка распознавания фото для холодильника');
    }
    return;
  }
  if (el.dataset.action === 'label-photo-file' && el.files?.[0]) {
    try {
      const comp = await compressImageFile(el.files[0], { maxSide: 1024, quality: 0.84 });
      ui.labelOcr.imageDataUrl = comp.dataUrl;
      ui.labelOcr.base64 = comp.base64;
      ui.labelOcr.mimeType = comp.mimeType;
      ui.labelOcr.error = '';
      rerender({ scope: 'modal' });
    } catch (err) {
      toast(err.message || 'Ошибка чтения фото');
    }
    return;
  }
  if (el.dataset.action === 'custom-recipe-photo' && el.files?.[0] && ui.customRecipeDraft) {
    try {
      const comp = await compressImageFile(el.files[0], { maxSide: 640, quality: 0.80 });
      ui.customRecipeDraft.dishImage = comp.dataUrl;
      rerender({ scope: 'modal' });
    } catch (err) {
      toast(err.message || 'Ошибка фото');
    }
    return;
  }

  if (el.dataset.action === 'import-backup-file' && el.files?.[0]) {
    try {
      const txt = await el.files[0].text();
      const imported = importFullBackupJSON(txt);
      const { state: createdState } = await createProfileAccount({
        displayName: imported.profile.name,
        username: imported.profile.username,
        avatarColor: imported.profile.avatarColor,
        initialState: imported,
        defaultStateFn: defaultUserState
      });
      state = createdState;
      ui.onboarding.creatingAdditional = false;
      activeWorkout.isOpen = false;
      activeWorkout.initFromSavedDraft();
      syncAutogenDefaultsFromProfile();
      toast(`Профиль «${state.profile.name}» восстановлен из файла`);
      ui.modal = null;
      rerender();
      refreshProfileMeta({ renderScope: 'main' });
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

  if (el.dataset.visionField) {
    const k = el.dataset.visionField;
    ui.vision[k] = k === 'totalGrams' ? Number(el.value) || 0 : el.value;
    return;
  }
  if (el.dataset.uiInput) {
    const key = el.dataset.uiInput;
    ui[key] = key === 'foodGrams' ? Number(el.value) : el.value;
    if (key === 'exSearch') ui.exLimit = 36;
    if (key === 'recSearch' || key === 'recFridge') ui.recLimit = 36;
    const applyInputRender = () => {
      const curEl = document.querySelector(`[data-ui-input="${key}"]`);
      const caret = curEl?.selectionStart;
      rerender({ scope: ui.modal ? 'modal' : 'main' });
      const restored = document.querySelector(`[data-ui-input="${key}"]`);
      if (restored && typeof restored.focus === 'function') {
        restored.focus();
        if (typeof caret === 'number' && restored.type !== 'number') {
          try { restored.setSelectionRange(caret, caret); } catch {}
        }
      }
    };
    if (key === 'exSearch' || key === 'recSearch' || key === 'recFridge' || key === 'foodSearch' || key === 'kbSearch') {
      clearTimeout(searchInputTimer);
      searchInputTimer = setTimeout(applyInputRender, 110);
    } else {
      applyInputRender();
    }
  }
});

window.addEventListener('scroll', syncHeaderScrolled, { passive: true });
window.addEventListener('pagehide', flushPendingSave);
document.addEventListener('visibilitychange', () => {
  if (document.hidden) flushPendingSave();
  else activeWorkout.syncWakeLockOnVisibility();
});
window.matchMedia?.('(prefers-color-scheme: dark)').addEventListener?.('change', () => {
  if (state.settings.themeMode === 'system') applyTheme('system');
});

async function sendAIChat(text) {
  state.aiMessages.push({ isUser: true, text });
  let reply = null;

  const base = (state.settings.aiBackendURL || '').trim().replace(/\/+$/, '');
  if (base.toLowerCase().startsWith('https://') || base.toLowerCase().startsWith('http://127.0.0.1') || base.toLowerCase().startsWith('http://localhost')) {
    try {
      const chatUrl = base.endsWith('/chat') || base.endsWith('/api/ai/chat') ? base : `${base}/api/ai/chat`;
      const headers = { 'Content-Type': 'application/json' };
      if (state.settings.aiToken) headers.Authorization = `Bearer ${state.settings.aiToken}`;
      const res = await fetch(chatUrl, {
        method: 'POST',
        headers,
        body: JSON.stringify({
          message: text,
          consentGranted: Boolean(state.settings.shareTrainingDataWithAI),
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
      recipes: [...(state.customRecipes || []), ...seed.recipes],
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
