import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:saver_gallery/saver_gallery.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MobileAds.instance.initialize();
  runApp(const MyApp());
}

enum CompressMode { highQuality, standard, smallSize }

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '画像圧縮',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF156C86),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F5F8),
      ),
      home: const ImageCompressPage(),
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

  bool _isPickingImage = false;
  bool _isCompressing = false;
  bool _isSaving = false;
  int _successfulSaveCount = 0;

  String _message = '';
  String _outputExtension = 'jpg';

  int get _quality {
    switch (_mode) {
      case CompressMode.highQuality:
        return 88;
      case CompressMode.standard:
        return 72;
      case CompressMode.smallSize:
        return 25;
    }
  }

  String _modeTitle(CompressMode mode) {
    switch (mode) {
      case CompressMode.standard:
        return '標準（おすすめ）';
      case CompressMode.highQuality:
        return '高画質（きれい）';
      case CompressMode.smallSize:
        return '容量優先（軽い）';
    }
  }

  String _modeSubtitle(CompressMode mode) {
    switch (mode) {
      case CompressMode.standard:
        return 'バランス型';
      case CompressMode.highQuality:
        return '画質優先 / 圧縮は弱め';
      case CompressMode.smallSize:
        return '最も小さくなる';
    }
  }

  Future<void> _pickImage() async {
    if (_isPickingImage || _isCompressing || _isSaving) return;

    try {
      setState(() {
        _isPickingImage = true;
        _message = '';
      });

      final XFile? picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      if (!mounted) return;

      setState(() {
        _originalFile = File(picked.path);
        _compressedBytes = null;
        _outputExtension = 'jpg';
        _message = '画像を選択しました';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = '画像の選択に失敗しました: $e';
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isPickingImage = false;
      });
    }
  }

  Future<void> _compressImage() async {
    if (_originalFile == null || _isCompressing) return;

    try {
      setState(() {
        _isCompressing = true;
        _message = '圧縮しています...';
      });

      if (!_originalFile!.existsSync()) {
        throw Exception('選択した画像ファイルが見つかりません');
      }

      final Uint8List originalBytes = await _originalFile!.readAsBytes();

      final Map<String, Object> result = await compute(
        _compressBytes,
        <String, Object>{
          'bytes': originalBytes,
          'quality': _quality,
        },
      );

      final Uint8List compressed = result['bytes']! as Uint8List;
      final String extension = result['extension']! as String;
      final bool usedOriginal = result['usedOriginal']! as bool;

      if (!mounted) return;

      setState(() {
        _compressedBytes = compressed;
        _outputExtension = extension;
        _message = usedOriginal
            ? 'これ以上小さくならなかったため、元画像をそのまま採用しました'
            : '圧縮が完了しました';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _compressedBytes = null;
        _message = '圧縮に失敗しました: $e';
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isCompressing = false;
      });
    }
  }

  Future<void> _saveImage() async {
    if (_compressedBytes == null || _isSaving) {
      setState(() {
        _message = '先に圧縮してください';
      });
      return;
    }

    try {
      setState(() {
        _isSaving = true;
        _message = '保存しています...';
      });

      final String fileName =
          'compressed_${DateTime.now().millisecondsSinceEpoch}.$_outputExtension';

      if (Platform.isWindows) {
        final String? userProfile = Platform.environment['USERPROFILE'];
        if (userProfile == null || userProfile.isEmpty) {
          throw Exception('USERPROFILE が取得できませんでした');
        }

        final Directory downloadsDir = Directory('$userProfile\\Downloads');
        if (!downloadsDir.existsSync()) {
          downloadsDir.createSync(recursive: true);
        }

        final File outputFile = File('${downloadsDir.path}\\$fileName');
        await outputFile.writeAsBytes(_compressedBytes!, flush: true);

        debugPrint('saved path: ${outputFile.path}');
        debugPrint('saved bytes: ${_compressedBytes!.length}');

        if (!mounted) return;
        setState(() {
          _successfulSaveCount += 1;
          _message = '保存しました: ${outputFile.path}';
        });
        return;
      }

      if (Platform.isAndroid) {
        final SaveResult result = await SaverGallery.saveImage(
          _compressedBytes!,
          quality: 100,
          fileName: fileName,
          skipIfExists: false,
        );

        if (!result.isSuccess) {
          throw Exception(result.errorMessage ?? 'ギャラリーへの保存に失敗しました');
        }

        if (!mounted) return;
        final int nextSaveCount = _successfulSaveCount + 1;
        final bool shouldShowAd = nextSaveCount.isEven;
        setState(() {
          _successfulSaveCount = nextSaveCount;
          _message = '画像を保存しました';
        });
        if (shouldShowAd) {
          await SaveInterstitialAdController.showIfAvailable();
        }
        return;
      }

      throw Exception('この環境では保存に未対応です');
    } catch (e, st) {
      debugPrint('save error: $e');
      debugPrint('$st');

      if (!mounted) return;
      setState(() {
        _message = '保存に失敗しました: $e';
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
    }
  }

  void _resetState() {
    if (_isPickingImage || _isCompressing || _isSaving) return;

    setState(() {
      _originalFile = null;
      _compressedBytes = null;
      _mode = CompressMode.standard;
      _message = '';
      _outputExtension = 'jpg';
      _successfulSaveCount = 0;
    });
  }

  String _formatBytes(int bytes) {
    const int kb = 1024;
    const int mb = 1024 * 1024;

    if (bytes >= mb) {
      return '${(bytes / mb).toStringAsFixed(2)} MB';
    }
    if (bytes >= kb) {
      return '${(bytes / kb).toStringAsFixed(0)} KB';
    }
    return '$bytes B';
  }

  double? get _reductionRate {
    if (_originalFile == null || _compressedBytes == null) return null;

    final int before = _originalFile!.lengthSync();
    final int after = _compressedBytes!.length;

    if (before <= 0) return null;
    return ((before - after) / before) * 100;
  }

  Widget _buildSectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildActionButton({
    required VoidCallback? onPressed,
    required String text,
    IconData? icon,
    bool loading = false,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF156C86),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: loading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildModeCard(CompressMode mode) {
    final bool selected = _mode == mode;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: (_isCompressing || _isSaving)
          ? null
          : () {
              setState(() {
                _mode = mode;
              });
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEAF6FA) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? scheme.primary : const Color(0xFFE5E7EB),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? scheme.primary : const Color(0xFF667085),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _modeTitle(mode),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _modeSubtitle(mode),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF667085),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF667085),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard(String title, Widget imageWidget) {
    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 360),
              color: const Color(0xFFF7F8FA),
              child: imageWidget,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    SaveInterstitialAdController.preload();
  }

  @override
  Widget build(BuildContext context) {
    final int? beforeBytes =
        _originalFile != null && _originalFile!.existsSync() ? _originalFile!.lengthSync() : null;
    final int? afterBytes = _compressedBytes?.length;
    final double? reduction = _reductionRate;
    final bool hasCompressed = _compressedBytes != null;

    final String beforeText = beforeBytes != null ? _formatBytes(beforeBytes) : '-';
    final String afterText = afterBytes != null ? _formatBytes(afterBytes) : '-';
    final String reductionText =
        reduction != null ? '${reduction.toStringAsFixed(0)}%' : '-';
    final String formatText = hasCompressed ? _outputExtension.toUpperCase() : '-';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '画像圧縮',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _buildSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  '画像を選んで、仕上がりを選ぶだけ',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildActionButton(
            onPressed: (_isPickingImage || _isCompressing || _isSaving) ? null : _pickImage,
            text: _isPickingImage ? '画像を読み込み中...' : '画像を選ぶ',
            icon: Icons.photo_library_outlined,
            loading: _isPickingImage,
          ),
          const SizedBox(height: 16),
          _buildSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '圧縮方法',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                _buildModeCard(CompressMode.standard),
                const SizedBox(height: 10),
                _buildModeCard(CompressMode.highQuality),
                const SizedBox(height: 10),
                _buildModeCard(CompressMode.smallSize),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildActionButton(
            onPressed: (_isCompressing || _isSaving || _originalFile == null) ? null : _compressImage,
            text: _isCompressing ? '圧縮中...' : '圧縮する',
            icon: Icons.auto_fix_high_outlined,
            loading: _isCompressing,
          ),

          if (_message.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildSectionCard(
              child: Text(
                _message,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF475467),
                ),
              ),
            ),
          ],
          if (_originalFile != null || _compressedBytes != null) ...[
            const SizedBox(height: 16),
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '圧縮結果',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _buildStatItem('元サイズ', beforeText),
                      const SizedBox(width: 10),
                      _buildStatItem('圧縮後', afterText),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _buildStatItem('削減率', reductionText),
                      const SizedBox(width: 10),
                      _buildStatItem('形式', formatText),
                    ],
                  ),
                  if (hasCompressed) ...[
                    const SizedBox(height: 14),
                    _buildActionButton(
                      onPressed: _isSaving ? null : _saveImage,
                      text: _isSaving ? '保存中...' : '保存する',
                      icon: Icons.save_alt_outlined,
                      loading: _isSaving,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: _resetState,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF156C86),
                          side: const BorderSide(color: Color(0xFFB9D9E2)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text(
                          '最初からやり直す',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (_originalFile != null) ...[
            const SizedBox(height: 16),
            _buildPreviewCard(
              '元画像',
              Image.file(
                _originalFile!,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ],
          if (_compressedBytes != null) ...[
            const SizedBox(height: 16),
            _buildPreviewCard(
              '圧縮後',
              Image.memory(
                _compressedBytes!,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Map<String, Object> _compressBytes(Map<String, Object> task) {
  final Uint8List bytes = task['bytes']! as Uint8List;
  final int quality = task['quality']! as int;

  final img.Image? decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw Exception('画像の読み込みに失敗しました');
  }

  final bool hasAlpha = decoded.numChannels >= 4;

  if (hasAlpha) {
    final List<int> encoded = img.encodePng(
      decoded,
      level: quality >= 85 ? 2 : quality >= 70 ? 4 : 6,
    );

    final Uint8List compressedBytes = Uint8List.fromList(encoded);
    final bool usedOriginal = compressedBytes.length >= bytes.length;

    return <String, Object>{
      'bytes': usedOriginal ? bytes : compressedBytes,
      'extension': 'png',
      'usedOriginal': usedOriginal,
    };
  }

  final List<int> encoded = img.encodeJpg(decoded, quality: quality);
  final Uint8List compressedBytes = Uint8List.fromList(encoded);
  final bool usedOriginal = compressedBytes.length >= bytes.length;

  return <String, Object>{
    'bytes': usedOriginal ? bytes : compressedBytes,
    'extension': 'jpg',
    'usedOriginal': usedOriginal,
  };
}














