import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/idb_client_memory.dart';
import 'package:qr_ops/data/app_database.dart';
import 'package:qr_ops/data/indexed_db_qr_record_repository.dart';
import 'package:qr_ops/data/indexed_db_qr_sync_outbox.dart';
import 'package:qr_ops/data/qr_sync_service.dart';
import 'package:qr_ops/data/sqlite_qr_record_repository.dart';
import 'package:qr_ops/data/sqlite_qr_sync_outbox.dart';
import 'package:qr_ops/domain/qr_record.dart';
import 'package:qr_ops/domain/qr_record_repository.dart';
import 'package:qr_ops/domain/qr_sync_contract.dart';
import 'package:qr_ops/domain/sync_owner_context.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

typedef _Stores = (QrRecordRepository, PersistentQrSyncOutbox);

void main() {
  setUpAll(sqfliteFfiInit);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final backends = <String, Future<_Stores> Function(SyncOwnerContext)>{
    'SQLite': (owner) async {
      final database = await AppDatabase(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      ).open();
      addTearDown(database.close);
      return (
        SqliteQrRecordRepository(database, syncOwnerContext: owner),
        SqliteQrSyncOutbox(database),
      );
    },
    'IndexedDB': (owner) async {
      final factory = newIdbFactoryMemory();
      final repository = IndexedDbQrRecordRepository(
        factory: factory,
        syncOwnerContext: owner,
      );
      final outbox = IndexedDbQrSyncOutbox(factory: factory);
      addTearDown(repository.close);
      addTearDown(outbox.close);
      return (repository, outbox);
    },
  };

  for (final MapEntry(key: name, value: open) in backends.entries) {
    group(name, () {
      late SyncOwnerContext owner;
      late QrRecordRepository repository;
      late PersistentQrSyncOutbox outbox;
      late _FakeCloud cloud;
      late QrSyncService service;

      setUp(() async {
        owner = SyncOwnerContext()..update('user-a');
        (repository, outbox) = await open(owner);
        cloud = _FakeCloud();
        service = QrSyncService(
          localRepository: repository,
          outbox: outbox,
          transport: cloud,
          ownerContext: owner,
        );
      });

      /// Leaves one record edited here and, first, on another device.
      Future<QrRecord> createConflict() async {
        final record = await repository.insert(
          QrRecord.created(content: 'content', name: 'original'),
        );
        await service.syncOnce('user-a');
        cloud.records[record.id] = _renamed(record, 'cloud', revision: 2);
        await repository.updateById(_renamed(record, 'device'));
        await service.syncOnce('user-a');
        return record;
      }

      test('reports a conflict instead of hiding it', () async {
        var notifications = 0;
        final record = await createConflict();
        service.changes.addListener(() => notifications++);

        final conflict = (await service.conflicts('user-a')).single;
        expect(conflict.recordId, record.id);
        expect(conflict.localRecord?.name, 'device');
        await service.syncOnce('user-a');
        expect(notifications, 0);
      });

      test('using the cloud version replaces the local one', () async {
        final record = await createConflict();
        await service.resolveConflict(
          'user-a',
          record.id,
          QrSyncConflictChoice.useCloud,
        );
        await service.syncOnce('user-a');

        expect(await service.conflicts('user-a'), isEmpty);
        final stored = (await repository.listLatest()).single;
        expect((stored.name, stored.revision), ('cloud', 2));

        // The record synchronizes again after the conflict.
        await repository.updateById(_renamed(stored, 'edited again'));
        final report = await service.syncOnce('user-a');
        expect((report.applied, report.conflicts), (1, 0));
        expect(cloud.records[record.id]?.name, 'edited again');
      });

      test('keeping both preserves each version as its own record', () async {
        final record = await createConflict();
        await service.resolveConflict(
          'user-a',
          record.id,
          QrSyncConflictChoice.keepBoth,
        );
        await service.syncOnce('user-a');

        expect((await repository.listLatest()).map((r) => r.name).toSet(), {
          'cloud',
          'device (deste dispositivo)',
        });
        expect(cloud.records, hasLength(2));
        expect(await service.conflicts('user-a'), isEmpty);
      });

      test('a refused deletion can be undone from the cloud', () async {
        final record = await repository.insert(QrRecord.created(content: 'x'));
        await service.syncOnce('user-a');
        cloud.records[record.id] = _renamed(record, 'cloud', revision: 2);
        await repository.deleteById(record.id);
        await service.syncOnce('user-a');

        expect((await service.conflicts('user-a')).single.localRecord, isNull);
        await service.resolveConflict(
          'user-a',
          record.id,
          QrSyncConflictChoice.useCloud,
        );
        await service.syncOnce('user-a');
        expect((await repository.listLatest()).single.name, 'cloud');
      });

      test(
        'importing brings QR codes and OCR texts, uploads only QR',
        () async {
          owner.update(null);
          await repository.insert(QrRecord.created(content: 'before sign-in'));
          await repository.insert(QrRecord.ocr(content: 'scanned text'));
          owner.update('user-a');
          expect(await repository.listLatest(), isEmpty);
          expect(await service.localRecordsForImport('user-a'), hasLength(2));

          await service.importLocalRecords(
            ownerId: 'user-a',
            consentGranted: true,
          );
          await service.syncOnce('user-a');

          expect(await repository.listLatest(), hasLength(2));
          expect(cloud.records.values.single.content, 'before sign-in');
          expect(await service.localRecordsForImport('user-a'), isEmpty);
        },
      );

      test('overlapping syncs share a single run', () async {
        cloud.gate = Completer<void>();
        final first = service.syncOnce('user-a');
        final second = service.syncOnce('user-a');
        cloud.gate!.complete();
        await Future.wait([first, second]);
        expect(cloud.fetches, 1);
        await service.syncOnce('user-a');
        expect(cloud.fetches, 2);
      });
    });
  }
}

QrRecord _renamed(QrRecord record, String name, {int? revision}) => QrRecord(
  id: record.id,
  operation: record.operation,
  symbology: record.symbology,
  contentType: record.contentType,
  content: record.content,
  name: name,
  createdAt: record.createdAt,
  revision: revision ?? record.revision,
);

/// Applies the same revision rules as the `apply_qr_sync_batch` function.
class _FakeCloud implements QrSyncPullTransport {
  final records = <String, QrRecord>{};
  final tombstones = <String, int>{};
  Completer<void>? gate;
  int fetches = 0;

  @override
  Future<List<QrSyncApplyResult>> applyBatch(
    String ownerId,
    List<QrSyncMutation> mutations,
  ) async => [for (final mutation in mutations) _apply(mutation)];

  QrSyncApplyResult _apply(QrSyncMutation mutation) {
    final id = mutation.recordId;
    final current = records[id];
    if (tombstones.containsKey(id) ||
        current?.revision != mutation.baseRevision) {
      return QrSyncApplyResult(
        mutation.idempotencyKey,
        QrSyncApplyStatus.conflict,
        revision: current?.revision,
        recordId: id,
      );
    }
    final revision = (current?.revision ?? 0) + 1;
    if (mutation.record case final record?) {
      records[id] = record.withRevision(revision);
    } else {
      records.remove(id);
      tombstones[id] = revision;
    }
    return QrSyncApplyResult(
      mutation.idempotencyKey,
      QrSyncApplyStatus.applied,
      revision: revision,
      recordId: id,
    );
  }

  @override
  Future<QrSyncSnapshot> fetchSnapshot(String ownerId) async {
    fetches++;
    await gate?.future;
    return QrSyncSnapshot(
      records: records.values.toList(),
      tombstones: Map.of(tombstones),
    );
  }
}
