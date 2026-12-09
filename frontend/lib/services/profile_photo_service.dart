import 'package:image_picker/image_picker.dart';

/// Memilih foto dari kamera/galeri. Pengunggahan ke server dilakukan
/// oleh AuthService.
class ProfilePhotoService {
  final ImagePicker _picker = ImagePicker();

  /// Path file foto pilihan, atau null jika user membatalkan.
  Future<String?> pick(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 800,
      imageQuality: 80,
    );
    return picked?.path;
  }
}