import 'dart:convert';
import 'dart:typed_data';

import '../domain/qr_record.dart';
import '../domain/qr_record_repository.dart';

class QrBackupImportResult {
  const QrBackupImportResult({
    required this.added,
    required this.alreadyPresent,
    required this.failed,
  });

  final int added;
  final int alreadyPresent;
  final int failed;
}

/// Reads and writes the file that moves the library between devices.
class QrBackup {
  const QrBackup(this._repository);

  static const maxFileBytes = 50 * 1024 * 1024;
  static const _format = 'qr-ops-backup';
  static const _version = 1;
  static const _allRecords = 1 << 30;

  /// The most a QR Code can hold, in bytes.
  static const _maxQrBytes = 2953;

  final QrRecordRepository _repository;

  Future<({Uint8List bytes, int count})> export() async {
    final records = await _repository.listLatest(limit: _allRecords);
    final text = jsonEncode({
      'format': _format,
      'version': _version,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'records': [for (final record in records) _toJson(record)],
    });
    return (bytes: utf8.encode(text), count: records.length);
  }

  /// Adds the records missing here and never changes the existing ones.
  /// Throws a [FormatException] when [bytes] is not a QR Ops backup.
  Future<QrBackupImportResult> import(Uint8List bytes) async {
    final Object? data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, dynamic> ||
        data['format'] != _format ||
        data['version'] != _version) {
      throw const FormatException('Not a QR Ops backup.');
    }
    final rows = data['records'];
    if (rows is! List) throw const FormatException('Missing records.');

    final knownIds = {
      for (final record in await _repository.listLatest(limit: _allRecords))
        record.id,
    };
    var added = 0;
    var alreadyPresent = 0;
    var failed = 0;
    for (final row in rows) {
      final record = _fromJson(row);
      if (record == null) {
        failed++;
      } else if (knownIds.contains(record.id)) {
        alreadyPresent++;
      } else {
        try {
          await _repository.insert(record);
          knownIds.add(record.id);
          added++;
        } on Object {
          failed++;
        }
      }
    }
    return QrBackupImportResult(
      added: added,
      alreadyPresent: alreadyPresent,
      failed: failed,
    );
  }

  static Map<String, Object?> _toJson(QrRecord record) => {
    'id': record.id,
    'operation': record.operation.name,
    'symbology': record.symbology,
    'content_type': record.contentType,
    'content': record.content,
    'name': record.name,
    'description': record.description,
    'is_favorite': record.isFavorite,
    'category': record.category,
    'visual_style': record.visualStyle,
    'created_at': record.createdAt.toIso8601String(),
  };

  static QrRecord? _fromJson(Object? row) {
    if (row is! Map<String, dynamic>) return null;
    try {
      final record = QrRecord(
        id: row['id'] as String,
        operation: QrRecordOperation.values.byName(row['operation'] as String),
        symbology: row['symbology'] as String,
        contentType: row['content_type'] as String,
        content: row['content'] as String,
        name: row['name'] as String? ?? '',
        description: row['description'] as String? ?? '',
        isFavorite: row['is_favorite'] as bool? ?? false,
        category: row['category'] as String? ?? '',
        visualStyle: row['visual_style'] as String? ?? '',
        createdAt: DateTime.parse(row['created_at'] as String).toUtc(),
      );
      final tooLong =
          record.operation == QrRecordOperation.create &&
          utf8.encode(record.content).length > _maxQrBytes;
      return record.id.trim().isEmpty ||
              record.content.trim().isEmpty ||
              tooLong
          ? null
          : record;
    } on Object {
      return null;
    }
  }
}
