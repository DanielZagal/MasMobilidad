/// Module: platform/offline/media/device_photo_picker.dart
/// Responsibility: Abstract camera & gallery photo capture contract
///   ([DevicePhotoPicker]) and native Android/Flutter implementation
///   ([ImagePickerDevicePhotoPicker]) backed by `image_picker`.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Enables capturing photographic evidence on Android
///     devices before compressing to `WebP` for local storage & Gemini sync.
/// Verification: Covered by `test/app/app_controller_features_test.dart` and
///   `test/widget_test.dart`.
library;

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:mas_mobilidad/backend/backend.dart';

/// Platform-agnostic interface for capturing or picking barrier evidence bytes.
abstract interface class DevicePhotoPicker {
  /// Opens the device camera and returns raw image bytes, or `null` if
  /// cancelled by the user.
  Future<Uint8List?> captureFromCamera();

  /// Opens the device gallery and returns raw image bytes, or `null` if
  /// cancelled by the user.
  Future<Uint8List?> pickFromGallery();
}

/// Native [DevicePhotoPicker] backed by `package:image_picker`.
class ImagePickerDevicePhotoPicker implements DevicePhotoPicker {
  final ImagePicker? _picker;

  /// Creates an [ImagePickerDevicePhotoPicker] with an optional injected
  /// [ImagePicker] instance.
  const ImagePickerDevicePhotoPicker({this._picker});

  ImagePicker get _resolvedPicker => _picker ?? ImagePicker();

  @override
  Future<Uint8List?> captureFromCamera() => _pick(ImageSource.camera);

  @override
  Future<Uint8List?> pickFromGallery() => _pick(ImageSource.gallery);

  Future<Uint8List?> _pick(ImageSource source) async {
    try {
      final file = await _resolvedPicker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );
      if (file == null) {
        return null;
      }
      final bytes = await file.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } on BackendException {
      rethrow;
    } catch (e) {
      throw BackendException(
        'Failed to capture barrier photo from ${source.name}',
        cause: e,
      );
    }
  }
}
