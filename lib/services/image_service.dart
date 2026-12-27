import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Picks photos and uploads them to Firebase Storage.
class ImageService {
  ImageService(this._storage);
  final FirebaseStorage _storage;
  final _picker = ImagePicker();

  Future<Uint8List?> pick(ImageSource source) async {
    // Shrinking keeps uploads fast and below the 5 MB rule.
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1400,
      maxHeight: 1400,
      imageQuality: 80,
      requestFullMetadata: false, // Do not carry the photo's GPS position.
    );
    return file?.readAsBytes();
  }

  /// Returns the storage path. Private files must be opened by path, because
  /// download URLs work for anybody who has the link.
  Future<String> uploadPrivate(String folder, String userId, Uint8List bytes) =>
      _upload(folder, userId, bytes).then((ref) => ref.fullPath);

  Future<String> uploadPublic(String folder, String userId, Uint8List bytes) =>
      _upload(folder, userId, bytes).then((ref) => ref.getDownloadURL());

  Future<Uint8List?> download(String path) =>
      _storage.ref(path).getData(5 * 1024 * 1024);

  Future<Reference> _upload(
    String folder,
    String userId,
    Uint8List bytes,
  ) async {
    final name = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = _storage.ref('$folder/$userId/$name');
    await ref
        .putData(bytes, SettableMetadata(contentType: 'image/jpeg'))
        .timeout(const Duration(seconds: 45));
    return ref;
  }
}
