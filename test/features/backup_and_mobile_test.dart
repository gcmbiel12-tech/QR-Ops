import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/data/app_database.dart';
import 'package:qr_ops/data/qr_backup.dart';
import 'package:qr_ops/data/sqlite_qr_record_repository.dart';
import 'package:qr_ops/domain/qr_record.dart';
import 'package:qr_ops/features/auth/qr_backup_section.dart';
import 'package:qr_ops/features/auth/qr_storage_summary_card.dart';
import 'package:qr_ops/features/qr_history/qr_library_page.dart';
import 'package:qr_ops/features/qr_scan/qr_scan_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late List<Database> databases;

  Future<SqliteQrRecordRepository> openRepository() async {
    final database = await AppDatabase(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    ).open();
    databases.add(database);
    return SqliteQrRecordRepository(database);
  }

  setUpAll(sqfliteFfiInit);
  setUp(() => databases = []);
  tearDown(() async {
    for (final database in databases) {
      await database.close();
    }
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> showOnPhone(WidgetTester tester, Widget page) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 667);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
    await settle(tester);
  }

  QrRecord fullRecord() => QrRecord(
    id: 'id-1',
    operation: QrRecordOperation.create,
    symbology: 'qr',
    contentType: 'wifi',
    content: 'WIFI:T:WPA;S:Café;P:x"y;;',
    name: 'Loja',
    description: 'Balcão',
    isFavorite: true,
    category: 'Trabalho',
    visualStyle: '{"frame":"text"}',
    createdAt: DateTime.utc(2026, 12, 23, 10),
  );

  test('a backup restores every field and never overwrites', () async {
    final source = await openRepository();
    await source.insert(fullRecord());
    await source.insert(QrRecord.ocr(content: 'texto'));
    await source.insert(QrRecord.read(content: 'lido', symbology: 'ean-13'));
    final backup = await QrBackup(source).export();
    expect(backup.count, 3);

    // In-memory databases are shared until the last one is closed.
    await databases.removeLast().close();
    final target = await openRepository();
    expect(await target.listLatest(), isEmpty);
    final first = await QrBackup(target).import(backup.bytes);
    expect((first.added, first.alreadyPresent, first.failed), (3, 0, 0));
    final copy = (await target.findById('id-1'))!;
    final original = fullRecord();
    expect(copy.content, original.content);
    expect(copy.contentType, original.contentType);
    expect(copy.name, original.name);
    expect(copy.description, original.description);
    expect(copy.isFavorite, isTrue);
    expect(copy.category, original.category);
    expect(copy.visualStyle, original.visualStyle);
    expect(copy.createdAt, original.createdAt);

    await target.updateById(
      QrRecord(
        id: 'id-1',
        operation: QrRecordOperation.create,
        symbology: 'qr',
        contentType: 'wifi',
        content: original.content,
        name: 'Nome mais novo',
        createdAt: original.createdAt,
      ),
    );
    final second = await QrBackup(target).import(backup.bytes);
    expect((second.added, second.alreadyPresent, second.failed), (0, 3, 0));
    expect((await target.findById('id-1'))!.name, 'Nome mais novo');
  });

  test('rejects other files and skips only the broken records', () async {
    final repository = await openRepository();
    final backup = QrBackup(repository);
    Uint8List json(Object? value) => utf8.encode(jsonEncode(value));
    for (final bytes in [
      utf8.encode('texto qualquer'),
      Uint8List.fromList([0xff, 0xd8, 0xff]),
      json([1]),
      json({'format': 'outro', 'version': 1, 'records': <Object>[]}),
      json({'format': 'qr-ops-backup', 'version': 1}),
    ]) {
      await expectLater(backup.import(bytes), throwsFormatException);
    }
    Map<String, Object?> row(String id, Object? content) => {
      'id': id,
      'operation': 'create',
      'symbology': 'qr',
      'content_type': 'text',
      'content': content,
      'created_at': '2026-12-23T10:00:00.000Z',
    };
    final result = await backup.import(
      json({
        'format': 'qr-ops-backup',
        'version': 1,
        'records': [
          row('ok', 'conteúdo'),
          row('ok', 'repetido'),
          row('vazio', ' '),
          row('numero', 3),
          row('grande', 'x' * 3000),
          'lixo',
        ],
      }),
    );
    expect((result.added, result.alreadyPresent, result.failed), (1, 1, 4));
    expect((await repository.listLatest()).single.content, 'conteúdo');
  });

  testWidgets('backup section saves, restores and explains a wrong file', (
    tester,
  ) async {
    final repository = (await tester.runAsync(openRepository))!;
    await tester.runAsync(() => repository.insert(fullRecord()));
    Uint8List? saved;
    Uint8List? picked;
    var imported = 0;
    await showOnPhone(
      tester,
      QrBackupSection(
        repository: repository,
        onImported: () => imported++,
        saveFile: (name, bytes) async => saved = bytes,
        pickFile: () async => picked,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('qr-backup-export')));
    await settle(tester);
    expect(find.text('Backup criado com 1 item.'), findsOneWidget);

    await tester.runAsync(() => repository.deleteById('id-1'));
    picked = saved;
    await tester.tap(find.byKey(const ValueKey('qr-backup-import')));
    await settle(tester);
    expect(find.text('Trouxemos 1 item.'), findsOneWidget);
    expect(imported, 1);

    picked = utf8.encode('{}');
    await tester.tap(find.byKey(const ValueKey('qr-backup-import')));
    await settle(tester);
    expect(
      find.text('Este arquivo não é um backup do QR Ops.'),
      findsOneWidget,
    );

    picked = null;
    await tester.tap(find.byKey(const ValueKey('qr-backup-import')));
    await settle(tester);
    expect(find.byKey(const ValueKey('qr-backup-message')), findsNothing);
  });

  testWidgets('the storage card offers the backup', (tester) async {
    final repository = (await tester.runAsync(openRepository))!;
    await showOnPhone(
      tester,
      SingleChildScrollView(
        child: QrStorageSummaryCard(repository: repository),
      ),
    );
    expect(find.byKey(const ValueKey('qr-backup-export')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone library leaves room for the list and filters by type', (
    tester,
  ) async {
    final repository = (await tester.runAsync(openRepository))!;
    await tester.runAsync(() async {
      await repository.insert(fullRecord());
      for (var i = 0; i < 6; i++) {
        await repository.insert(QrRecord.created(content: 'item $i'));
      }
    });
    await showOnPhone(
      tester,
      QrLibraryPage(repository: repository, refreshToken: 0),
    );
    expect(tester.takeException(), isNull);
    final cards = find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> &&
          key.value.startsWith('qr-library-card-');
    });
    // Two rows in sight: the first whole and part of the second.
    final visible = cards.evaluate().where(
      (card) => tester.getRect(find.byWidget(card.widget)).top < 560,
    );
    expect(visible.length, greaterThanOrEqualTo(4));

    await tester.tap(find.byKey(const ValueKey('qr-library-type-wifi')));
    await tester.pumpAndSettle();
    expect(cards, findsOneWidget);
    expect(find.text('Loja'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('qr-library-toggle-view')));
    await tester.pumpAndSettle();
    expect(cards, findsNothing);
    expect(find.byType(ListTile), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('qr-library-toggle-filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('qr-library-favorites-filter')));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget, reason: 'active filter badge');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the camera button is visible without scrolling on a phone', (
    tester,
  ) async {
    await showOnPhone(
      tester,
      QrScanPage(
        isActive: true,
        previewBuilder: (_, _, _) => const SizedBox.expand(),
      ),
    );
    final button = tester.getRect(find.byKey(const ValueKey('qr-scan-start')));
    expect(button.bottom, lessThan(400));
  });
}
