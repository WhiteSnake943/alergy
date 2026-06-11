import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../models/rating_manager.dart';
import '../models/history_manager.dart';
import '../models/points_manager.dart';
import '../models/allergen_presets.dart';
import 'scanner_screen.dart';
import 'settings_screen.dart';
import 'roulette_screen.dart';
import 'catalog_screen.dart';

class ActiveUser {
  final String id;
  final String name;
  final Color color;
  final Set<String> allergenKeywords;

  ActiveUser({
    required this.id,
    required this.name,
    required this.color,
    required this.allergenKeywords,
  });
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final UserManager _userManager = UserManager();
  final HistoryManager _historyManager = HistoryManager();
  bool isLoading = true;
  Map<String, dynamic> _permanentUser = {};
  List<Map<String, dynamic>> _dynamicUsers = [];
  Set<String> _selectedUserIds = {'admin'};
  bool _isDeleteMode = false;

  List<ActiveUser> _activeUsers = [];

  @override
  void initState() {
    super.initState();
    _loadAllAppState();
  }

  Future<void> _loadAllAppState() async {
    final prefs = await SharedPreferences.getInstance();
    await _userManager.loadData();
    await _historyManager.loadHistory();
    _syncUserDataStructure();

    final List<String>? savedSelection = prefs.getStringList('active_selected_user_ids');
    if (savedSelection != null && savedSelection.isNotEmpty) {
      final validIds = {'admin', ..._dynamicUsers.map((u) => u['id'] as String)};
      _selectedUserIds = savedSelection.where((id) => validIds.contains(id)).toSet();
    }

    if (_selectedUserIds.isEmpty) {
      _selectedUserIds.add('admin');
    }

    _updateActiveUsers();
    setState(() {
      isLoading = false;
    });
  }

  void _updateActiveUsers() {
    final List<ActiveUser> users = [];

    if (_selectedUserIds.contains('admin')) {
      final adminName = _permanentUser['name'] ?? 'Админ';
      final adminColor = Color(_permanentUser['colorValue'] ?? Colors.green.value);
      final adminAllergens = _getAllergenKeywordsForUser(
        allergenGroups: List<String>.from(_permanentUser['allergenGroups'] ?? []),
        customTriggers: List<String>.from(_permanentUser['customTriggers'] ?? []),
      );
      users.add(ActiveUser(
        id: 'admin',
        name: adminName,
        color: adminColor,
        allergenKeywords: adminAllergens,
      ));
    }

    for (var user in _dynamicUsers) {
      final userId = user['id'] as String;
      if (_selectedUserIds.contains(userId)) {
        final name = user['name'] ?? 'Пользователь';
        final color = Color(user['colorValue'] ?? Colors.blue.value);
        final allergenKeywords = _getAllergenKeywordsForUser(
          allergenGroups: List<String>.from(user['allergenGroups'] ?? []),
          customTriggers: List<String>.from(user['customTriggers'] ?? []),
        );
        users.add(ActiveUser(
          id: userId,
          name: name,
          color: color,
          allergenKeywords: allergenKeywords,
        ));
      }
    }

    _activeUsers = users;
  }

  Set<String> _getAllergenKeywordsForUser({
    required List<String> allergenGroups,
    required List<String> customTriggers,
  }) {
    final Set<String> keywords = {};
    for (String group in allergenGroups) {
      final groupWords = AllergenPresets.groups[group];
      if (groupWords != null) {
        keywords.addAll(groupWords.map((w) => w.toLowerCase()));
      }
    }
    keywords.addAll(customTriggers.map((t) => t.toLowerCase()));
    return keywords;
  }

  // Подсветка аллергенов в составе
    Widget _buildHighlightedComposition(String composition) {
      if (composition.isEmpty) return const SizedBox.shrink();

      final String lowerText = composition.toLowerCase();

      // Собираем для каждого ключевого слова цвета и имена пользователей
      final Map<String, Map<String, dynamic>> keywordData = {};
      for (final user in _activeUsers) {
        for (final keyword in user.allergenKeywords) {
          if (lowerText.contains(keyword)) {
            if (!keywordData.containsKey(keyword)) {
              keywordData[keyword] = {
                'colors': <Color>{},
                'userNames': <String>{},
              };
            }
            keywordData[keyword]!['colors'].add(user.color);
            keywordData[keyword]!['userNames'].add(user.name);
          }
        }
      }

      if (keywordData.isEmpty) {
        return Text(
          composition,
          style: const TextStyle(fontSize: 14, height: 1.3),
        );
      }

      // Создаём список вхождений
      final List<Map<String, dynamic>> matches = [];
      for (final entry in keywordData.entries) {
        final keyword = entry.key;
        final colors = (entry.value['colors'] as Set<Color>).toList();
        final userNames = (entry.value['userNames'] as Set<String>).toList();
        int start = 0;
        while (true) {
          int index = lowerText.indexOf(keyword, start);
          if (index == -1) break;
          matches.add({
            'start': index,
            'end': index + keyword.length,
            'keyword': keyword,
            'colors': colors,
            'userNames': userNames,
          });
          start = index + 1;
        }
      }

      // Сортируем по начальной позиции
      matches.sort((a, b) => a['start'].compareTo(b['start']));

      // Объединяем пересекающиеся диапазоны
      final List<Map<String, dynamic>> merged = [];
      for (final match in matches) {
        if (merged.isEmpty) {
          merged.add(match);
        } else {
          final last = merged.last;
          if (match['start'] <= last['end']) {
            // Расширяем диапазон
            last['end'] = match['end'] > last['end'] ? match['end'] : last['end'];
            // Объединяем цвета и имена
            final combinedColors = [...last['colors'], ...match['colors']];
            last['colors'] = combinedColors.toSet().toList();
            final combinedNames = [...last['userNames'], ...match['userNames']];
            last['userNames'] = combinedNames.toSet().toList();
          } else {
            merged.add(match);
          }
        }
      }

      final List<InlineSpan> spans = [];
      int currentPos = 0;

      for (final match in merged) {
        final start = match['start'];
        final end = match['end'];
        final colors = match['colors'] as List<Color>;
        final userNames = match['userNames'] as List<String>;
        final userCount = colors.length;

        // Обычный текст до аллергена
        if (currentPos < start) {
          spans.add(TextSpan(
            text: composition.substring(currentPos, start),
            style: const TextStyle(color: Colors.black87),
          ));
        }

        final String allergenText = composition.substring(start, end);

        if (userCount == 1) {
          // Один пользователь – цветной фон и текст
          spans.add(TextSpan(
            text: allergenText,
            style: TextStyle(
              backgroundColor: colors.first.withOpacity(0.3),
              color: colors.first,
              fontWeight: FontWeight.bold,
            ),
          ));
        } else {
          // Несколько пользователей – серый фон с Tooltip
          spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Tooltip(
              message: userNames.join(', '),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(128, 128, 128, 0.3),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                  child: Text(
                    allergenText,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ));
        }

        currentPos = end;
      }

      // Оставшийся текст
      if (currentPos < composition.length) {
        spans.add(TextSpan(
          text: composition.substring(currentPos),
          style: const TextStyle(color: Colors.black87),
        ));
      }

      return RichText(
        text: TextSpan(children: spans),
        softWrap: true,
      );
    }

  void _syncUserDataStructure() {
    _permanentUser = _userManager.getAdminData();
    _permanentUser['id'] = 'admin';
    _dynamicUsers = _userManager.getUsersAsMapList();

    final validIds = {'admin', ..._dynamicUsers.map((u) => u['id'] as String)};
    _selectedUserIds.retainAll(validIds);
    if (_selectedUserIds.isEmpty) {
      _selectedUserIds.add('admin');
    }
    _updateActiveUsers();
  }

  Future<void> _saveSelectionState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('active_selected_user_ids', _selectedUserIds.toList());
  }

  List<String> getActiveUserNames() {
    List<String> names = [];
    final activeIds = _selectedUserIds.isNotEmpty ? _selectedUserIds : {'admin'};

    if (activeIds.contains('admin')) {
      final String adminName = _permanentUser['name'] ?? 'Админ';
      names.add(adminName);
    }

    for (var user in _dynamicUsers) {
      final String id = user['id']?.toString() ?? '';
      if (activeIds.contains(id)) {
        final String userName = user['name'] ?? 'Пользователь';
        names.add(userName);
      }
    }

    if (names.isEmpty) {
      names.add('Админ');
    }
    return names;
  }

  void toggleUserSelection(String userId) {
    setState(() {
      if (_selectedUserIds.contains(userId)) {
        if (_selectedUserIds.length > 1) {
          _selectedUserIds.remove(userId);
        }
      } else {
        _selectedUserIds.add(userId);
      }
      _saveSelectionState();
      _updateActiveUsers();
    });
  }

  Future<void> _addPointsForScan() async {
    final prefs = await SharedPreferences.getInstance();
    int currentPoints = prefs.getInt(PointsManager.prefsKey) ?? 0;
    final double adminRating = (_permanentUser['rating'] ?? RatingManager.minRating).toDouble();
    int pointsToGive = PointsManager.calculatePoints(adminRating);
    await prefs.setInt(PointsManager.prefsKey, currentPoints + pointsToGive);
  }

  Future<void> openScanner() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ScannerScreen()),
    );

    if (result == null) return;
    final scanData = result as Map<String, dynamic>;

    final String barcode = scanData['barcode'];
    final String productName = scanData['name'];
    final String composition = scanData['composition'];
    final bool isNew = scanData['isNew'] ?? false;

    _syncUserDataStructure();
    await _addPointsForScan();
    final List<String> activeUsers = getActiveUserNames();

    try {
      await _historyManager.addScanRecord(barcode, activeUsers);
    } catch (e) {
      debugPrint("Ошибка добавления в историю: $e");
    }

    if (!isNew) {
      _showProductInfoDialog(productName, barcode, composition);
    }

    if (mounted) setState(() {});
  }

  void _showProductInfoDialog(String productName, String barcode, String composition) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(productName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Штрих-код: $barcode', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Состав:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(composition),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteHistoryItem(String id, String productName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить запись?'),
        content: Text('Вы уверены, что хотите удалить сканирование "$productName" из истории?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Удалить', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await _historyManager.removeRecord(id);
      setState(() {});
    }
  }

  void _toggleDeleteMode() {
    setState(() {
      _isDeleteMode = !_isDeleteMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Colors.green)),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Главная', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.green,
        actions: [
          IconButton(
            icon: Icon(_isDeleteMode ? Icons.close : Icons.delete_outline, color: Colors.white),
            tooltip: _isDeleteMode ? 'Выйти из режима удаления' : 'Удалить записи',
            onPressed: _toggleDeleteMode,
          ),
          IconButton(
            icon: const Icon(Icons.list_alt, color: Colors.white),
            tooltip: 'Мои продукты',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const CatalogScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.person_outline, color: Colors.white),
            tooltip: 'Управление пользователями',
            onPressed: () async {
              if (_isDeleteMode) _toggleDeleteMode();
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SettingsScreen(
                    adminData: _permanentUser,
                    initialUsersData: _dynamicUsers,
                  ),
                ),
              );
              setState(() {
                _syncUserDataStructure();
              });
              _saveSelectionState();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  color: Colors.white,
                  height: 135,
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      (() {
                        final bool isSelected = _selectedUserIds.contains('admin');
                        final userColor = Color(_permanentUser['colorValue'] ?? Colors.green.value);
                        final double currentRating = (_permanentUser['rating'] ?? RatingManager.minRating).toDouble();
                        return GestureDetector(
                          onTap: () => toggleUserSelection('admin'),
                          child: Padding(
                            padding: const EdgeInsets.only(right: 20.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: isSelected ? userColor : Colors.transparent, width: 3),
                                  ),
                                  child: CircleAvatar(
                                    radius: 28,
                                    backgroundColor: userColor,
                                    child: ClipOval(
                                      child: _permanentUser['avatarPath'] != null
                                          ? Image.file(
                                              File(_permanentUser['avatarPath']),
                                              width: 56,
                                              height: 56,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) => Text(
                                                _permanentUser['name'] != null && _permanentUser['name'].isNotEmpty
                                                    ? _permanentUser['name'][0].toUpperCase()
                                                    : 'А',
                                                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                              ),
                                            )
                                          : Text(
                                              _permanentUser['name'] != null && _permanentUser['name'].isNotEmpty
                                                  ? _permanentUser['name'][0].toUpperCase()
                                                  : 'А',
                                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                            ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _permanentUser['name'] ?? 'Админ',
                                  style: TextStyle(fontSize: 14, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                                ),
                                Text(
                                  currentRating.toStringAsFixed(1),
                                  style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        );
                      })(),
                      ..._dynamicUsers.map((user) {
                        final bool isSelected = _selectedUserIds.contains(user['id']);
                        final userColor = Color(user['colorValue'] ?? Colors.blue.value);
                        return GestureDetector(
                          onTap: () => toggleUserSelection(user['id']),
                          child: Padding(
                            padding: const EdgeInsets.only(right: 20.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: isSelected ? userColor : Colors.transparent, width: 3),
                                  ),
                                  child: CircleAvatar(
                                    radius: 28,
                                    backgroundColor: userColor,
                                    child: ClipOval(
                                      child: user['avatarPath'] != null
                                          ? Image.file(
                                              File(user['avatarPath']),
                                              width: 56,
                                              height: 56,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) => Text(
                                                user['name'] != null && user['name'].isNotEmpty ? user['name'][0].toUpperCase() : 'У',
                                                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                              ),
                                            )
                                          : Text(
                                              user['name'] != null && user['name'].isNotEmpty ? user['name'][0].toUpperCase() : 'У',
                                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                            ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  user['name'] ?? 'Пользователь',
                                  style: TextStyle(fontSize: 14, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const Divider(height: 1),

                const Padding(
                  padding: EdgeInsets.only(left: 16.0, top: 12.0, bottom: 8.0),
                  child: Text(
                    'История сканирования',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                ),

                Expanded(
                  child: _historyManager.items.isEmpty
                      ? const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.qr_code_scanner, size: 64, color: Colors.grey),
                              SizedBox(height: 12),
                              Text('История пуста', style: TextStyle(color: Colors.grey, fontSize: 16)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(left: 12, right: 12, bottom: 100),
                          itemCount: _historyManager.items.length,
                          itemBuilder: (context, index) {
                            final item = _historyManager.items[index];
                            final String timeStr = "${item.timestamp.hour.toString().padLeft(2, '0')}:${item.timestamp.minute.toString().padLeft(2, '0')}";
                            final String dateStr = "${item.timestamp.day.toString().padLeft(2, '0')}.${item.timestamp.month.toString().padLeft(2, '0')}.${item.timestamp.year}";

                            Widget trailing;
                            if (_isDeleteMode) {
                              trailing = IconButton(
                                icon: const Icon(Icons.delete_forever, color: Colors.red),
                                onPressed: () => _deleteHistoryItem(item.id, item.productName),
                                tooltip: 'Удалить запись',
                              );
                            } else {
                              trailing = Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(timeStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                  Text(dateStr, style: const TextStyle(color: Colors.grey, fontSize: 10)),
                                ],
                              );
                            }

                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              elevation: 1,
                              child: ExpansionTile(
                                leading: const CircleAvatar(
                                  backgroundColor: Colors.green,
                                  child: Icon(Icons.center_focus_weak, color: Colors.white),
                                ),
                                title: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.productName,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                    Text(
                                      'Штрих-код: ${item.barcode}',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                                    ),
                                  ],
                                ),
                                subtitle: Text(
                                  "Кто: ${item.scannedByUsers.join(', ')}",
                                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                                ),
                                trailing: trailing,
                                children: [
                                  if (item.composition.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.all(12.0),
                                      child: Container(
                                        alignment: Alignment.centerLeft,
                                        child: _buildHighlightedComposition(item.composition),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            bottom: 20,
            child: SizedBox(
              width: 70,
              height: 70,
              child: FloatingActionButton(
                heroTag: 'roulette_btn',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const RouletteScreen()),
                  );
                },
                backgroundColor: Colors.orange,
                shape: const CircleBorder(),
                elevation: 6,
                child: const Icon(Icons.casino_outlined, size: 35, color: Colors.white),
              ),
            ),
          ),
          // 4. КНОПКА СКАНИРОВАНИЯ
          Positioned(
            right: 20,
            bottom: 20,
            child: SizedBox(
              height: 56, // Установим фиксированную высоту для extended кнопки
              child: FloatingActionButton.extended(
                heroTag: 'scanner_btn',
                onPressed: openScanner,
                backgroundColor: Colors.green,
                elevation: 6,
                icon: const Icon(Icons.document_scanner_outlined, size: 28, color: Colors.white),
                label: const Text(
                  'Сканировать',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}