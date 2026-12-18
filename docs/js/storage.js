import { APP_VERSION, SCHEMA_VERSION } from './constants.js';
import {
  loadOrMigrateRegistrySync,
  migrateUserState,
  saveActiveProfileSyncAndVault
} from './profileStore.js';

const STORAGE_KEY = 'atlet_pwa_state_v1';

export function defaultProfile() {
  return {
    name: 'Атлет',
    username: '',
    avatarColor: '#FF4528',
    createdAt: null,
    age: 25,
    gender: 'notSpecified',
    heightCm: 176,
    weightKg: 75,
    experienceLevel: 'beginner',
    fitnessLevel: 'beginner',
    trainingDaysPerWeek: 3,
    preferredDays: ['mon', 'wed', 'fri'],
    sessionDurationMinutes: 60,
    availableEquipment: ['barbell', 'dumbbell', 'machine', 'cable', 'bodyweight'],
    currentWorkingWeights: {},
    limitations: [],
    preferredExerciseIds: [],
    excludedExerciseIds: [],
    primaryGoal: 'hypertrophy',
    recoveryLevel: 'normal',
    activityLevel: 'moderate',
    dietaryPreferences: ['balanced'],
    allergies: [],
    mealCountPerDay: 4,
    budgetTier: 'standard',
    hasCompletedOnboarding: false
  };
}

export function defaultSettings() {
  return {
    themeMode: 'system',
    progressionMode: 'doubleProgression',
    customWeightStepKg: 2.5,
    showCaloriesForAdult: true,
    shareTrainingDataWithAI: false,
    allowFoodPhotoAI: false,
    visionMode: 'offline',
    allowVisionSelfLearning: true,
    saveVisionPhotoThumbnails: false,
    useEnsembleModel: true,
    usdaEnabled: true,
    aiBackendURL: '',
    aiToken: '',
    syncBackendURL: '',
    autoCloudSync: false,
    lastAppVersion: APP_VERSION,
    lastBackupAt: null,
    lastCloudSyncAt: null,
    enableWorkoutReminders: true,
    enableRestSound: true,
    hideInstallBanner: false
  };
}

export function defaultUserState() {
  return {
    schemaVersion: SCHEMA_VERSION,
    profile: defaultProfile(),
    settings: defaultSettings(),
    customExercises: [],
    favoriteExerciseIds: [],
    customPrograms: [],
    activeProgramId: null,
    cycleWeeksByProgram: {},
    sessions: [],
    activeDraft: null,
    personalRecords: [],
    customFoods: [],
    favoriteFoodIds: [],
    cachedRemoteFoods: [],
    nutritionEntries: [],
    waterByDay: {},
    favoriteRecipeIds: [],
    customRecipes: [],
    savedRecognizedDishes: [],
    savedMealPlans: [],
    shoppingList: [],
    fridgeItems: [],
    excludedIngredients: [],
    recentCookedRecipes: [],
    bodyMeasurements: [],
    aiMessages: [
      {
        isUser: false,
        text: 'Здравствуйте! Я спортивный консультант «Атлет» (работаю полностью офлайн). Задайте вопрос о технике, прогрессии весов, замене упражнений, программе или питании.'
      }
    ]
  };
}

export function loadUserState() {
  try {
    const { state } = loadOrMigrateRegistrySync(defaultUserState);
    return state;
  } catch {
    return defaultUserState();
  }
}

let pendingSaveTimer = null;
let pendingSaveState = null;

export function saveUserState(state) {
  clearTimeout(pendingSaveTimer);
  pendingSaveTimer = null;
  pendingSaveState = null;
  try {
    saveActiveProfileSyncAndVault(state);
  } catch (err) {
    console.warn('Не удалось сохранить состояние профиля:', err);
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch {}
  }
}

export function debouncedSaveUserState(state, delayMs = 250) {
  pendingSaveState = state;
  clearTimeout(pendingSaveTimer);
  pendingSaveTimer = setTimeout(() => {
    if (pendingSaveState) saveUserState(pendingSaveState);
  }, delayMs);
}

export function flushPendingSave() {
  if (pendingSaveState) {
    saveUserState(pendingSaveState);
  }
}

export function applyTheme(themeMode) {
  const mode = themeMode || 'system';
  document.documentElement.setAttribute('data-theme', mode);
  const prefersDark = typeof window !== 'undefined' && window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
  const isDark = mode === 'dark' || (mode === 'system' && prefersDark);
  const meta = document.getElementById('meta-theme-color');
  if (meta) {
    meta.setAttribute('content', isDark ? '#050608' : '#F2F3F7');
  }
}

export function exportFullBackupJSON(state) {
  const payload = {
    schemaVersion: SCHEMA_VERSION,
    appVersion: APP_VERSION,
    exportedAt: new Date().toISOString(),
    ...state
  };
  return JSON.stringify(payload, null, 2);
}

export function importFullBackupJSON(jsonText) {
  const parsed = JSON.parse(jsonText);
  if (!parsed || typeof parsed !== 'object' || !parsed.profile) {
    throw new Error('Некорректный формат файла резервной копии.');
  }
  const migrated = migrateUserState(parsed, defaultUserState);
  migrated.profile.hasCompletedOnboarding = true;
  return migrated;
}

export function downloadTextFile(filename, content) {
  const blob = new Blob([content], { type: 'application/json;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export async function shareOrDownloadBackupFile(filename, content) {
  try {
    if (typeof File !== 'undefined' && navigator.share && navigator.canShare) {
      const file = new File([content], filename, { type: 'application/json' });
      if (navigator.canShare({ files: [file] })) {
        await navigator.share({
          files: [file],
          title: 'Резервная копия профиля «Атлет»'
        });
        return 'shared';
      }
    }
  } catch (err) {
    if (err?.name === 'AbortError') return 'cancelled';
  }
  downloadTextFile(filename, content);
  return 'downloaded';
}
