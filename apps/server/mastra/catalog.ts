import catalog from './catalog.json' with { type: 'json' };
import { checkFoods } from './kitchen.js';

export const catalogVersion = 'phone-v1';

export function chatCatalog(allergens: string[]) {
  return catalog.map((dish) => {
    let eligible = true;
    try {
      checkFoods([dish.name, dish.zh, dish.ingredients, dish.allergens], allergens);
    } catch {
      eligible = false;
    }
    return { ...dish, eligible };
  });
}

export function localCard(dish: ReturnType<typeof chatCatalog>[number]) {
  if (!dish.eligible) throw new Error('Excluded recipe');
  return {
    id: dish.id,
    name: dish.name,
    englishName: dish.name,
    difficulty: dish.difficulty,
    servings: dish.servings,
    estimatedTimeMinutes: dish.minutes,
    ingredients: dish.ingredients.map(([name, quantity]) => ({ name, quantity })),
  };
}
