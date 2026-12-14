import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

class PickedImageData {
  final Uint8List bytes;
  final String fileName;
  final bool isSample;

  const PickedImageData({
    required this.bytes,
    required this.fileName,
    this.isSample = false,
  });

  int get sizeBytes => bytes.length;

  String get formattedSize {
    final kb = sizeBytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(0)} KB';
    }
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }
}

class ImageInputService {
  final ImagePicker _picker;

  ImageInputService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  Future<PickedImageData?> captureFromCamera() {
    return _pickAndCompress(ImageSource.camera);
  }

  Future<PickedImageData?> pickFromGallery() {
    return _pickAndCompress(ImageSource.gallery);
  }

  /// Picks one or more images from the gallery and compresses each one.
  Future<List<PickedImageData>> pickMultipleFromGallery() async {
    final List<XFile> files = await _picker.pickMultiImage(
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 90,
      requestFullMetadata: false,
    );
    if (files.isEmpty) return const <PickedImageData>[];

    final results = <PickedImageData>[];
    for (final file in files) {
      results.add(await _compressXFile(file));
    }
    return results;
  }

  /// Compresses raw image bytes (e.g. after trimming) to JPEG when supported,
  /// falling back to the original bytes cleanly if compression is unavailable.
  Future<PickedImageData> compressBytes({
    required Uint8List bytes,
    required String fileName,
    bool isSample = false,
  }) async {
    Uint8List finalBytes = bytes;
    try {
      final compressed = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 1280,
        minHeight: 1280,
        quality: 85,
        format: CompressFormat.jpeg,
      );
      if (compressed.isNotEmpty) {
        finalBytes = compressed;
      }
    } catch (_) {
      finalBytes = bytes;
    }

    return PickedImageData(
      bytes: finalBytes,
      fileName: fileName,
      isSample: isSample,
    );
  }

  /// Produces a compact JPEG preview suitable for storing alongside recent
  /// decision history in local Hive storage and Firestore documents.
  Future<Uint8List> createHistoryPreviewBytes(Uint8List bytes) async {
    try {
      final compressed = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 720,
        minHeight: 720,
        quality: 72,
        format: CompressFormat.jpeg,
      );
      if (compressed.isNotEmpty) {
        return compressed;
      }
    } catch (_) {
      // Fallback to original bytes when native compression is unavailable.
    }
    return bytes;
  }

  Future<PickedImageData?> _pickAndCompress(ImageSource source) async {
    final XFile? file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 90,
      requestFullMetadata: false,
    );

    if (file == null) {
      return null;
    }

    return _compressXFile(file);
  }

  Future<PickedImageData> _compressXFile(XFile file) async {
    Uint8List? compressedBytes;
    if (!kIsWeb) {
      try {
        compressedBytes = await FlutterImageCompress.compressWithFile(
          file.path,
          minWidth: 1280,
          minHeight: 1280,
          quality: 80,
          format: CompressFormat.jpeg,
        );
      } catch (_) {
        // Fallback to in-memory compression or original bytes if native compressor fails.
      }
    }

    if (compressedBytes == null || compressedBytes.isEmpty) {
      final rawBytes = await file.readAsBytes();
      try {
        compressedBytes = await FlutterImageCompress.compressWithList(
          rawBytes,
          minWidth: 1280,
          minHeight: 1280,
          quality: 80,
          format: CompressFormat.jpeg,
        );
      } catch (_) {
        compressedBytes = rawBytes;
      }
    }

    return PickedImageData(
      bytes: compressedBytes,
      fileName: file.name,
    );
  }
}
