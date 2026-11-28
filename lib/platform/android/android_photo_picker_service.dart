import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../../core/platform/platform_interfaces.dart';

/// Android photo acquisition using `image_picker` exclusively (§Step 6.2).
///
/// Opens the system camera app for capture and Android's system Photo Picker
/// for gallery selection, requiring zero camera or storage permissions.
class AndroidPhotoPickerService implements PhotoPickerService {
  final ImagePicker _imagePicker;

  AndroidPhotoPickerService({ImagePicker? imagePicker})
      : _imagePicker = imagePicker ?? ImagePicker();

  @override
  bool get canTakePhoto => true;

  @override
  Future<Uint8List?> takePhoto() async {
    final XFile? file =
        await _imagePicker.pickImage(source: ImageSource.camera);
    if (file == null) return null;
    return file.readAsBytes();
  }

  @override
  Future<Uint8List?> pickPhoto() async {
    final XFile? file =
        await _imagePicker.pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    return file.readAsBytes();
  }

  @override
  Future<Uint8List?> retrieveLostPhoto() async {
    final LostDataResponse response = await _imagePicker.retrieveLostData();
    if (response.isEmpty) return null;
    final XFile? recovered = response.file ??
        (response.files != null && response.files!.isNotEmpty
            ? response.files!.first
            : null);
    if (recovered == null) return null;
    return recovered.readAsBytes();
  }
}
