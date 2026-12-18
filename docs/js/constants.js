export const MUSCLE_GROUPS = {
  chest: { name: 'Грудные мышцы', short: 'Грудь', large: true },
  lats: { name: 'Широчайшие мышцы спины', short: 'Широчайшие', large: true },
  upperBack: { name: 'Верхняя часть спины', short: 'Верх спины', large: true },
  frontDelts: { name: 'Передние дельты', short: 'Передн. дельты', large: false },
  sideDelts: { name: 'Средние дельты', short: 'Средн. дельты', large: false },
  rearDelts: { name: 'Задние дельты', short: 'Задн. дельты', large: false },
  biceps: { name: 'Бицепс', short: 'Бицепс', large: false },
  triceps: { name: 'Трицепс', short: 'Трицепс', large: false },
  forearms: { name: 'Предплечья', short: 'Предплечья', large: false },
  quads: { name: 'Квадрицепс', short: 'Квадрицепс', large: true },
  hamstrings: { name: 'Бицепс бедра', short: 'Бицепс бедра', large: true },
  glutes: { name: 'Ягодичные мышцы', short: 'Ягодицы', large: true },
  calves: { name: 'Икроножные мышцы', short: 'Икры', large: false },
  abs: { name: 'Мышцы живота', short: 'Пресс', large: false },
  core: { name: 'Мышцы кора', short: 'Кор', large: false }
};

export const EQUIPMENT_LIST = {
  barbell: { name: 'Штанга', stepKg: 2.5 },
  dumbbell: { name: 'Гантели', stepKg: 2.0 },
  machine: { name: 'Тренажёры', stepKg: 5.0 },
  cable: { name: 'Блочные тренажёры', stepKg: 2.5 },
  pullUpBar: { name: 'Турник', stepKg: 2.5 },
  dipBars: { name: 'Брусья', stepKg: 2.5 },
  bodyweight: { name: 'Собственный вес', stepKg: 0.0 },
  resistanceBand: { name: 'Эспандеры', stepKg: 0.0 }
};

export const MOVEMENT_PATTERNS = {
  horizontalPush: 'Горизонтальный жим',
  verticalPush: 'Вертикальный жим',
  horizontalPull: 'Горизонтальная тяга',
  verticalPull: 'Вертикальная тяга',
  quadDominant: 'Коленно-доминантное',
  hipHinge: 'Тазово-доминантное',
  armFlexion: 'Сгибание рук',
  armExtension: 'Разгибание рук',
  shoulderIsolation: 'Изоляция дельт',
  calfRaise: 'Подъём на носки',
  coreFlexion: 'Сгибание корпуса',
  coreStability: 'Стабилизация кора',
  gluteIsolation: 'Изоляция ягодичных',
  carry: 'Переноска веса'
};

export const EXPERIENCE_LEVELS = {
  beginner: { name: 'Новичок', desc: 'Менее 6 месяцев регулярных силовых тренировок', rank: 0 },
  intermediate: { name: 'Средний', desc: 'От 6 месяцев до 2 лет системного тренинга', rank: 1 },
  advanced: { name: 'Продвинутый', desc: 'Более 2 лет опыта и стабильной техники', rank: 2 }
};

export const TRAINING_GOALS = {
  hypertrophy: 'Набор мышечной массы',
  strength: 'Увеличение силовых показателей',
  generalFitness: 'Улучшение общей физической подготовки',
  maintenance: 'Поддержание спортивной формы',
  endurance: 'Улучшение выносливости',
  returnAfterBreak: 'Возвращение к тренировкам после перерыва',
  bodyRecomposition: 'Изменение состава тела (18+)',
  powerbuilding: 'Сила + гипертрофия'
};

export function availableGoalsForAge(age) {
  const base = ['hypertrophy', 'strength', 'generalFitness', 'maintenance', 'endurance', 'returnAfterBreak'];
  if (Number(age) >= 18) base.push('bodyRecomposition');
  return base;
}

export const SPLIT_TYPES = {
  fullBody: 'Full Body (всё тело)',
  upperLower: 'Upper / Lower (Верх / Низ)',
  pushPullLegs: 'Push / Pull / Legs',
  broSplit: 'Классический сплит по мышцам',
  strengthFocus: 'Силовая программа',
  hypertrophyFocus: 'Программа на гипертрофию',
  combined: 'Комбинированная программа',
  custom: 'Индивидуальная программа'
};

export const PERIODIZATION_TYPES = {
  linear: 'Линейная периодизация',
  undulating: 'Волнообразная периодизация',
  block: 'Блочная периодизация',
  strengthCycle: 'Силовой цикл',
  hypertrophyCycle: 'Цикл гипертрофии',
  deload: 'Разгрузочная неделя'
};

export const PROGRESSION_MODES = {
  doubleProgression: 'Двойная прогрессия (повторы → вес)',
  linearWeight: 'Линейное добавление веса',
  conservativeRIR: 'Щадящая по запасу (RIR)',
  customStep: 'Свой шаг изменения веса'
};

export const RECOVERY_LEVELS = {
  low: 'Пониженное (стресс / мало сна)',
  normal: 'Нормальное',
  high: 'Высокое (отличный сон и режим)'
};

export const ACTIVITY_LEVELS = {
  sedentary: { name: 'Сидячий образ жизни + зал', mult: 1.32 },
  light: { name: 'Умеренная бытовая активность', mult: 1.45 },
  moderate: { name: 'Средняя активность (7–10 тыс. шагов)', mult: 1.55 },
  active: { name: 'Высокая активность (10+ тыс. шагов)', mult: 1.68 },
  veryActive: { name: 'Очень высокая нагрузка', mult: 1.80 }
};

export const INJURY_LIMITATIONS = {
  lowerBack: 'Ограничения по пояснице',
  shoulders: 'Ограничения по плечевым суставам',
  knees: 'Ограничения по коленным суставам',
  wrists: 'Дискомфорт в запястьях',
  elbows: 'Дискомфорт в локтевых суставах'
};

export const DAYS_OF_WEEK = [
  { id: 'mon', short: 'Пн', full: 'Понедельник', jsDay: 1 },
  { id: 'tue', short: 'Вт', full: 'Вторник', jsDay: 2 },
  { id: 'wed', short: 'Ср', full: 'Среда', jsDay: 3 },
  { id: 'thu', short: 'Чт', full: 'Четверг', jsDay: 4 },
  { id: 'fri', short: 'Пт', full: 'Пятница', jsDay: 5 },
  { id: 'sat', short: 'Сб', full: 'Суббота', jsDay: 6 },
  { id: 'sun', short: 'Вс', full: 'Воскресенье', jsDay: 0 }
];

export const MEAL_SLOTS = {
  breakfast: 'Завтрак',
  lunch: 'Обед',
  dinner: 'Ужин',
  snack: 'Перекус'
};

export const RECIPE_CATEGORIES = {
  breakfast: 'Завтраки',
  lunch: 'Обеды',
  dinner: 'Ужины',
  snack: 'Перекусы',
  meat: 'Мясные блюда',
  fishSeafood: 'Рыба и морепродукты',
  salad: 'Салаты',
  soup: 'Супы',
  pasta: 'Паста',
  sideDish: 'Гарниры',
  bakery: 'Выпечка',
  dessert: 'Десерты',
  asian: 'Азиатская кухня',
  european: 'Европейская кухня',
  russian: 'Русская кухня',
  highProtein: 'Высокий белок',
  homeStyle: 'Домашняя еда',
  fastFood: 'Фастфуд',
  drinks: 'Напитки и коктейли',
  quickBudget: 'Быстрые и бюджетные',
  // Legacy filter aliases kept for existing presets/saved states
  simple: 'Простые',
  budget: 'Бюджетные',
  mealPrep: 'Заранее (Meal Prep)',
  meatless: 'Без мяса',
  smoothie: 'Смузи и коктейли'
};

export const FEATURED_RECIPE_CATEGORIES = [
  'breakfast', 'lunch', 'dinner', 'snack',
  'meat', 'fishSeafood', 'salad', 'soup',
  'pasta', 'sideDish', 'bakery', 'dessert',
  'asian', 'european', 'russian', 'highProtein',
  'homeStyle', 'fastFood', 'drinks', 'quickBudget'
];

export const ALLERGENS = {
  dairy: 'Молочные продукты',
  eggs: 'Яйца',
  gluten: 'Глютен',
  fish: 'Рыба',
  shellfish: 'Морепродукты',
  peanuts: 'Арахис',
  treeNuts: 'Орехи',
  soy: 'Соя',
  sesame: 'Кунжут'
};

export const DIETARY_PREFERENCES = {
  balanced: 'Сбалансированное',
  vegetarian: 'Вегетарианское',
  vegan: 'Веганское',
  glutenFree: 'Без глютена',
  lactoseFree: 'Без лактозы',
  highProtein: 'Повышенный белок'
};

export const BUDGET_TIERS = {
  budget: { name: 'Бюджетный', rank: 0 },
  standard: { name: 'Стандартный', rank: 1 },
  premium: { name: 'Расширенный', rank: 2 }
};

export const APP_VERSION = '2.4.0';
export const SCHEMA_VERSION = 2;

export const GENDERS = {
  notSpecified: 'Не указывать',
  male: 'Мужской',
  female: 'Женский'
};
