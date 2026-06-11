import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class HistoryItem {
  final String id;          // уникальный идентификатор
  final String barcode;
  final String productName;
  final String composition;
  final DateTime timestamp;
  final List<String> scannedByUsers;

  HistoryItem({
    required this.id,
    required this.barcode,
    required this.productName,
    required this.composition,
    required this.timestamp,
    required this.scannedByUsers,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'barcode': barcode,
      'productName': productName,
      'composition': composition,
      'timestamp': timestamp.toIso8601String(),
      'scannedByUsers': scannedByUsers,
    };
  }

  factory HistoryItem.fromMap(Map<String, dynamic> map) {
    // Для старых записей, где нет id, генерируем на основе timestamp
    final String id = map['id'] ?? 
        (map['timestamp'] != null 
            ? DateTime.parse(map['timestamp']).millisecondsSinceEpoch.toString()
            : DateTime.now().millisecondsSinceEpoch.toString());
    return HistoryItem(
      id: id,
      barcode: map['barcode'] ?? '',
      productName: map['productName'] ?? 'Неизвестный продукт',
      composition: map['composition'] ?? '',
      timestamp: DateTime.parse(map['timestamp'] ?? DateTime.now().toIso8601String()),
      scannedByUsers: List<String>.from(map['scannedByUsers'] ?? []),
    );
  }
}

class HistoryManager {
  static const String _kHistoryKey = 'scanned_history';
  static const String _kProductsKey = 'products_catalog';

  final List<HistoryItem> _historyItems = [];
  final Map<String, Map<String, String>> _productsCatalog = {}; // barcode -> {name, composition}

  static final HistoryManager _instance = HistoryManager._internal();
  factory HistoryManager() => _instance;
  HistoryManager._internal();

  List<HistoryItem> get items => List.unmodifiable(_historyItems);

  Future<void> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final String? historyJson = prefs.getString(_kHistoryKey);
    if (historyJson != null) {
      _historyItems.clear();
      final List<dynamic> decodedList = jsonDecode(historyJson);
      for (var item in decodedList) {
        _historyItems.add(HistoryItem.fromMap(item));
      }
      _historyItems.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }

    final String? productsJson = prefs.getString(_kProductsKey);
    if (productsJson != null) {
      _productsCatalog.clear();
      final Map<String, dynamic> decoded = jsonDecode(productsJson);
      decoded.forEach((barcode, data) {
        _productsCatalog[barcode] = {
          'name': data['name'] ?? '',
          'composition': data['composition'] ?? '',
        };
      });
    }
  }

  Future<void> _saveCatalog() async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> toSave = {};
    _productsCatalog.forEach((barcode, data) {
      toSave[barcode] = data;
    });
    await prefs.setString(_kProductsKey, jsonEncode(toSave));
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final List<Map<String, dynamic>> mapList = _historyItems.map((item) => item.toMap()).toList();
    await prefs.setString(_kHistoryKey, jsonEncode(mapList));
  }

  Map<String, String>? findProductByBarcode(String barcode) {
    return _productsCatalog[barcode];
  }

  Future<void> addProductToCatalog(String barcode, String name, String composition) async {
    _productsCatalog[barcode] = {'name': name, 'composition': composition};
    await _saveCatalog();
  }

  // Добавление записи в историю сканирований
  Future<void> addScanRecord(String barcode, List<String> userNames) async {
    final product = _productsCatalog[barcode];
    if (product == null) {
      throw Exception('Товар с barcode $barcode не найден в каталоге');
    }
    final newItem = HistoryItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      barcode: barcode,
      productName: product['name']!,
      composition: product['composition']!,
      timestamp: DateTime.now(),
      scannedByUsers: userNames,
    );
    _historyItems.insert(0, newItem);
    await _saveHistory();
  }

  // Удаление одной записи по id
  Future<void> removeRecord(String id) async {
    _historyItems.removeWhere((item) => item.id == id);
    await _saveHistory();
  }

  // Очистка всей истории (записи остаются в каталоге)
  Future<void> clearHistory() async {
    _historyItems.clear();
    await _saveHistory();
  }

  // Полная очистка (история + каталог)
  Future<void> clearAllData() async {
    _historyItems.clear();
    _productsCatalog.clear();
    await _saveHistory();
    await _saveCatalog();
  }
  
  List<Map<String, String>> getAllProducts() {
    return _productsCatalog.entries.map((entry) => {
      'barcode': entry.key,
      'name': entry.value['name'] ?? '',
      'composition': entry.value['composition'] ?? '',
    }).toList();
  }

  // Удалить продукт из каталога по штрих-коду (если нет ссылок в истории – удаляем; историю не трогаем)
  Future<void> removeProductFromCatalog(String barcode) async {
    _productsCatalog.remove(barcode);
    await _saveCatalog();
  }
}