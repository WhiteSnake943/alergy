import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'user_model.dart';

class ProfileStorage {
  static const String profilesDirName = 'saved_profiles';

  static Future<Directory> getProfilesDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final profilesDir = Directory('${appDir.path}/$profilesDirName');
    if (!await profilesDir.exists()) {
      await profilesDir.create(recursive: true);
    }
    return profilesDir;
  }

  static bool _areProfilesEqual(
    Map<String, dynamic> profile1,
    Map<String, dynamic> profile2,
  ) {
    try {
      final admin1 = profile1['admin'] as Map<String, dynamic>;
      final admin2 = profile2['admin'] as Map<String, dynamic>;

      if (admin1['name'] != admin2['name']) return false;
      if (admin1['age'] != admin2['age']) return false;
      if (admin1['colorValue'] != admin2['colorValue']) return false;

      final groups1 = List<String>.from(admin1['allergenGroups'] ?? []);
      final groups2 = List<String>.from(admin2['allergenGroups'] ?? []);
      groups1.sort();
      groups2.sort();
      if (groups1.join(',') != groups2.join(',')) return false;

      final customs1 = List<String>.from(admin1['customTriggers'] ?? []);
      final customs2 = List<String>.from(admin2['customTriggers'] ?? []);
      customs1.sort();
      customs2.sort();
      if (customs1.join(',') != customs2.join(',')) return false;

      final users1 = List<Map<String, dynamic>>.from(profile1['users'] ?? []);
      final users2 = List<Map<String, dynamic>>.from(profile2['users'] ?? []);

      if (users1.length != users2.length) return false;

      if (users1.isEmpty && users2.isEmpty) return true;

      users1.sort(
        (a, b) => a['name'].toString().compareTo(b['name'].toString()),
      );
      users2.sort(
        (a, b) => a['name'].toString().compareTo(b['name'].toString()),
      );

      for (int i = 0; i < users1.length; i++) {
        final u1 = users1[i];
        final u2 = users2[i];

        if (u1['name'] != u2['name']) return false;
        if (u1['age'] != u2['age']) return false;
        if (u1['colorValue'] != u2['colorValue']) return false;

        final uGroups1 = List<String>.from(u1['allergenGroups'] ?? []);
        final uGroups2 = List<String>.from(u2['allergenGroups'] ?? []);
        uGroups1.sort();
        uGroups2.sort();
        if (uGroups1.join(',') != uGroups2.join(',')) return false;

        final uCustoms1 = List<String>.from(u1['customTriggers'] ?? []);
        final uCustoms2 = List<String>.from(u2['customTriggers'] ?? []);
        uCustoms1.sort();
        uCustoms2.sort();
        if (uCustoms1.join(',') != uCustoms2.join(',')) return false;
      }

      return true;
    } catch (e) {
      print('Ошибка сравнения профилей: $e');
      return false;
    }
  }

  static Future<bool> isProfileExists(
    Map<String, dynamic> newProfileData,
  ) async {
    try {
      final existingProfiles = await getSavedProfiles();

      for (var profile in existingProfiles) {
        if (_areProfilesEqual(newProfileData, profile['data'])) {
          return true;
        }
      }
      return false;
    } catch (e) {
      print('Ошибка проверки существования профиля: $e');
      return false;
    }
  }

  // НОВЫЙ МЕТОД: Сохранить профиль с пользовательским названием
  static Future<String?> saveCurrentProfileWithName(
    UserManager userManager,
    String profileName,
  ) async {
    try {
      final currentData = userManager.getAllDataPackage();

      // Проверяем, существует ли уже такой профиль (по содержимому)
      if (await isProfileExists(currentData)) {
        print('Профиль уже существует, сохранение пропущено');
        return null;
      }

      return await _saveProfileWithName(userManager, profileName);
    } catch (e) {
      print('Ошибка при сохранении профиля: $e');
      return null;
    }
  }

  // Внутренний метод сохранения с названием
  static Future<String> _saveProfileWithName(
    UserManager userManager,
    String profileName,
  ) async {
    final profilesDir = await getProfilesDir();
    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final profileId = 'profile_$timestamp';
    final profileFile = File('${profilesDir.path}/$profileId.json');

    final profileData = {
      'id': profileId,
      'name': profileName.isEmpty
          ? 'Профиль от ${_formatDate(DateTime.now())}'
          : profileName,
      'createdAt': DateTime.now().toIso8601String(),
      'data': userManager.getAllDataPackage(),
    };

    await profileFile.writeAsString(jsonEncode(profileData));
    return profileId;
  }

  // Старый метод для обратной совместимости
  static Future<String?> saveCurrentProfileIfUnique(
    UserManager userManager,
  ) async {
    try {
      final currentData = userManager.getAllDataPackage();

      if (await isProfileExists(currentData)) {
        print('Профиль уже существует, сохранение пропущено');
        return null;
      }

      return await saveCurrentProfile(userManager);
    } catch (e) {
      print('Ошибка при сохранении профиля: $e');
      return null;
    }
  }

  static Future<String> saveCurrentProfile(UserManager userManager) async {
    return await _saveProfileWithName(userManager, '');
  }

  static Future<List<Map<String, dynamic>>> getSavedProfiles() async {
    final profilesDir = await getProfilesDir();
    final files = await profilesDir.list().toList();
    final List<Map<String, dynamic>> profiles = [];

    for (var file in files) {
      if (file is File && file.path.endsWith('.json')) {
        try {
          final content = await file.readAsString();
          final profile = jsonDecode(content) as Map<String, dynamic>;
          profiles.add(profile);
        } catch (e) {
          print('Ошибка загрузки профиля: $e');
        }
      }
    }

    profiles.sort((a, b) {
      final dateA = DateTime.tryParse(a['createdAt'] ?? '');
      final dateB = DateTime.tryParse(b['createdAt'] ?? '');
      if (dateA == null || dateB == null) return 0;
      return dateB.compareTo(dateA);
    });

    return profiles;
  }

  static Future<void> applyProfile(
    UserManager userManager,
    Map<String, dynamic> profile,
  ) async {
    await saveCurrentProfileIfUnique(userManager);

    final data = profile['data'];

    final adminData = data['admin'];
    userManager.updateAdmin(
      name: adminData['name'],
      allergenGroups: List<String>.from(adminData['allergenGroups'] ?? []),
      customTriggers: List<String>.from(adminData['customTriggers'] ?? []),
      age: adminData['age'],
      colorValue: adminData['colorValue'],
      avatarPath: adminData['avatarPath'],
    );

    final currentUsersCount = userManager.usersCount;
    for (int i = currentUsersCount - 1; i >= 0; i--) {
      userManager.removeUser(i);
    }

    final usersList = List<Map<String, dynamic>>.from(data['users'] ?? []);
    for (var userData in usersList) {
      userManager.addUser(
        name: userData['name'],
        allergenGroups: List<String>.from(userData['allergenGroups'] ?? []),
        customTriggers: List<String>.from(userData['customTriggers'] ?? []),
        age: userData['age'],
        colorValue: userData['colorValue'],
        avatarPath: userData['avatarPath'],
      );
    }

    await userManager.saveData();
  }

  static Future<void> deleteProfile(String profileId) async {
    final profilesDir = await getProfilesDir();
    final profileFile = File('${profilesDir.path}/$profileId.json');
    if (await profileFile.exists()) {
      await profileFile.delete();
    }
  }

  static String _formatDate(DateTime date) {
    return '${date.day}.${date.month}.${date.year} ${date.hour}:${date.minute}';
  }
}
