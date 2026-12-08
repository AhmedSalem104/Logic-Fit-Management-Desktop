part of 'store_repository.dart';

extension StoreAttachments on StoreRepository {
  Future<Directory> attachmentDirectory() async {
    final files = await _read('PRAGMA database_list');
    final path =
        files.where((r) => r['name'] == 'main').single['file'] as String;
    if (path.isEmpty) throw const StoreFailure('storeFileDatabaseRequired');
    return Directory('$path.store-files');
  }

  Future<String> attach({
    required String operationId,
    required String path,
    String? documentId,
    String? productId,
  }) async {
    await authorize(
      productId == null ? StoreAction.collect : StoreAction.catalog,
      write: true,
    );
    if (documentId != null) {
      final doc = await _one('store_documents', documentId);
      if (doc['kind'] != 'sale') {
        await authorize(StoreAction.reports, write: true);
      }
    }
    if (productId != null) await _one('store_products', productId);
    if ((documentId == null) == (productId == null)) {
      throw const StoreFailure('storeInvalidLine');
    }
    final file = File(path), length = await File(path).length();
    if (length <= 0 || length > 10 * 1024 * 1024) {
      throw const StoreFailure('storeAttachmentInvalid');
    }
    final bytes = await file.readAsBytes();
    final mime =
        bytes.length >= 8 &&
            bytes.take(8).join(',') == '137,80,78,71,13,10,26,10'
        ? 'image/png'
        : bytes.length >= 3 &&
              bytes[0] == 255 &&
              bytes[1] == 216 &&
              bytes[2] == 255
        ? 'image/jpeg'
        : bytes.length >= 5 &&
              ascii.decode(bytes.take(5).toList(), allowInvalid: true) ==
                  '%PDF-'
        ? 'application/pdf'
        : null;
    if (mime == null || (productId != null && mime == 'application/pdf')) {
      throw const StoreFailure('storeAttachmentInvalid');
    }
    final hash = sha256.convert(bytes).toString(),
        name = path.split(RegExp(r'[/\\]')).last;
    final extension = mime == 'image/png'
            ? 'png'
            : mime == 'image/jpeg'
            ? 'jpg'
            : 'pdf',
        relative = '$hash.$extension';
    // Files are content-addressed. Never overwrite a prior attachment. Metadata
    // commits separately from financial documents; failure cannot undo a sale.
    final root = await attachmentDirectory();
    await root.create(recursive: true);
    final target = File('${root.path}/$relative');
    if (await target.exists()) {
      if (sha256.convert(await target.readAsBytes()).toString() != hash) {
        throw const StoreFailure('storeAttachmentInvalid');
      }
    } else {
      final temp = File('${root.path}/${StoreRepository.uuid.v4()}.tmp');
      await temp.writeAsBytes(bytes, flush: true);
      try {
        await temp.rename(target.path);
      } catch (_) {
        if (await temp.exists()) await temp.delete();
        rethrow;
      }
    }
    return _mutate(
      operationId,
      productId == null ? StoreAction.collect : StoreAction.catalog,
      'attachment',
      {
        'document': documentId,
        'product': productId,
        'sha256': hash,
        'name': name,
      },
      () async {
        if (productId != null) {
          await _one('store_products', productId);
        }
        if (documentId != null) {
          final doc = await _one('store_documents', documentId);
          if (doc['kind'] != 'sale') {
            await authorize(StoreAction.reports, write: true);
          }
        }
        final id = StoreRepository.uuid.v4();
        await _insert('store_attachments', {
          'id': id,
          'branch_id': branchId,
          'document_id': documentId,
          'product_id': productId,
          'relative_path': relative,
          'name': name,
          'mime': mime,
          'sha256': hash,
          'bytes': length,
          'actor_id': actorId,
          'at': now,
        });
        return id;
      },
    );
  }

  Future<File> attachment(String id) async {
    await authorize(StoreAction.read);
    final row = await _one('store_attachments', id);
    if (row['document_id'] != null) await details(row['document_id'] as String);
    final relative = row['relative_path'] as String;
    if (!RegExp(r'^[a-f0-9]{64}\.(png|jpg|pdf)$').hasMatch(relative)) {
      throw const StoreFailure('storeAttachmentInvalid');
    }
    final file = File('${(await attachmentDirectory()).path}/$relative');
    if (!await file.exists() ||
        sha256.convert(await file.readAsBytes()).toString() != row['sha256']) {
      throw const StoreFailure('storeAttachmentInvalid');
    }
    return file;
  }
}
