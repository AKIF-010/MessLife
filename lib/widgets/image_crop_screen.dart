import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:image/image.dart' as img;

import '../core/app_colors.dart';

/// Pure-Flutter crop screen. Works the same on every Android version, iOS
/// and web, and the Confirm button always sits inside the SafeArea, so it
/// can never be hidden under the status bar / camera cut-out.
///
/// Returns the cropped image as JPEG bytes, or null if the user cancels.
Future<Uint8List?> showImageCropScreen(
    BuildContext context,
    Uint8List imageBytes, {
      String title = 'Adjust document',
    }) {
  return Navigator.of(context).push<Uint8List>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ImageCropScreen(imageBytes: imageBytes, title: title),
    ),
  );
}

// ---- heavy image work runs in a background isolate ----

Uint8List _rotate90(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  final rotated = img.copyRotate(img.bakeOrientation(decoded), angle: 90);
  return Uint8List.fromList(img.encodeJpg(rotated, quality: 92));
}

Uint8List _finalize(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  var out = decoded;
  const maxSide = 1600;
  if (out.width > maxSide || out.height > maxSide) {
    out = out.width >= out.height
        ? img.copyResize(out, width: maxSide)
        : img.copyResize(out, height: maxSide);
  }
  return Uint8List.fromList(img.encodeJpg(out, quality: 85));
}

class ImageCropScreen extends StatefulWidget {
  const ImageCropScreen({
    super.key,
    required this.imageBytes,
    this.title = 'Adjust document',
  });

  final Uint8List imageBytes;
  final String title;

  @override
  State<ImageCropScreen> createState() => _ImageCropScreenState();
}

class _ImageCropScreenState extends State<ImageCropScreen> {
  final _controller = CropController();
  late Uint8List _image = widget.imageBytes;

  /// null = free (original) ratio.
  double? _ratio;
  int _cropKey = 0; // forces the Crop widget to rebuild after a rotate
  bool _busy = false;

  static const _ratios = <(String, double?)>[
    ('Original', null),
    ('Square', 1),
    ('4:3', 4 / 3),
    ('16:9', 16 / 9),
  ];

  void _setRatio(double? r) {
    setState(() => _ratio = r);
    _controller.aspectRatio = r;
  }

  Future<void> _rotate() async {
    if (_busy) return;
    setState(() => _busy = true);
    final rotated = await compute(_rotate90, _image);
    if (!mounted) return;
    setState(() {
      _image = rotated;
      _cropKey++;
      _busy = false;
    });
  }

  void _confirm() {
    if (_busy) return;
    setState(() => _busy = true);
    _controller.crop();
  }

  Future<void> _onCropped(Uint8List cropped) async {
    final jpg = await compute(_finalize, cropped);
    if (!mounted) return;
    Navigator.of(context).pop(jpg);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text(widget.title),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: 'Confirm',
            onPressed: _busy ? null : _confirm,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Crop(
                      key: ValueKey(_cropKey),
                      image: _image,
                      controller: _controller,
                      aspectRatio: _ratio,
                      initialSize: 0.85,
                      baseColor: Colors.black,
                      maskColor: Colors.black.withOpacity(0.55),
                      onCropped: _onCropped,
                    ),
                  ),
                  if (_busy)
                    const Positioned.fill(
                      child: ColoredBox(
                        color: Color(0x66000000),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                ],
              ),
            ),
            // Aspect ratio chips
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final (label, value) in _ratios)
                    ChoiceChip(
                      label: Text(label),
                      selected: _ratio == value,
                      selectedColor: AppColors.primary.withOpacity(0.18),
                      onSelected: (_) => _setRatio(value),
                    ),
                ],
              ),
            ),
            // Bottom action bar — always visible
            Container(
              color: const Color(0xFF1F2430),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _busy ? null : _rotate,
                    icon: const Icon(Icons.rotate_right, color: Colors.white),
                    tooltip: 'Rotate',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                      _busy ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _confirm,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.check),
                      label: const Text('Confirm'),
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
}