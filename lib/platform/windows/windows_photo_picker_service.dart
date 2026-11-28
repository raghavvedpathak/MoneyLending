import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../core/platform/platform_interfaces.dart';

/// Windows photo acquisition using `file_picker` with image filtering only (D33, §Step 6.2).
///
/// Offers file selection only (`canTakePhoto == false`); never imports Android plugins.
class WindowsPhotoPickerService implements PhotoPickerService {
  const WindowsPhotoPickerService();

  @override
  bool get canTakePhoto => false;

  @override
  Future<Uint8List?> takePhoto() async => null;

  @override
  Future<Uint8List?> pickPhoto() async {
    final files = await FilePicker.pickFiles(
      type: FileType.image,
    );
    if (files.isEmpty) return null;
    return files.first.readAsBytes();
  }

  @override
  Future<Uint8List?> retrieveLostPhoto() async => null;
}
