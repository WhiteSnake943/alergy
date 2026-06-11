import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:camera/camera.dart';
import 'text_scanner_screen.dart';
import '../models/history_manager.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final MobileScannerController controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );

  bool _isProcessing = false;
  String? _currentBarcode;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _processBarcode(String barcode) async {
    if (_isProcessing) return;
    _isProcessing = true;
    _currentBarcode = barcode;

    final historyManager = HistoryManager();
    await historyManager.loadHistory();

    final existingProduct = historyManager.findProductByBarcode(barcode);

    if (existingProduct != null) {
      if (mounted) {
        Navigator.pop(context, {
          'barcode': barcode,
          'name': existingProduct['name'],
          'composition': existingProduct['composition'],
          'isNew': false,
        });
      }
      return;
    }

    // Новый штрих-код – уведомление
    if (mounted) {
      final shouldAdd = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Неизвестный код'),
          content: const Text(
            'Этот штрих-код не найден в базе.\n\n'
            'Нажмите "Добавить", чтобы отсканировать название продукта и его состав.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Добавить'),
            ),
          ],
        ),
      );

      if (shouldAdd != true) {
        _isProcessing = false;
        controller.start();
        return;
      }
    }

    // Сканируем название – получаем свежий список камер
    final List<CameraDescription> camerasForName = await availableCameras();
    if (!mounted) {
      _isProcessing = false;
      return;
    }

    final String? productName = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TextScannerScreen(
          cameras: camerasForName,
          savedBarcode: barcode,
          mode: 'name',
        ),
      ),
    );

    if (productName == null || productName.trim().isEmpty) {
      _isProcessing = false;
      controller.start();
      return;
    }

    // Сканируем состав – снова свежий список камер
    if (!mounted) {
      _isProcessing = false;
      return;
    }

    final List<CameraDescription> camerasForComposition = await availableCameras();
    if (!mounted) {
      _isProcessing = false;
      return;
    }

    final String? scannedComposition = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TextScannerScreen(
          cameras: camerasForComposition,
          savedBarcode: barcode,
          mode: 'composition',
        ),
      ),
    );

    if (mounted && scannedComposition != null && scannedComposition.isNotEmpty) {
      await historyManager.addProductToCatalog(barcode, productName.trim(), scannedComposition);
      Navigator.pop(context, {
        'barcode': barcode,
        'name': productName.trim(),
        'composition': scannedComposition,
        'isNew': true,
      });
    } else {
      _isProcessing = false;
      controller.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Сканирование штрих-кода', style: TextStyle(fontSize: 18)),
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: controller,
            onDetect: (capture) async {
              final String? code = capture.barcodes.first.rawValue;
              if (code != null && !_isProcessing) {
                controller.stop();
                await _processBarcode(code);
              }
            },
          ),
          Center(
            child: Container(
              width: 240,
              height: 140,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.green, width: 3),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}