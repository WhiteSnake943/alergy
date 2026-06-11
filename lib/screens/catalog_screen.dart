import 'package:flutter/material.dart';
import '../models/history_manager.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final HistoryManager _historyManager = HistoryManager();
  List<Map<String, String>> _products = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    await _historyManager.loadHistory();
    setState(() {
      _products = _historyManager.getAllProducts();
      _isLoading = false;
    });
  }

  Future<void> _deleteProduct(String barcode, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить продукт'),
        content: Text('Вы уверены, что хотите удалить "$name" из каталога?\n\nИстория сканирований останется, но при новом сканировании этого штрих-кода придётся заново вводить данные.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Удалить', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await _historyManager.removeProductFromCatalog(barcode);
      await _loadProducts(); // перезагружаем список
    }
  }

  Future<void> _sendToDatabase(String barcode, String name, String composition) async {
    // Здесь будет реальный запрос на сервер
    // Пока имитируем отправку
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Запрос отправлен'),
        content: Text('Продукт "$name" (штрих-код $barcode) будет добавлен в общую базу после проверки модератором.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('ОК')),
        ],
      ),
    );
    // TODO: реальный HTTP-запрос
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои продукты'),
        backgroundColor: Colors.green,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory, size: 64, color: Colors.grey),
                      SizedBox(height: 12),
                      Text('Каталог пуст', style: TextStyle(color: Colors.grey, fontSize: 16)),
                      SizedBox(height: 8),
                      Text('Добавьте продукты через сканирование нового штрих-кода', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _products.length,
                  itemBuilder: (context, index) {
                    final product = _products[index];
                    final barcode = product['barcode']!;
                    final name = product['name']!;
                    final composition = product['composition']!;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 2,
                      child: ExpansionTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.green,
                          child: Icon(Icons.inventory, color: Colors.white),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('Штрих-код: $barcode'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.cloud_upload, color: Colors.blue),
                              onPressed: () => _sendToDatabase(barcode, name, composition),
                              tooltip: 'Отправить в базу данных',
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () => _deleteProduct(barcode, name),
                              tooltip: 'Удалить из каталога',
                            ),
                          ],
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Состав:', style: TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text(composition),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}