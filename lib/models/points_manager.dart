import '../models/rating_manager.dart';

class PointsManager {
  // Ключ для хранения общего количества баллов в SharedPreferences
  static const String prefsKey = 'scanned_points_total';

  /// Метод принимает текущий рейтинг и возвращает количество баллов
  static int calculatePoints(double rating) {
    if (rating >= 4.0 && rating <= 5.0) {
      return 100;
    } else if (rating >= 3.5 && rating < 4.0) {
      return 80;
    } else if (rating >= 3.0 && rating < 3.5) {
      return 50;
    } else if (rating >= 2.0 && rating < 3.0) {
      return 30;
    } else {
      return 10;
    }
  }
}