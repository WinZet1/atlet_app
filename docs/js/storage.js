const STORAGE_KEY = 'atlet_pwa_state_v1';

export function defaultProfile() {
  return {
    name: 'Атлет',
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
    aiBackendURL: '',
    aiToken: '',
    enableWorkoutReminders: true,
    enableRestSound: true,
    hideInstallBanner: false
  };
}

export function defaultUserState() {
  return {
    schemaVersion: 1,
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
    savedMealPlans: [],
    shoppingList: [],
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
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return defaultUserState();
    const parsed = JSON.parse(raw);
    const base = defaultUserState();
    return {
      ...base,
      ...parsed,
      profile: { ...base.profile, ...(parsed.profile || {}) },
      settings: { ...base.settings, ...(parsed.settings || {}) }
    };
  } catch {
    return defaultUserState();
  }
}

export function saveUserState(state) {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch (err) {
    console.warn('Не удалось сохранить состояние в localStorage:', err);
  }
}

export function applyTheme(themeMode) {
  document.documentElement.setAttribute('data-theme', themeMode || 'system');
}

export function exportFullBackupJSON(state) {
  const payload = {
    schemaVersion: 1,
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
  const base = defaultUserState();
  return {
    ...base,
    ...parsed,
    profile: { ...base.profile, ...parsed.profile, hasCompletedOnboarding: true },
    settings: { ...base.settings, ...(parsed.settings || {}) }
  };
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
