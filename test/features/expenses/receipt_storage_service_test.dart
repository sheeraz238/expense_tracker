import 'dart:io';

import 'package:expense_tracker/features/expenses/data/receipt_storage_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

class _FakePicker implements ReceiptImagePicker {
  _FakePicker(this._onPick);

  final Future<XFile?> Function(
    ReceiptSource source,
    double? maxWidth,
    int? imageQuality,
  )
  _onPick;

  int callCount = 0;
  ReceiptSource? lastSource;
  double? lastMaxWidth;
  int? lastImageQuality;

  @override
  Future<XFile?> pickImage({
    required ReceiptSource source,
    double? maxWidth,
    int? imageQuality,
  }) {
    callCount++;
    lastSource = source;
    lastMaxWidth = maxWidth;
    lastImageQuality = imageQuality;
    return _onPick(source, maxWidth, imageQuality);
  }
}

void main() {
  late Directory tempRoot;
  late Directory documentsDir;
  late File pickedFile;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('receipt_storage_test_');
    documentsDir = Directory(p.join(tempRoot.path, 'documents'));
    pickedFile = File(p.join(tempRoot.path, 'picked.jpg'));
    await pickedFile.writeAsBytes(const <int>[1, 2, 3, 4, 5]);
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test(
    'copies picked gallery image into receipts/ with compression options',
    () async {
      final picker = _FakePicker(
        (source, maxWidth, imageQuality) async => XFile(pickedFile.path),
      );
      final service = ReceiptStorageService(
        picker: picker,
        documentsDirectoryProvider: () async => documentsDir,
        fileNameGenerator: () => 'fixed-id',
      );

      final result = await service.pickAndStore(ReceiptSource.gallery);

      expect(result, isA<ReceiptStored>());
      final storedPath = (result as ReceiptStored).path;
      expect(storedPath, p.join(documentsDir.path, 'receipts', 'fixed-id.jpg'));
      expect(await File(storedPath).readAsBytes(), const <int>[1, 2, 3, 4, 5]);
      expect(await pickedFile.exists(), isTrue);

      expect(picker.callCount, 1);
      expect(picker.lastSource, ReceiptSource.gallery);
      expect(picker.lastMaxWidth, ReceiptStorageService.defaultMaxWidth);
      expect(
        picker.lastImageQuality,
        ReceiptStorageService.defaultImageQuality,
      );
      expect(ReceiptStorageService.defaultMaxWidth, greaterThan(0));
      expect(
        ReceiptStorageService.defaultImageQuality,
        inInclusiveRange(1, 100),
      );
    },
  );

  test('uses camera source and preserves a safe image extension', () async {
    final pngSource = File(p.join(tempRoot.path, 'camera.png'));
    await pngSource.writeAsBytes(const <int>[9, 8, 7]);
    final picker = _FakePicker(
      (source, maxWidth, imageQuality) async => XFile(pngSource.path),
    );
    final service = ReceiptStorageService(
      picker: picker,
      documentsDirectoryProvider: () async => documentsDir,
      fileNameGenerator: () => 'camera-id',
      maxWidth: 1200,
      imageQuality: 70,
    );

    final result = await service.pickAndStore(ReceiptSource.camera);

    expect(result, isA<ReceiptStored>());
    expect(
      (result as ReceiptStored).path,
      p.join(documentsDir.path, 'receipts', 'camera-id.png'),
    );
    expect(picker.lastSource, ReceiptSource.camera);
    expect(picker.lastMaxWidth, 1200);
    expect(picker.lastImageQuality, 70);
  });

  test('user cancel returns ReceiptCancelled and writes nothing', () async {
    final picker = _FakePicker((_, _, _) async => null);
    final service = ReceiptStorageService(
      picker: picker,
      documentsDirectoryProvider: () async => documentsDir,
      fileNameGenerator: () => 'unused',
    );

    final result = await service.pickAndStore(ReceiptSource.gallery);

    expect(result, isA<ReceiptCancelled>());
    expect(picker.callCount, 1);
    expect(
      await Directory(p.join(documentsDir.path, 'receipts')).exists(),
      isFalse,
    );
  });

  test(
    'permission PlatformException returns typed failure without crashing',
    () async {
      final picker = _FakePicker(
        (_, _, _) async => throw PlatformException(
          code: 'photo_access_denied',
          message: 'User denied photo library access',
        ),
      );
      final service = ReceiptStorageService(
        picker: picker,
        documentsDirectoryProvider: () async => documentsDir,
        fileNameGenerator: () => 'unused',
      );

      final result = await service.pickAndStore(ReceiptSource.gallery);

      expect(result, isA<ReceiptFailure>());
      expect((result as ReceiptFailure).message, contains('permission'));
      expect(
        await Directory(p.join(documentsDir.path, 'receipts')).exists(),
        isFalse,
      );
    },
  );

  test(
    'missing picked file returns typed failure and writes nothing',
    () async {
      final missingFile = File(p.join(tempRoot.path, 'deleted.jpg'));
      final picker = _FakePicker((_, _, _) async => XFile(missingFile.path));
      final service = ReceiptStorageService(
        picker: picker,
        documentsDirectoryProvider: () async => documentsDir,
        fileNameGenerator: () => 'missing',
      );

      final result = await service.pickAndStore(ReceiptSource.gallery);

      expect(result, isA<ReceiptFailure>());
      expect(
        (result as ReceiptFailure).message,
        contains('no longer available'),
      );
      expect(
        await File(p.join(documentsDir.path, 'receipts', 'missing.jpg'))
            .exists(),
        isFalse,
      );
    },
  );

  test(
    'file-system failure while resolving storage returns typed failure',
    () async {
      final picker = _FakePicker((_, _, _) async => XFile(pickedFile.path));
      final service = ReceiptStorageService(
        picker: picker,
        documentsDirectoryProvider: () async =>
            throw const FileSystemException('Storage unavailable'),
        fileNameGenerator: () => 'failed',
      );

      final result = await service.pickAndStore(ReceiptSource.gallery);

      expect(result, isA<ReceiptFailure>());
      expect((result as ReceiptFailure).message, isNotEmpty);
    },
  );

  test('copy failure cleans up any partial destination file', () async {
    // Create a regular file where the receipts directory would go so folder
    // creation fails; the service must return a failure and not leave output.
    await documentsDir.create(recursive: true);
    final blockingFile = File(p.join(documentsDir.path, 'receipts'));
    await blockingFile.writeAsBytes(const <int>[0]);

    final picker = _FakePicker((_, _, _) async => XFile(pickedFile.path));
    final service = ReceiptStorageService(
      picker: picker,
      documentsDirectoryProvider: () async => documentsDir,
      fileNameGenerator: () => 'partial',
    );

    final result = await service.pickAndStore(ReceiptSource.gallery);

    expect(result, isA<ReceiptFailure>());
    expect(
      await File(p.join(documentsDir.path, 'receipts', 'partial.jpg')).exists(),
      isFalse,
    );
    expect(await blockingFile.exists(), isTrue);
  });

  test(
    'deleteStoredReceipt removes stored file and handles null/missing paths',
    () async {
      final service = ReceiptStorageService(
        picker: _FakePicker((_, _, _) async => null),
        documentsDirectoryProvider: () async => documentsDir,
      );
      final stored = File(p.join(documentsDir.path, 'receipts', 'old.jpg'));
      await stored.parent.create(recursive: true);
      await stored.writeAsBytes(const <int>[1]);

      await service.deleteStoredReceipt(stored.path);
      expect(await stored.exists(), isFalse);

      // Repeated, null, empty, and missing paths are all safe no-ops.
      await service.deleteStoredReceipt(stored.path);
      await service.deleteStoredReceipt(null);
      await service.deleteStoredReceipt('');
      await service.deleteStoredReceipt(
        p.join(documentsDir.path, 'receipts', 'never-existed.jpg'),
      );
    },
  );
}
