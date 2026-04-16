import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;

void main() {
  runApp(const MyApp());
}

enum CompressMode { highQuality, standard, smallSize }

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ImageCompressPage(),
    );
  }
}

class ImageCompressPage extends StatefulWidget {
  const ImageCompressPage({super.key});

  @override
  State<ImageCompressPage> createState() => _ImageCompressPageState();
}

class _ImageCompressPageState extends State<ImageCompressPage> {
  final ImagePicker _picker = ImagePicker();

  File? _originalFile;
  Uint8List? _compressedBytes;
  CompressMode _mode = CompressMode.standard;
  bool _isBusy = false;

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() {
      _originalFile = File(picked.path);
      _compressedBytes = null;
    });
  }

  Future<void> _compressImage() async {
    if (_originalFile == null) return;

    setState(() => _isBusy = true);

    final bytes = await _originalFile!.readAsBytes();
    final decoded = img.decodeImage(bytes);

    int quality = _mode == CompressMode.highQuality
        ? 90
        : _mode == CompressMode.standard
            ? 70
            : 40;

    final compressed = img.encodeJpg(decoded!, quality: quality);

    setState(() {
      _compressedBytes = Uint8List.fromList(compressed);
      _isBusy = false;
    });
  }

  String _format(int bytes) {
    return ' KB';
  }

  double? get _rate {
    if (_originalFile == null || _compressedBytes == null) return null;
    final before = _originalFile!.lengthSync();
    final after = _compressedBytes!.length;
    return ((before - after) / before) * 100;
  }

  @override
  Widget build(BuildContext context) {
    final before = _originalFile?.lengthSync();
    final after = _compressedBytes?.length;

    return Scaffold(
      appBar: AppBar(title: const Text('画像圧縮')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ElevatedButton(
              onPressed: _pickImage,
              child: const Text('画像を選ぶ'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isBusy ? null : _compressImage,
              child: const Text('圧縮する'),
            ),
            const SizedBox(height: 20),

            if (before != null)
              Text('元サイズ: '),

            if (after != null)
              Text('圧縮後: '),

            if (_rate != null)
              Text('削減率: %'),

            const SizedBox(height: 10),

            if (_compressedBytes != null)
              ElevatedButton(
                onPressed: () async {
                  final file = File('output.jpg');
                  await file.writeAsBytes(_compressedBytes!);
                },
                child: const Text('保存'),
              ),

            if (_originalFile != null)
              Expanded(child: Image.file(_originalFile!)),

            if (_compressedBytes != null)
              Expanded(child: Image.memory(_compressedBytes!)),
          ],
        ),
      ),
    );
  }
}
