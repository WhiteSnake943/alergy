import 'package:flutter/material.dart';
import 'package:alergy/models/allergen_checker.dart';
import 'package:alergy/models/allergen_presets.dart';

class AllergenTestScreen extends StatefulWidget {
  @override
  _AllergenTestScreenState createState() => _AllergenTestScreenState();
}

class _AllergenTestScreenState extends State<AllergenTestScreen> {
  final TextEditingController _productController = TextEditingController();
  final TextEditingController _customTriggersController = TextEditingController();

  List<String> _selectedGroups = [];
  AllergenCheckResult? _result;

  // Список всех доступных групп (ключи из AllergenPresets.groups)
  List<String> get _availableGroups => AllergenPresets.groups.keys.toList();

  void _runCheck() {
    final productText = _productController.text.trim();
    if (productText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите состав продукта')),
      );
      return;
    }

    // Парсим кастомные триггеры (разделители: запятая, пробел, новая строка)
    final customTriggers = _customTriggersController.text
        .split(RegExp(r'[,\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // 1. Разворачиваем группы и кастомные слова в плоский список ключевых слов
    final allergenKeywords = AllergenChecker.expandAllergens(
      _selectedGroups,
      customTriggers,
    );

    // 2. Проверяем текст состава
    final result = AllergenChecker.checkProduct(productText, allergenKeywords);

    setState(() {
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Тест проверки аллергенов')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            // Поле ввода состава
            const Text('Состав продукта:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _productController,
              maxLines: 5,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Пример: мука пшеничная, яйцо, молоко, сахар...',
              ),
            ),
            const SizedBox(height: 20),

            // Выбор групп аллергенов (чекбоксы)
            const Text('Группы аллергенов:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              children: _availableGroups.map((group) {
                return FilterChip(
                  label: Text(group),
                  selected: _selectedGroups.contains(group),
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selectedGroups.add(group);
                      } else {
                        _selectedGroups.remove(group);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Кастомные триггеры (слова, которых нет в группах)
            const Text('Дополнительные слова (через запятую):', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _customTriggersController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'например: соевый лецитин, диоксид серы',
              ),
            ),
            const SizedBox(height: 24),

            // Кнопка запуска проверки
            ElevatedButton(
              onPressed: _runCheck,
              child: const Text('Проверить состав'),
            ),
            const SizedBox(height: 24),

            // Результат
            if (_result != null) ...[
              const Divider(),
              Text(
                'Результат: ${_result!.verdict}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _result!.safe ? Colors.green : Colors.red,
                ),
              ),
              const SizedBox(height: 8),
              if (_result!.foundAllergens.isNotEmpty)
                Text(
                  'Найденные аллергены: ${_result!.foundAllergens.join(', ')}',
                  style: const TextStyle(fontSize: 16),
                ),
            ],
          ],
        ),
      ),
    );
  }
}