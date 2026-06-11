import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'rating_manager.dart';

class _User {
  String name;
  List<String> allergenGroups;
  List<String> customTriggers;
  int? age;
  int colorValue;
  String? avatarPath;
  double rating;

  // Новые поля для хранения суммы оценок и их количества
  double ratingSum;
  int scanCount;

  _User({
    required this.name,
    required this.allergenGroups,
    required this.customTriggers,
    this.age,
    required this.colorValue,
    this.avatarPath,
    this.rating = RatingManager.minRating,
    this.ratingSum = 0.0,
    this.scanCount = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'allergenGroups': allergenGroups,
      'customTriggers': customTriggers,
      'age': age,
      'colorValue': colorValue,
      'avatarPath': avatarPath,
      'rating': rating,
      'ratingSum': ratingSum,
      'scanCount': scanCount,
    };
  }

  factory _User.fromMap(Map<String, dynamic> map) {
    double savedSum = (map['ratingSum'] ?? 0.0).toDouble();
    int savedCount = map['scanCount'] ?? 0;

    return _User(
      name: map['name'] ?? '',
      allergenGroups: List<String>.from(map['allergenGroups'] ?? []),
      customTriggers: List<String>.from(map['customTriggers'] ?? []),
      age: map['age'],
      colorValue: map['colorValue'] ?? 4281224244,
      avatarPath: map['avatarPath'],
      ratingSum: savedSum,
      scanCount: savedCount,
      // Если в памяти есть сохраненный готовый рейтинг, берем его, иначе рассчитываем среднее
      rating: map['rating'] != null
          ? (map['rating']).toDouble()
          : RatingManager.calculateAverage(savedSum, savedCount),
    );
  }
}

class UserManager {
  UserManager._internal() {
    _admin = _User(
      name: 'Админ',
      allergenGroups: [],
      customTriggers: [],
      age: 25,
      colorValue: 4282717714,
      rating: RatingManager.minRating,
      ratingSum: 0.0,
      scanCount: 0,
    );
  }

  static final UserManager _instance = UserManager._internal();
  factory UserManager() => _instance;

  late _User _admin;
  final List<_User> _users = [];

  static const String _kAdminKey = 'saved_admin_user';
  static const String _kUsersKey = 'saved_dynamic_users';

  int get usersCount => _users.length;

  Map<String, dynamic> getAdminData() => _admin.toMap();
  Map<String, dynamic> getUserData(int index) => _users[index].toMap();

  List<Map<String, dynamic>> getUsersAsMapList() {
    final List<Map<String, dynamic>> list = [];
    for (int i = 0; i < _users.length; i++) {
      list.add({
        'id': 'user_$i',
        'name': _users[i].name,
        'allergenGroups': _users[i].allergenGroups,
        'customTriggers': _users[i].customTriggers,
        'age': _users[i].age,
        'colorValue': _users[i].colorValue,
        'avatarPath': _users[i].avatarPath,
        'rating': _users[i].rating, // Передаем рейтинг для отображения в ленте пользователей
      });
    }
    return list;
  }

  Map<String, dynamic> getAllDataPackage() {
    return {
      'admin': _admin.toMap(),
      'users': _users.map((u) => u.toMap()).toList(),
    };
  }

  // Обновленный метод обработки оценки сканирования
  void processAdminScanRating(double qualityScore) {
    // 1. Прибавляем новую оценку к общей сумме
    _admin.ratingSum += qualityScore;

    // 2. Увеличиваем счетчик сканирований на 1
    _admin.scanCount += 1;

    // 3. Высчитываем среднее арифметическое через статический метод RatingManager
    _admin.rating = RatingManager.calculateAverage(_admin.ratingSum, _admin.scanCount);

    // 4. Сохраняем обновленные данные в SharedPreferences
    saveData();
  }

  void updateAdmin({
    required String name,
    required List<String> allergenGroups,
    required List<String> customTriggers,
    int? age,
    required int colorValue,
    String? avatarPath,
  }) {
    _admin.name = name;
    _admin.allergenGroups = allergenGroups;
    _admin.customTriggers = customTriggers;
    _admin.age = age;
    _admin.colorValue = colorValue;
    _admin.avatarPath = avatarPath;
    saveData();
  }

  void addUser({
    required String name,
    required List<String> allergenGroups,
    required List<String> customTriggers,
    int? age,
    required int colorValue,
    String? avatarPath,
  }) {
    _users.add(_User(
      name: name,
      allergenGroups: allergenGroups,
      customTriggers: customTriggers,
      age: age,
      colorValue: colorValue,
      avatarPath: avatarPath,
      rating: RatingManager.minRating,
      ratingSum: 0.0,
      scanCount: 0,
    ));
    saveData();
  }

  void updateUser(int index, {
    required String name,
    required List<String> allergenGroups,
    required List<String> customTriggers,
    int? age,
    required int colorValue,
    String? avatarPath,
  }) {
    if (index >= 0 && index < _users.length) {
      _users[index].name = name;
      _users[index].allergenGroups = allergenGroups;
      _users[index].customTriggers = customTriggers;
      _users[index].age = age;
      _users[index].colorValue = colorValue;
      _users[index].avatarPath = avatarPath;
      saveData();
    }
  }

  void removeUser(int index) {
    if (index >= 0 && index < _users.length) {
      _users.removeAt(index);
      saveData();
    }
  }

  Future<void> loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? adminJson = prefs.getString(_kAdminKey);
    if (adminJson != null) {
      _admin = _User.fromMap(jsonDecode(adminJson));
    }
    final String? usersJson = prefs.getString(_kUsersKey);
    if (usersJson != null) {
      _users.clear();
      final List<dynamic> decodedList = jsonDecode(usersJson);
      for (var item in decodedList) {
        _users.add(_User.fromMap(item));
      }
    }
  }

  Future<void> saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAdminKey, jsonEncode(_admin.toMap()));
    final List<Map<String, dynamic>> usersMapList = _users.map((u) => u.toMap()).toList();
    await prefs.setString(_kUsersKey, jsonEncode(usersMapList));
  }
}