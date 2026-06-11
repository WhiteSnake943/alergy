// lib/screens/import_profile_screen.dart
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../models/user_model.dart';
import '../models/profile_exporter.dart';

class ImportProfileScreen extends StatefulWidget {
  const ImportProfileScreen({super.key});

  @override
  State<ImportProfileScreen> createState() => _ImportProfileScreenState();
}

class _ImportProfileScreenState extends State<ImportProfileScreen> {
  final MobileScannerController scannerController = MobileScannerController();
  bool isProcessing = false;

  @override
  void dispose() {
    scannerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Импортировать профиль'),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: scannerController,
            onDetect: (capture) async {
              if (isProcessing) return;

              final barcode = capture.barcodes.first;
              final rawValue = barcode.rawValue;

              if (rawValue == null) return;

              setState(() {
                isProcessing = true;
              });

              try {
                final userManager = UserManager();
                await userManager.loadData();
                await ProfileExporter.importFromJson(rawValue, userManager);

                if (mounted) {
                  await scannerController.stop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Профиль успешно импортирован!'),
                      backgroundColor: Colors.green,
                    ),
                  );

                  Future.delayed(const Duration(seconds: 1), () {
                    if (mounted) Navigator.pop(context, true);
                  });
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Ошибка импорта: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  setState(() {
                    isProcessing = false;
                  });
                }
              }
            },
            errorBuilder: (context, error, child) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text('Ошибка камеры: $error'),
                    ElevatedButton(
                      onPressed: () {
                        scannerController.start();
                      },
                      child: const Text('Повторить'),
                    ),
                  ],
                ),
              );
            },
          ),
          if (isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Импорт профиля...',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            bottom: 50,
            left: 0,
            right: 0,
            child: Container(
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                children: [
                  Text(
                    'Наведите камеру на QR-код',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'QR-код можно получить в настройках → "Поделиться профилем"',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
