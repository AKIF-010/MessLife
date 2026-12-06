// File: lib/widgets/verification_doc_picker.dart
import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import 'package:messlife/core/app_colors.dart';

/// "Verification document" card: pick (gallery / camera) -> crop & adjust
/// -> preview with Adjust / Change / Remove.
///
/// The parent keeps the path and passes it back in:
///
///   String? _docPath;
///   ...
///   VerificationDocPicker(
///     path: _docPath,
///     onChanged: (p) => setState(() => _docPath = p),
///   )
///
/// On upload use the cropped file (`_docPath`), never the original pick.
class VerificationDocPicker extends StatelessWidget {
  const VerificationDocPicker({
    super.key,
    required this.path,
    required this.onChanged,
    this.title = 'VERIFICATION DOCUMENT',
  });

  final String? path;
  final ValueChanged<String?> onChanged;
  final String title;

  // ---------- actions ----------

  Future<void> _chooseSource(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return;

    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 90,
    );
    if (picked == null || !context.mounted) return;

    final cropped = await _crop(context, picked.path);
    // User cancelled the crop screen: keep whatever we had before.
    if (cropped != null) onChanged(cropped);
  }

  Future<void> _adjust(BuildContext context) async {
    final current = path;
    if (current == null) return;
    final cropped = await _crop(context, current);
    if (cropped != null) onChanged(cropped);
  }

  Future<String?> _crop(BuildContext context, String sourcePath) async {
    final result = await ImageCropper().cropImage(
      sourcePath: sourcePath,
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 85,
      maxWidth: 2000,
      maxHeight: 2000,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Adjust document',
          toolbarColor: AppColors.primary,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: AppColors.primary,
          initAspectRatio: CropAspectRatioPreset.original,
          lockAspectRatio: false,
          hideBottomControls: false,
          aspectRatioPresets: const [
            CropAspectRatioPreset.original,
            CropAspectRatioPreset.square,
            CropAspectRatioPreset.ratio4x3,
            CropAspectRatioPreset.ratio16x9,
          ],
        ),
        IOSUiSettings(
          title: 'Adjust document',
          doneButtonTitle: 'Done',
          cancelButtonTitle: 'Cancel',
          aspectRatioLockEnabled: false,
        ),
        if (kIsWeb)
          WebUiSettings(
            context: context,
            presentStyle: WebPresentStyle.dialog,
            size: const CropperSize(width: 420, height: 420),
          ),
      ],
    );
    return result?.path;
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final hasImage = path != null && path!.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: Color(0xFF3D4A47),
            ),
          ),
          const SizedBox(height: 10),
          if (!hasImage) _emptyState(context) else _preview(context),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _chooseSource(context),
      child: Container(
        height: 150,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withOpacity(0.35)),
          color: AppColors.primary.withOpacity(0.05),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate_outlined,
                size: 34, color: AppColors.primary),
            const SizedBox(height: 8),
            Text(
              'Upload ID / student card',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(BuildContext context) {
    final image = kIsWeb ? Image.network(path!) : Image.file(File(path!));

    return Column(
      children: [
        GestureDetector(
          // Tap or double-tap the preview to crop / reposition again.
          onTap: () => _adjust(context),
          onDoubleTap: () => _adjust(context),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: image,
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.crop, size: 14, color: Colors.white),
                          SizedBox(width: 4),
                          Text('Tap to adjust',
                              style: TextStyle(
                                  color: Colors.white, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            TextButton.icon(
              onPressed: () => _adjust(context),
              icon: const Icon(Icons.crop_rotate, size: 18),
              label: const Text('Adjust'),
            ),
            TextButton.icon(
              onPressed: () => _chooseSource(context),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text('Change'),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => onChanged(null),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Remove'),
            ),
          ],
        ),
      ],
    );
  }
}