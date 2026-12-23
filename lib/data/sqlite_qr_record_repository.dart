import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../domain/qr_record.dart';
import '../domain/qr_record_repository.dart';
import '../domain/qr_sync_contract.dart';
import '../domain/sync_owner_context.dart';

const _syncUuid = Uuid();

class SqliteQrRecordRepository implements QrRecordRepository, QrSyncLocalStore {
  const SqliteQrRecordRepository(this._database, {this.syncOwnerContext});

  final Database _database;
  final SyncOwnerContext? syncOwnerContext;

  @override
  Future<QrRecord> insert(QrRecord record) async {
    if (record.id.isEmpty) throw ArgumentError.value(record.id, 'record.id');
    if (record.content.trim().isEmpty) {
      throw ArgumentError.value(record.content, 'record.content');
    }

    final owner = syncOwnerContext?.userId;
    await _database.transaction((txn) async {
      await txn.insert(
        'qr_records',
        _toRow(record, ownerId: owner),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      if (owner != null && record.operation != QrRecordOperation.ocr) {
        await _enqueue(
          txn,
          owner: owner,
          record: record,
          type: QrSyncMutationType.upsert,
          baseRevision: await _nextBaseRevision(
            txn,
            owner,
            record.id,
            record.revision,
          ),
        );
      }
    });
    return record;
  }

  @override
  Future<List<QrRecord>> listLatest({
    int limit = 100,
    QrRecordOperation? operation,
  }) async {
    if (limit < 1) {
      throw ArgumentError.value(limit, 'limit', 'Must be positive.');
    }
    final owner = syncOwnerContext?.userId;
    final rows = await _database.query(
      'qr_records',
      where: operation == null
          ? _ownerClause(owner)
          : '${_ownerClause(owner)} AND operation_type = ?',
      whereArgs: [
        ..._ownerArgs(owner),
        if (operation != null) _operationToStorage(operation),
      ],
      orderBy: 'created_at_ms DESC, id DESC',
      limit: limit,
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<QrRecord?> findById(String id) async {
    final owner = syncOwnerContext?.userId;
    final rows = await _database.query(
      'qr_records',
      where: 'id = ? AND ${_ownerClause(owner)}',
      whereArgs: [id, ..._ownerArgs(owner)],
      limit: 1,
    );
    return rows.isEmpty ? null : _fromRow(rows.single);
  }

  @override
  Future<bool> deleteById(String id) async {
    final owner = syncOwnerContext?.userId;
    return _database.transaction((txn) async {
      final rows = await txn.query(
        'qr_records',
        where: 'id = ? AND ${_ownerClause(owner)}',
        whereArgs: [id, ..._ownerArgs(owner)],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final record = _fromRow(rows.single);
      if (owner != null && record.operation != QrRecordOperation.ocr) {
        final baseRevision = await _nextBaseRevision(
          txn,
          owner,
          record.id,
          record.revision,
        );
        await _enqueue(
          txn,
          owner: owner,
          record: null,
          recordId: record.id,
          type: QrSyncMutationType.delete,
          baseRevision: baseRevision,
          changedAt: DateTime.now().toUtc(),
        );
      }
      await txn.delete(
        'qr_records',
        where: 'id = ? AND ${_ownerClause(owner)}',
        whereArgs: [id, ..._ownerArgs(owner)],
      );
      return true;
    });
  }

  @override
  Future<bool> updateById(QrRecord record) async {
    final owner = syncOwnerContext?.userId;
    return _database.transaction((txn) async {
      final rows = await txn.query(
        'qr_records',
        where: 'id = ? AND ${_ownerClause(owner)}',
        whereArgs: [record.id, ..._ownerArgs(owner)],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final old = _fromRow(rows.single);
      final preserved = record.withRevision(old.revision);
      await txn.update(
        'qr_records',
        _toRow(preserved, ownerId: owner),
        where: 'id = ? AND ${_ownerClause(owner)}',
        whereArgs: [record.id, ..._ownerArgs(owner)],
      );
      if (owner != null && preserved.operation != QrRecordOperation.ocr) {
        await _enqueue(
          txn,
          owner: owner,
          record: preserved,
          type: QrSyncMutationType.upsert,
          baseRevision: await _nextBaseRevision(
            txn,
            owner,
            preserved.id,
            old.revision,
          ),
        );
      }
      return true;
    });
  }

  @override
  Future<int> pruneReadHistoryBefore(DateTime cutoffUtc) async {
    final owner = syncOwnerContext?.userId;
    return _database.transaction((txn) async {
      if (owner != null) {
        final rows = await txn.query(
          'qr_records',
          where: 'operation_type = ? AND created_at_ms < ? AND owner_id = ?',
          whereArgs: ['read', cutoffUtc.toUtc().millisecondsSinceEpoch, owner],
        );
        for (final row in rows) {
          final record = _fromRow(row);
          await _enqueue(
            txn,
            owner: owner,
            record: null,
            recordId: record.id,
            type: QrSyncMutationType.delete,
            baseRevision: await _nextBaseRevision(
              txn,
              owner,
              record.id,
              record.revision,
            ),
            changedAt: DateTime.now().toUtc(),
          );
        }
      }
      return txn.delete(
        'qr_records',
        where:
            'operation_type = ? AND created_at_ms < ? AND ${_ownerClause(owner)}',
        whereArgs: [
          'read',
          cutoffUtc.toUtc().millisecondsSinceEpoch,
          ..._ownerArgs(owner),
        ],
      );
    });
  }

  @override
  Future<int> deleteAllReadHistory() async {
    return _database.transaction((txn) async {
      final owner = syncOwnerContext?.userId;
      if (owner != null) {
        final rows = await txn.query(
          'qr_records',
          where: 'operation_type = ? AND ${_ownerClause(owner)}',
          whereArgs: ['read', ..._ownerArgs(owner)],
        );
        for (final row in rows) {
          final record = _fromRow(row);
          await _enqueue(
            txn,
            owner: owner,
            record: null,
            recordId: record.id,
            type: QrSyncMutationType.delete,
            baseRevision: await _nextBaseRevision(
              txn,
              owner,
              record.id,
              record.revision,
            ),
            changedAt: DateTime.now().toUtc(),
          );
        }
      }
      return txn.delete(
        'qr_records',
        where: 'operation_type = ? AND ${_ownerClause(owner)}',
        whereArgs: ['read', ..._ownerArgs(owner)],
      );
    });
  }

  Future<int?> _nextBaseRevision(
    Transaction txn,
    String owner,
    String recordId,
    int revision,
  ) async {
    final rows = await txn.rawQuery(
      "SELECT COUNT(*) AS count FROM qr_sync_outbox WHERE owner_id = ? AND record_id = ? AND status = 'pending' AND mutation_type = 'upsert'",
      [owner, recordId],
    );
    final pendingUpserts = (rows.single['count'] as num).toInt();
    return revision == 0 && pendingUpserts == 0
        ? null
        : revision + pendingUpserts;
  }

  Future<void> _enqueue(
    Transaction txn, {
    required String owner,
    required QrSyncMutationType type,
    required int? baseRevision,
    QrRecord? record,
    String? recordId,
    DateTime? changedAt,
  }) async {
    final requestedMs = (changedAt ?? DateTime.now())
        .toUtc()
        .millisecondsSinceEpoch;
    final previousRows = await txn.rawQuery(
      'SELECT MAX(created_at_ms) AS last_ms FROM qr_sync_outbox WHERE owner_id = ? AND record_id = ?',
      [owner, recordId ?? record!.id],
    );
    final previousMs = previousRows.single['last_ms'] as int?;
    final now = DateTime.fromMillisecondsSinceEpoch(
      previousMs == null
          ? requestedMs
          : (requestedMs > previousMs ? requestedMs : previousMs + 1),
      isUtc: true,
    );
    final mutation = QrSyncMutation(
      ownerId: owner,
      recordId: recordId ?? record!.id,
      idempotencyKey: _syncUuid.v4(),
      type: type,
      changedAt: now,
      createdAt: now,
      record: record,
      baseRevision: baseRevision,
    );
    await txn.insert('qr_sync_outbox', mutation.toStorageMap());
  }

  @override
  Future<List<QrRecord>> listUnownedRecords({
    required String ownerId,
    int limit = 1000,
  }) async {
    if (limit < 1) throw ArgumentError.value(limit, 'limit');
    final normalized = ownerId.trim();
    if (normalized.isEmpty) throw ArgumentError.value(ownerId, 'ownerId');
    final rows = await _database.rawQuery(
      "SELECT * FROM qr_records r WHERE r.owner_id IS NULL AND r.revision = 0 AND NOT EXISTS (SELECT 1 FROM qr_sync_outbox o WHERE o.record_id = r.id AND o.owner_id <> ?) ORDER BY r.created_at_ms DESC, r.id DESC LIMIT ?",
      [normalized, limit],
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<int> claimUnownedRecords(
    String ownerId, {
    required Set<String> recordIds,
  }) async {
    final normalized = ownerId.trim();
    if (normalized.isEmpty) throw ArgumentError.value(ownerId, 'ownerId');
    final ids = recordIds.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (ids.isEmpty) return 0;
    return _database.transaction((txn) async {
      var claimed = 0;
      for (var offset = 0; offset < ids.length; offset += 500) {
        final batch = ids.skip(offset).take(500).toList();
        final placeholders = List.filled(batch.length, '?').join(', ');
        claimed += await txn.rawUpdate(
          "UPDATE qr_records SET owner_id = ? WHERE id IN ($placeholders) AND owner_id IS NULL AND revision = 0 AND NOT EXISTS (SELECT 1 FROM qr_sync_outbox o WHERE o.record_id = qr_records.id AND o.owner_id <> ?)",
          [normalized, ...batch, normalized],
        );
      }
      return claimed;
    });
  }

  @override
  Future<int> deleteAllForOwner(String ownerId) {
    final normalized = ownerId.trim();
    if (normalized.isEmpty) throw ArgumentError.value(ownerId, 'ownerId');
    return _database.delete(
      'qr_records',
      where: 'owner_id = ?',
      whereArgs: [normalized],
    );
  }

  @override
  Future<void> applyRemoteRecord(
    QrRecord record, {
    required String ownerId,
  }) async {
    final owner = ownerId.trim();
    if (owner.isEmpty) {
      throw StateError('A sessão é necessária para aplicar dados remotos.');
    }
    await _database.transaction((txn) async {
      final rows = await txn.query(
        'qr_records',
        where: 'id = ?',
        whereArgs: [record.id],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final storedOwner = rows.single['owner_id'];
        final existing = _fromRow(rows.single);
        if (storedOwner != owner &&
            (storedOwner != null ||
                (existing.revision == 0 &&
                    !_sameRecordPayload(existing, record)))) {
          throw StateError(
            'O registro remoto conflita com um registro local de outra origem.',
          );
        }
        if (existing.revision > record.revision) return;
      }
      await txn.insert(
        'qr_records',
        _toRow(record, ownerId: owner),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> applyRemoteDelete(
    String recordId, {
    required int revision,
    required String ownerId,
  }) async {
    final owner = ownerId.trim();
    if (owner.isEmpty) {
      throw StateError('A sessão é necessária para aplicar dados remotos.');
    }
    await _database.transaction((txn) async {
      final rows = await txn.query(
        'qr_records',
        where: 'id = ?',
        whereArgs: [recordId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final storedOwner = rows.single['owner_id'];
      final existing = _fromRow(rows.single);
      if ((storedOwner == owner ||
              (storedOwner == null && existing.revision > 0)) &&
          existing.revision <= revision) {
        await txn.delete(
          'qr_records',
          where: storedOwner == null
              ? 'id = ? AND owner_id IS NULL'
              : 'id = ? AND owner_id = ?',
          whereArgs: storedOwner == null ? [recordId] : [recordId, owner],
        );
      }
    });
  }

  @override
  Future<void> setRevision(
    String id,
    int revision, {
    required String ownerId,
  }) async {
    final owner = ownerId.trim();
    if (owner.isEmpty) return;
    await _database.update(
      'qr_records',
      {'revision': revision},
      where: 'id = ? AND owner_id = ?',
      whereArgs: [id, owner],
    );
  }

  Map<String, Object?> _toRow(QrRecord record, {String? ownerId}) => {
    'id': record.id,
    'owner_id': ownerId,
    'operation_type': _operationToStorage(record.operation),
    'symbology': record.symbology,
    'content_type': record.contentType,
    'content': record.content,
    'name': record.name,
    'description': record.description,
    'is_favorite': record.isFavorite ? 1 : 0,
    'category': record.category,
    'visual_style': record.visualStyle,
    'created_at_ms': record.createdAt.toUtc().millisecondsSinceEpoch,
    'revision': record.revision,
  };

  String _ownerClause(String? owner) =>
      owner == null ? 'owner_id IS NULL' : 'owner_id = ?';

  List<Object?> _ownerArgs(String? owner) => owner == null ? [] : [owner];

  bool _sameRecordPayload(QrRecord a, QrRecord b) =>
      a.id == b.id &&
      a.operation == b.operation &&
      a.symbology == b.symbology &&
      a.contentType == b.contentType &&
      a.content == b.content &&
      a.name == b.name &&
      a.description == b.description &&
      a.isFavorite == b.isFavorite &&
      a.category == b.category &&
      a.visualStyle == b.visualStyle &&
      a.createdAt.toUtc().millisecondsSinceEpoch ==
          b.createdAt.toUtc().millisecondsSinceEpoch;

  QrRecord _fromRow(Map<String, Object?> row) {
    final operation = switch (row['operation_type']) {
      'create' => QrRecordOperation.create,
      'read' => QrRecordOperation.read,
      'ocr' => QrRecordOperation.ocr,
      final value => throw FormatException(
        'Operação desconhecida no histórico: $value',
      ),
    };
    return QrRecord(
      id: row['id']! as String,
      operation: operation,
      symbology: row['symbology']! as String,
      contentType: row['content_type']! as String,
      content: row['content']! as String,
      name: row['name'] as String? ?? '',
      description: row['description'] as String? ?? '',
      isFavorite: (row['is_favorite'] as int? ?? 0) == 1,
      category: row['category'] as String? ?? '',
      visualStyle: row['visual_style'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        row['created_at_ms']! as int,
        isUtc: true,
      ),
      revision: row['revision'] as int? ?? 0,
    );
  }

  String _operationToStorage(QrRecordOperation operation) =>
      switch (operation) {
        QrRecordOperation.create => 'create',
        QrRecordOperation.read => 'read',
        QrRecordOperation.ocr => 'ocr',
      };
}
