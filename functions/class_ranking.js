export function classPointsForGrade(bestStars = {}, grade) {
  return Object.entries(bestStars)
    .filter(([level, stars]) => level.startsWith(`g${grade}_`) && Number.isInteger(stars) && stars > 0 && stars <= 3)
    .reduce((sum, [, stars]) => sum + stars, 0);
}

