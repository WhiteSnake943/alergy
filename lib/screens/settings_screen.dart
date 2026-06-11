import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/user_model.dart';
import '../models/allergen_presets.dart';
import 'export_profile_screen.dart'; // НОВЫЙ ИМПОРТ
import 'import_profile_screen.dart'; // НОВЫЙ ИМПОРТ
import '../models/profile_storage.dart';
import 'profiles_screen.dart';
// Убедитесь, что путь к файлу с пресетами указан верно, например:
// import 'allergen_presets.dart';

class SettingsScreen extends StatefulWidget {
  final Map<String, dynamic> adminData;
  final List<Map<String, dynamic>> initialUsersData;

  const SettingsScreen({
    super.key,
    required this.adminData,
    required this.initialUsersData,
  });

  @override
  State<SettingsScreen> createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen> {
  final UserManager _userManager = UserManager();
  final ImagePicker picker = ImagePicker();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _customWordController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();

  String? _selectedAvatarPath;
  Color _selectedColor = Colors.green;

  List<String> _tempSelectedGroups = [];
  List<String> _tempCustomTriggers = [];

  final List<Color> availableColors = [
    Colors.green,
    Colors.blue,
    Colors.purple,
    Colors.teal,
    Colors.orange,
    Colors.pink,
    Colors.amber,
    Colors.blueGrey,
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _customWordController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  Future<void> pickImage(StateSetter setModalState) async {
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setModalState(() {
        _selectedAvatarPath = image.path;
      });
    }
  }

  void _openUserForm({required int index}) {
    if (index == -2) {
      final admin = _userManager.getAdminData();
      _nameController.text = admin['name'] ?? '';
      _ageController.text = admin['age']?.toString() ?? '';
      _selectedAvatarPath = admin['avatarPath'];
      _selectedColor = Color(admin['colorValue']);
      _tempSelectedGroups = List<String>.from(admin['allergenGroups'] ?? []);
      _tempCustomTriggers = List<String>.from(admin['customTriggers'] ?? []);
    } else if (index >= 0) {
      final user = _userManager.getUserData(index);
      _nameController.text = user['name'] ?? '';
      _ageController.text = user['age']?.toString() ?? '';
      _selectedAvatarPath = user['avatarPath'];
      _selectedColor = Color(user['colorValue']);
      _tempSelectedGroups = List<String>.from(user['allergenGroups'] ?? []);
      _tempCustomTriggers = List<String>.from(user['customTriggers'] ?? []);
    } else {
      _nameController.clear();
      _ageController.clear();
      _selectedAvatarPath = null;
      _selectedColor = Colors.blue;
      _tempSelectedGroups = [];
      _tempCustomTriggers = [];
    }
    _customWordController.clear();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            top: 20,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Text(
                        index == -2
                            ? 'Редактировать Админа'
                            : (index == -1
                                  ? 'Создать пользователя'
                                  : 'Редактировать пользователя'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    Center(
                      child: GestureDetector(
                        onTap: () => pickImage(setModalState),
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            CircleAvatar(
                              radius: 40,
                              backgroundColor: _selectedColor,
                              backgroundImage: _selectedAvatarPath != null
                                  ? FileImage(File(_selectedAvatarPath!))
                                  : null,
                              child: _selectedAvatarPath == null
                                  ? const Icon(
                                      Icons.person,
                                      size: 40,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const CircleAvatar(
                              radius: 14,
                              backgroundColor: Colors.white,
                              child: Icon(
                                Icons.add_a_photo,
                                size: 16,
                                color: Colors.blue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Имя',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _ageController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Возраст',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 15),

                    // --- НОВЫЙ БЛОК: ГРУППЫ АЛЛЕРГЕНОВ (выдвигающаяся панель + чипы) ---
                    ExpansionTile(
                      title: const Text(
                        'Группы аллергенов',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      initiallyExpanded: false,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: AllergenPresets.groups.keys.map((
                              String groupName,
                            ) {
                              final isSelected = _tempSelectedGroups.contains(
                                groupName,
                              );
                              return GestureDetector(
                                onLongPress: () {
                                  // Показываем диалог со списком аллергенов группы
                                  final allergens =
                                      AllergenPresets.groups[groupName] ?? [];
                                  showDialog(
                                    context: context,
                                    builder: (dialogContext) => AlertDialog(
                                      title: Text(groupName),
                                      content: SizedBox(
                                        width: double.maxFinite,
                                        // Ограничиваем максимальную высоту (например, 70% от высоты экрана)
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxHeight:
                                                MediaQuery.of(
                                                  dialogContext,
                                                ).size.height *
                                                0.7,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Содержит следующие аллергены:',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              // Делаем список прокручиваемым
                                              Expanded(
                                                child: SingleChildScrollView(
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: allergens
                                                        .map(
                                                          (allergen) => Padding(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  vertical: 2,
                                                                ),
                                                            child: Text(
                                                              '• $allergen',
                                                            ),
                                                          ),
                                                        )
                                                        .toList(),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dialogContext),
                                          child: const Text('Закрыть'),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                child: FilterChip(
                                  label: Text(groupName),
                                  selected: isSelected,
                                  onSelected: (bool selected) {
                                    setModalState(() {
                                      if (selected) {
                                        _tempSelectedGroups.add(groupName);
                                      } else {
                                        _tempSelectedGroups.remove(groupName);
                                      }
                                    });
                                  },
                                  backgroundColor: Colors.grey.shade200,
                                  selectedColor: _selectedColor.withOpacity(
                                    0.2,
                                  ),
                                  labelStyle: TextStyle(
                                    color: isSelected
                                        ? _selectedColor
                                        : Colors.black87,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                  elevation: 0,
                                  pressElevation: 2,
                                  avatar: isSelected
                                      ? Icon(
                                          Icons.check_circle,
                                          size: 18,
                                          color: _selectedColor,
                                        )
                                      : null,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),

                    const Text(
                      'Свои слова-триггеры:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _customWordController,
                            decoration: const InputDecoration(
                              labelText: 'Добавить слово',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: () {
                            final word = _customWordController.text
                                .trim()
                                .toLowerCase();
                            if (word.isNotEmpty &&
                                !_tempCustomTriggers.contains(word)) {
                              setModalState(() {
                                _tempCustomTriggers.add(word);
                                _customWordController.clear();
                              });
                            }
                          },
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: _tempCustomTriggers.map((word) {
                        return Chip(
                          label: Text(word),
                          onDeleted: () {
                            setModalState(() {
                              _tempCustomTriggers.remove(word);
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'Выберите цвет:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 40,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: availableColors.length,
                        itemBuilder: (context, cIndex) {
                          final color = availableColors[cIndex];
                          return GestureDetector(
                            onTap: () =>
                                setModalState(() => _selectedColor = color),
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              width: 40,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _selectedColor == color
                                      ? Colors.black
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 45,
                      child: ElevatedButton(
                        onPressed: () {
                          final String name = _nameController.text.trim();
                          final int? age = int.tryParse(
                            _ageController.text.trim(),
                          );
                          if (name.isNotEmpty) {
                            setState(() {
                              if (index == -2) {
                                _userManager.updateAdmin(
                                  name: name,
                                  allergenGroups: _tempSelectedGroups,
                                  customTriggers: _tempCustomTriggers,
                                  age: age,
                                  colorValue: _selectedColor.value,
                                  avatarPath: _selectedAvatarPath,
                                );
                              } else if (index == -1) {
                                _userManager.addUser(
                                  name: name,
                                  allergenGroups: _tempSelectedGroups,
                                  customTriggers: _tempCustomTriggers,
                                  age: age,
                                  colorValue: _selectedColor.value,
                                  avatarPath: _selectedAvatarPath,
                                );
                              } else {
                                _userManager.updateUser(
                                  index,
                                  name: name,
                                  allergenGroups: _tempSelectedGroups,
                                  customTriggers: _tempCustomTriggers,
                                  age: age,
                                  colorValue: _selectedColor.value,
                                  avatarPath: _selectedAvatarPath,
                                );
                              }
                            });
                            Navigator.pop(context);
                          }
                        },
                        child: const Text('Сохранить'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  String _getAllergiesSummary(Map<String, dynamic> data) {
    final groups = List<String>.from(data['allergenGroups'] ?? []);
    final customs = List<String>.from(data['customTriggers'] ?? []);
    if (groups.isEmpty && customs.isEmpty) return 'Нет аллергий';
    final List<String> summary = [];
    if (groups.isNotEmpty) summary.add(groups.join(', '));
    if (customs.isNotEmpty) summary.add('Свои: ${customs.join(', ')}');
    return summary.join(' | ');
  }

  void _showSaveProfileDialog() async {
    final TextEditingController nameController = TextEditingController();
    nameController.text =
        'Мой профиль ${DateTime.now().day}.${DateTime.now().month}.${DateTime.now().year}';

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Сохранить профиль'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Введите название для сохраненного профиля:'),
            const SizedBox(height: 16),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                hintText: 'Например: Семья Ивановых',
                border: OutlineInputBorder(),
              ),
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );

    if (result == true && nameController.text.trim().isNotEmpty) {
      // Показываем индикатор загрузки
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      try {
        final savedId = await ProfileStorage.saveCurrentProfileWithName(
          _userManager,
          nameController.text.trim(),
        );

        Navigator.pop(context); // Закрыть индикатор

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                savedId != null
                    ? 'Профиль "${nameController.text.trim()}" сохранен!'
                    : 'Такой профиль уже существует',
              ),
              backgroundColor: savedId != null ? Colors.green : Colors.orange,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        Navigator.pop(context); // Закрыть индикатор
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ошибка сохранения: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = _userManager.getAdminData();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Управление пользователями'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              Navigator.pop(context, _userManager.getAllDataPackage()),
        ),
        actions: [
          // ДОБАВИТЬ ACTIONS В APP BAR
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: () => _showSaveProfileDialog(),
            tooltip: 'Сохранить текущий профиль',
          ),
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfilesScreen()),
              );
              if (result == true && mounted) {
                // Обновляем UI после загрузки профиля
                setState(() {});
              }
            },
            tooltip: 'Сохраненные профили',
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.qr_code),
            onSelected: (value) async {
              if (value == 'export') {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ExportProfileScreen(),
                  ),
                );
              } else if (value == 'import') {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ImportProfileScreen(),
                  ),
                );
                if (result == true && mounted) {
                  setState(() {}); // Обновляем UI после импорта
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.qr_code),
                    SizedBox(width: 12),
                    Text('Поделиться профилем'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    Icon(Icons.qr_code_scanner),
                    SizedBox(width: 12),
                    Text('Импортировать профиль'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(
              top: 12,
              left: 12,
              right: 12,
              bottom: 80,
            ),
            children: [
              // ОСТАЛЬНЫЕ КАРТОЧКИ ОСТАЮТСЯ БЕЗ ИЗМЕНЕНИЙ
              Card(
                color: Color(admin['colorValue']).withOpacity(0.1),
                elevation: 2,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Color(admin['colorValue']),
                    backgroundImage: admin['avatarPath'] != null
                        ? FileImage(File(admin['avatarPath']))
                        : null,
                    child: admin['avatarPath'] == null
                        ? const Icon(Icons.star, color: Colors.white)
                        : null,
                  ),
                  title: Text(
                    '${admin['name']} (Администратор)',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('Аллергии: ${_getAllergiesSummary(admin)}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () => _openUserForm(index: -2),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                child: Text(
                  'Другие пользователи:',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _userManager.usersCount == 0
                  ? const Padding(
                      padding: EdgeInsets.all(32.0),
                      child: Center(child: Text('Список пуст')),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _userManager.usersCount,
                      itemBuilder: (context, index) {
                        final user = _userManager.getUserData(index);
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Color(user['colorValue']),
                              backgroundImage: user['avatarPath'] != null
                                  ? FileImage(File(user['avatarPath']))
                                  : null,
                              child: user['avatarPath'] == null
                                  ? Text(
                                      user['name'].isNotEmpty
                                          ? user['name'][0].toUpperCase()
                                          : 'U',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    )
                                  : null,
                            ),
                            title: Text(
                              user['name'],
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              'Аллергии: ${_getAllergiesSummary(user)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit,
                                    color: Colors.blue,
                                  ),
                                  onPressed: () => _openUserForm(index: index),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _userManager.removeUser(index);
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ],
          ),
          Positioned(
            left: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              onPressed: () => _openUserForm(index: -1),
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add),
              label: const Text(
                'Добавить',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
