import 'dart:convert';
import 'user_model.dart';
import 'profile_storage.dart';

class ProfileExporter {
  static String exportToJson(UserManager userManager) {
    final adminData = userManager.getAdminData();
    final usersList = userManager.getUsersAsMapList();

    final exportData = {
      'version': 1,
      'timestamp': DateTime.now().toIso8601String(),
      'admin': {
        'name': adminData['name'],
        'allergenGroups': adminData['allergenGroups'],
        'customTriggers': adminData['customTriggers'],
        'age': adminData['age'],
        'colorValue': adminData['colorValue'],
      },
      'users': usersList
          .map(
            (user) => {
              'name': user['name'],
              'allergenGroups': user['allergenGroups'],
              'customTriggers': user['customTriggers'],
              'age': user['age'],
              'colorValue': user['colorValue'],
            },
          )
          .toList(),
    };

    return jsonEncode(exportData);
  }

  static Future<void> importFromJson(
    String jsonString,
    UserManager userManager,
  ) async {
    // 1. Сохраняем текущий профиль (только если уникальный)
    await ProfileStorage.saveCurrentProfileIfUnique(userManager);

    final data = jsonDecode(jsonString);

    if (data['version'] != 1) {
      throw Exception('Unsupported profile version');
    }

    // Очищаем существующих пользователей
    final adminData = data['admin'];
    userManager.updateAdmin(
      name: adminData['name'],
      allergenGroups: List<String>.from(adminData['allergenGroups']),
      customTriggers: List<String>.from(adminData['customTriggers']),
      age: adminData['age'],
      colorValue: adminData['colorValue'],
      avatarPath: null,
    );

    // Удаляем всех существующих пользователей
    final currentUsersCount = userManager.usersCount;
    for (int i = currentUsersCount - 1; i >= 0; i--) {
      userManager.removeUser(i);
    }

    // Добавляем импортированных пользователей
    for (var userData in data['users']) {
      userManager.addUser(
        name: userData['name'],
        allergenGroups: List<String>.from(userData['allergenGroups']),
        customTriggers: List<String>.from(userData['customTriggers']),
        age: userData['age'],
        colorValue: userData['colorValue'],
        avatarPath: null,
      );
    }

    await userManager.saveData();
  }
}
