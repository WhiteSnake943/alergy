// allergen_checker.dart
import 'allergen_presets.dart';

/// Результат проверки продукта
class AllergenCheckResult {
  final List<String> foundAllergens;
  final bool safe;
  final String verdict;

  AllergenCheckResult({required this.foundAllergens, required this.safe})
      : verdict = safe ? "Можно употреблять" : "Нельзя употреблять (обнаружены аллергены)";
}

/// Модуль для проверки состава продукта на аллергены
class AllergenChecker {
  /// Преобразует выбранные группы аллергенов и кастомные триггеры в плоский список ключевых слов.
  /// Использует данные из AllergenPresets.groups.
  static List<String> expandAllergens(
    List<String> allergenGroups,
    List<String> customTriggers,
  ) {
    final Set<String> expanded = {};
    for (final group in allergenGroups) {
      final keywords = AllergenPresets.groups[group];
      if (keywords != null) {
        expanded.addAll(keywords.map((e) => e.toLowerCase()));
      }
    }
    for (final trigger in customTriggers) {
      expanded.add(trigger.toLowerCase());
    }
    return expanded.toList();
  }

  /// Нормализует текст и разбивает на токены (слова + биграммы).
  static List<String> _tokenize(String text) {
    // Приводим к нижнему регистру, убираем пунктуацию, оставляем буквы, цифры, дефисы и пробелы
    String normalized = text.toLowerCase();
    normalized = normalized.replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), ' ');
    final words = normalized.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final Set<String> tokens = {};
    tokens.addAll(words);
    // Добавляем биграммы (два слова подряд)
    for (int i = 0; i < words.length - 1; i++) {
      tokens.add('${words[i]} ${words[i + 1]}');
    }
    return tokens.toList();
  }

  /// Проверяет текст состава на наличие аллергенов.
  /// [productText] – распознанный текст состава продукта.
  /// [allergenKeywords] – список ключевых слов для поиска (полученный через expandAllergens).
  static AllergenCheckResult checkProduct(
    String productText,
    List<String> allergenKeywords,
  ) {
    final tokens = _tokenize(productText);
    final Set<String> found = {};

    for (final keyword in allergenKeywords) {
      final kw = keyword.toLowerCase();
      for (final token in tokens) {
        if (token.contains(kw) || kw.contains(token)) {
          found.add(keyword);
          break;
        }
      }
    }

    return AllergenCheckResult(
      foundAllergens: found.toList(),
      safe: found.isEmpty,
    );
  }
}