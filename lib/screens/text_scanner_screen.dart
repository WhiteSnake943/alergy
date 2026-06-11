import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tesseract_ocr/flutter_tesseract_ocr.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class TextScannerScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  final String savedBarcode;
  final String mode; // 'name' или 'composition'

  const TextScannerScreen({
    super.key,
    required this.cameras,
    required this.savedBarcode,
    required this.mode,
  });

  @override
  State<TextScannerScreen> createState() => _TextScannerScreenState();
}

class _TextScannerScreenState extends State<TextScannerScreen> {
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isProcessing = false;
  bool _isReviewMode = false;
  bool _isTorchOn = false;
  String _scannedText = "";
  final TextEditingController _textEditingController = TextEditingController();

  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  void _initializeCamera() async {
    if (widget.cameras.isEmpty) return;

    final backCamera = widget.cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
      orElse: () => widget.cameras.first,
    );

    _cameraController = CameraController(
      backCamera,
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await _cameraController!.initialize();
      if (!mounted) return;
      await _cameraController!.setFocusMode(FocusMode.auto);
      setState(() => _isCameraInitialized = true);
    } catch (e) {
      debugPrint("Ошибка камеры: $e");
    }
  }

  Future<void> _captureAndProcessImage() async {
    if (_isProcessing || !_isCameraInitialized || _cameraController == null) return;

    setState(() => _isProcessing = true);

    try {
      final XFile picture = await _cameraController!.takePicture();
      final File tempFile = File(picture.path);
      final croppedFile = await _cropToUiFrame(tempFile);
      if (await tempFile.exists()) await tempFile.delete();

      String rawText = await FlutterTesseractOcr.extractText(
        croppedFile.path,
        language: 'rus+eng',
      );
      if (await croppedFile.exists()) await croppedFile.delete();

      String cleanText = _cleanText(rawText, widget.mode);

      setState(() {
        _scannedText = cleanText.isNotEmpty ? cleanText : (widget.mode == 'name' ? "Название не найдено" : "Состав не найден");
        _textEditingController.text = _scannedText;
        _isReviewMode = true;
      });
    } catch (e) {
      debugPrint("Ошибка сканирования: $e");
      setState(() {
        _scannedText = "Ошибка при обработке снимка.";
        _textEditingController.text = _scannedText;
        _isReviewMode = true;
      });
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  String _cleanText(String raw, String mode) {
    if (mode == 'name') {
      // Для названия: объединяем все строки, убираем лишние пробелы
      String name = raw.trim().replaceAll('\n', ' ').replaceAll('\r', ' ');
      name = name.replaceAll(RegExp(r'\s+'), ' ');
      if (name.length > 200) name = name.substring(0, 200);
      return name;
    } else {
      // Для состава – старый алгоритм
      if (raw.trim().isEmpty) return "";
      String lowerText = raw.toLowerCase();
      int startIndex = lowerText.indexOf('состав');
      if (startIndex == -1) startIndex = lowerText.indexOf('ингредиент');
      if (startIndex == -1) startIndex = 0;
      String cleanText = raw.substring(startIndex);
      int endPointIndex = cleanText.indexOf('.', 20);
      if (endPointIndex != -1) {
        cleanText = cleanText.substring(0, endPointIndex + 1);
      }
      return cleanText
          .replaceAll('\n', ' ')
          .replaceAll('\r', ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }
  }

  // Обрезка под новый размер рамки (ширина экрана - 80, высота 150)
  Future<File> _cropToUiFrame(File original) async {
    final bytes = await original.readAsBytes();
    final img.Image? image = img.decodeImage(bytes);
    if (image == null) return original;

    final int fullWidth = image.width;
    final int fullHeight = image.height;

    // Соотношение рамки на экране (ширина: высота)
    // Рамка занимает (ширина экрана - 80) по ширине и 150 по высоте
    // Но так как камера может иметь другое соотношение сторон, мы обрезаем центральную область,
    // приблизительно соответствующую расположению рамки (вертикальный центр, горизонтальный центр)
    final double targetAspect = (MediaQuery.of(context).size.width - 80) / 150;
    double cropWidth, cropHeight;
    if (fullWidth / fullHeight > targetAspect) {
      // Слишком широко – обрезаем по ширине
      cropHeight = fullHeight.toDouble();
      cropWidth = cropHeight * targetAspect;
    } else {
      // Слишком высоко – обрезаем по высоте
      cropWidth = fullWidth.toDouble();
      cropHeight = cropWidth / targetAspect;
    }

    final int x = ((fullWidth - cropWidth) / 2).toInt();
    final int y = ((fullHeight - cropHeight) / 2).toInt();
    var cropped = img.copyCrop(image, x: x, y: y, width: cropWidth.toInt(), height: cropHeight.toInt());
    cropped = img.adjustColor(cropped, contrast: 1.15);

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/crop_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await file.writeAsBytes(img.encodeJpg(cropped, quality: 90));
    return file;
  }

  Future<void> _pickFromGallery() async {
    setState(() => _isProcessing = true);
    try {
      final XFile? image = await _imagePicker.pickImage(source: ImageSource.gallery, imageQuality: 95);
      if (image == null) {
        setState(() => _isProcessing = false);
        return;
      }
      String rawText = await FlutterTesseractOcr.extractText(image.path, language: 'rus+eng');
      String cleanText = _cleanText(rawText, widget.mode);
      setState(() {
        _scannedText = cleanText.isNotEmpty ? cleanText : (widget.mode == 'name' ? "Название не найдено" : "Состав не найден");
        _textEditingController.text = _scannedText;
        _isReviewMode = true;
      });
    } catch (e) {
      debugPrint("Ошибка галереи: $e");
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _toggleTorch() async {
    if (_cameraController == null || !_isCameraInitialized) return;
    try {
      _isTorchOn = !_isTorchOn;
      await _cameraController!.setFlashMode(_isTorchOn ? FlashMode.torch : FlashMode.off);
      setState(() {});
    } catch (e) {
      debugPrint("Ошибка фонарика: $e");
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCameraInitialized || _cameraController == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final title = widget.mode == 'name' ? "Сканирование названия" : "Сканирование состава";
    final hint = widget.mode == 'name' ? "Наведите рамку на название продукта" : "Наведите рамку на текст состава";
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontSize: 18)),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(_isTorchOn ? Icons.flash_on : Icons.flash_off),
            onPressed: _toggleTorch,
          ),
          IconButton(
            icon: const Icon(Icons.photo_library),
            onPressed: _pickFromGallery,
          ),
        ],
      ),
      body: Stack(
        children: [
          if (!_isReviewMode) CameraPreview(_cameraController!),
          if (!_isReviewMode && !_isProcessing)
            Center(
              child: Container(
                width: MediaQuery.of(context).size.width - 80, // уменьшено
                height: 150, // уменьшено
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.green, width: 3),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          if (!_isReviewMode && !_isProcessing)
            Positioned(
              bottom: 110,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                child: Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
              ),
            ),
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.green),
                    SizedBox(height: 16),
                    Text('Распознаю текст...', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ),
          if (_isReviewMode)
            Container(
              color: Colors.black87,
              padding: const EdgeInsets.all(24),
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.edit, color: Colors.greenAccent, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      widget.mode == 'name' ? "Проверьте правильность названия:" : "Проверьте правильность состава:",
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey[850],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[700]!),
                        ),
                        child: TextField(
                          controller: _textEditingController,
                          style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: "Введите текст...",
                            hintStyle: TextStyle(color: Colors.grey),
                          ),
                          maxLines: null,
                          expands: true,
                          textAlignVertical: TextAlignVertical.top,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                              side: const BorderSide(color: Colors.redAccent),
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.refresh),
                            label: const Text("Повторить", style: TextStyle(fontWeight: FontWeight.bold)),
                            onPressed: () {
                              setState(() {
                                _isReviewMode = false;
                                _scannedText = "";
                                _textEditingController.clear();
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.check_circle_outline),
                            label: widget.mode == 'name' 
                                ? const Text("Далее: состав", style: TextStyle(fontWeight: FontWeight.bold))
                                : const Text("Сохранить", style: TextStyle(fontWeight: FontWeight.bold)),
                            onPressed: () => Navigator.pop(context, _textEditingController.text.trim()),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: !_isReviewMode && !_isProcessing
          ? FloatingActionButton(
              onPressed: _captureAndProcessImage,
              backgroundColor: Colors.green,
              child: const Icon(Icons.camera_alt, size: 30, color: Colors.white),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}