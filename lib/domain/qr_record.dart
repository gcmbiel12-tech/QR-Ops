import 'package:uuid/uuid.dart';

enum QrRecordOperation { create, read, ocr }

const _uuid = Uuid();

/// A local history entry. [revision] is the last server revision observed;
/// zero means the record has not yet been acknowledged by the remote server.
class QrRecord {
  const QrRecord({
    required this.id,
    required this.operation,
    required this.symbology,
    required this.contentType,
    required this.content,
    this.name = '',
    this.description = '',
    this.isFavorite = false,
    this.category = '',
    this.visualStyle = '',
    required this.createdAt,
    this.revision = 0,
  }) : assert(revision >= 0);

  factory QrRecord.created({
    required String content,
    String contentType = 'text',
    String name = '',
    String description = '',
    String category = '',
    String visualStyle = '',
    DateTime? createdAt,
  }) {
    return QrRecord(
      id: _uuid.v4(),
      operation: QrRecordOperation.create,
      symbology: 'qr',
      contentType: contentType,
      content: content,
      name: name,
      description: description,
      category: category,
      visualStyle: visualStyle,
      createdAt: (createdAt ?? DateTime.now()).toUtc(),
    );
  }

  factory QrRecord.read({
    required String content,
    required String symbology,
    String contentType = 'text',
    String name = '',
    String description = '',
    DateTime? createdAt,
  }) {
    return QrRecord(
      id: _uuid.v4(),
      operation: QrRecordOperation.read,
      symbology: symbology,
      contentType: contentType,
      content: content,
      name: name,
      description: description,
      createdAt: (createdAt ?? DateTime.now()).toUtc(),
    );
  }

  factory QrRecord.ocr({
    required String content,
    String name = '',
    DateTime? createdAt,
  }) {
    return QrRecord(
      id: _uuid.v4(),
      operation: QrRecordOperation.ocr,
      symbology: 'text',
      contentType: 'ocr_text',
      content: content,
      name: name,
      createdAt: (createdAt ?? DateTime.now()).toUtc(),
    );
  }

  /// Generated locally so the ID remains stable if the record is later synced.
  final String id;
  final QrRecordOperation operation;
  final String symbology;
  final String contentType;
  final String content;
  final String name;
  final String description;
  final bool isFavorite;
  final String category;

  /// Encoded appearance of a created QR Code; empty means the default look.
  final String visualStyle;
  final DateTime createdAt;
  final int revision;

  /// A new, never-synced record holding this version of the content.
  QrRecord asDeviceCopy() => QrRecord(
    id: _uuid.v4(),
    operation: operation,
    symbology: symbology,
    contentType: contentType,
    content: content,
    name: name.trim().isEmpty
        ? 'Versão deste dispositivo'
        : '$name (deste dispositivo)',
    description: description,
    isFavorite: isFavorite,
    category: category,
    visualStyle: visualStyle,
    createdAt: createdAt,
  );

  QrRecord withRevision(int value) => QrRecord(
    id: id,
    operation: operation,
    symbology: symbology,
    contentType: contentType,
    content: content,
    name: name,
    description: description,
    isFavorite: isFavorite,
    category: category,
    visualStyle: visualStyle,
    createdAt: createdAt,
    revision: value,
  );
}
