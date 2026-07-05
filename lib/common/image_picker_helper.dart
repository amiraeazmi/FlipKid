import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

class ImagePickerHelper {
  static final ImagePicker _picker = ImagePicker();

  static Future<Uint8List?> pickImageFromCamera() async {
    if (kIsWeb) return null;
    final XFile? image = await _picker.pickImage(source: ImageSource.camera);
    if (image == null) return null;
    return await image.readAsBytes();
  }

  static Future<Uint8List?> pickImageFromGallery() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image == null) return null;
    return await image.readAsBytes();
  }
}