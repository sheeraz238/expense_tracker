import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Where a receipt image should be picked from.
enum ReceiptSource { camera, gallery }

/// Result of attempting to pick and persist a receipt image.
sealed class ReceiptPickResult {
  const ReceiptPickResult();
}

/// The image was compressed, copied into the receipts vault, and stored.
final class ReceiptStored extends ReceiptPickResult {
  const ReceiptStored(this.path);

  /// Absolute path to the permanent local receipt copy.
  final String path;
}

/// The user backed out of the camera/gallery picker without choosing an image.
final class ReceiptCancelled extends ReceiptPickResult {
  const ReceiptCancelled();
}

/// The picker or file copy failed in a recoverable way (e.g., permission).
final class ReceiptFailure extends ReceiptPickResult {
  const ReceiptFailure(this.message);

  /// User-presentable explanation of the failure.
  final String message;
}

/// Thin wrapper around [ImagePicker] so storage logic can be unit tested
/// without platform channels.
abstract interface class ReceiptImagePicker {
  Future<XFile?> pickImage({
    required ReceiptSource source,
    double? maxWidth,
    int? imageQuality,
  });
}

/// Default [ReceiptImagePicker] backed by `image_picker`.
class ImagePickerAdapter implements ReceiptImagePicker {
  ImagePickerAdapter([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<XFile?> pickImage({
    required ReceiptSource source,
    double? maxWidth,
    int? imageQuality,
  }) {
    return _picker.pickImage(
      source: source == ReceiptSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: maxWidth,
      imageQuality: imageQuality,
    );
  }
}

/// Resolves the directory used to store the permanent receipts folder.
typedef DocumentsDirectoryProvider = Future<Directory> Function();

/// Contract for the receipt vault used by presentation layers.
abstract interface class ReceiptStorage {
  /// Picks a compressed image from [source] and copies it into `receipts/`.
  ///
  /// Never throws: returns [ReceiptCancelled] on user cancel or [ReceiptFailure]
  /// on permission/file errors.
  Future<ReceiptPickResult> pickAndStore(ReceiptSource source);

  /// Best-effort removal of a stored receipt file. Missing files and `null`
  /// paths are ignored.
  Future<void> deleteStoredReceipt(String? path);
}

/// Offline receipt vault: compresses picked images via `image_picker` options
/// and copies them into `<app documents>/receipts/`.
class ReceiptStorageService implements ReceiptStorage {
  ReceiptStorageService({
    ReceiptImagePicker? picker,
    DocumentsDirectoryProvider? documentsDirectoryProvider,
    String Function()? fileNameGenerator,
    this.maxWidth = defaultMaxWidth,
    this.imageQuality = defaultImageQuality,
  }) : _picker = picker ?? ImagePickerAdapter(),
       _documentsDirectoryProvider =
           documentsDirectoryProvider ?? getApplicationDocumentsDirectory,
       _fileNameGenerator = fileNameGenerator ?? _defaultFileName;

  static const String receiptsFolderName = 'receipts';
  static const double defaultMaxWidth = 1600;
  static const int defaultImageQuality = 75;

  static const Uuid _uuid = Uuid();

  final ReceiptImagePicker _picker;
  final DocumentsDirectoryProvider _documentsDirectoryProvider;
  final String Function() _fileNameGenerator;

  /// Maximum image dimension passed to `image_picker` for compression.
  final double maxWidth;

  /// JPEG compression quality (0-100) passed to `image_picker`.
  final int imageQuality;

  @override
  Future<ReceiptPickResult> pickAndStore(ReceiptSource source) async {
    final XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: maxWidth,
        imageQuality: imageQuality,
      );
    } on PlatformException catch (error) {
      return ReceiptFailure(_platformErrorMessage(error, source));
    } on MissingPluginException {
      return ReceiptFailure(_sourceUnavailableMessage(source));
    } catch (_) {
      return ReceiptFailure(_sourceUnavailableMessage(source));
    }

    if (picked == null) {
      return const ReceiptCancelled();
    }

    String? destinationPath;
    try {
      final sourceFile = File(picked.path);
      if (!await sourceFile.exists()) {
        return const ReceiptFailure(
          'The selected image is no longer available. Please pick it again.',
        );
      }

      final documentsDirectory = await _documentsDirectoryProvider();
      final receiptsDirectory = Directory(
        p.join(documentsDirectory.path, receiptsFolderName),
      );
      await receiptsDirectory.create(recursive: true);

      final extension = _safeExtension(picked);
      final fileName = '${_fileNameGenerator()}$extension';
      destinationPath = p.join(receiptsDirectory.path, fileName);

      await sourceFile.copy(destinationPath);
      return ReceiptStored(destinationPath);
    } on FileSystemException {
      await _deleteIfExists(destinationPath);
      return const ReceiptFailure(
        'Could not save the receipt image. Please check storage access and try again.',
      );
    } catch (_) {
      await _deleteIfExists(destinationPath);
      return const ReceiptFailure(
        'Could not save the receipt image. Please try again.',
      );
    }
  }

  @override
  Future<void> deleteStoredReceipt(String? path) async {
    await _deleteIfExists(path);
  }

  static String _defaultFileName() => _uuid.v4();

  static String _safeExtension(XFile picked) {
    final candidate = picked.name.isNotEmpty ? picked.name : picked.path;
    final extension = p.extension(candidate).toLowerCase();
    if (RegExp(r'^\.[a-z0-9]{1,5}$').hasMatch(extension)) {
      return extension;
    }
    return '.jpg';
  }

  Future<void> _deleteIfExists(String? path) async {
    if (path == null || path.isEmpty) {
      return;
    }
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Cleanup is best-effort and must never crash the UI.
    }
  }

  static String _platformErrorMessage(
    PlatformException error,
    ReceiptSource source,
  ) {
    final code = (error.code).toLowerCase();
    if (code.contains('access_denied') || code.contains('permission')) {
      return source == ReceiptSource.camera
          ? 'Camera permission denied. Enable camera access in settings.'
          : 'Photo library permission denied. Enable photo access in settings.';
    }
    if (code.contains('already_active')) {
      return 'The image picker is already open. Please finish that first.';
    }
    return _sourceUnavailableMessage(source);
  }

  static String _sourceUnavailableMessage(ReceiptSource source) {
    return source == ReceiptSource.camera
        ? 'Could not open the camera. Please try again.'
        : 'Could not open the gallery. Please try again.';
  }
}
