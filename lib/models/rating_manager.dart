class RatingManager {
  static const double minRating = 1.0;
  static const double maxRating = 5.0;

  /// Статический метод для расчета среднего арифметического.
  /// Принимает общую сумму оценок и их количество.
  static double calculateAverage(double totalSum, int count) {
    if (count == 0) return minRating; // Если оценок еще нет, возвращаем минимальный

    double average = totalSum / count;

    // Ограничиваем диапазон от 1.0 до 5.0 на всякий случай
    if (average < minRating) return minRating;
    if (average > maxRating) return maxRating;

    return average;
  }
}