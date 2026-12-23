import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/domain/qr_record.dart';
import 'package:qr_ops/domain/qr_record_repository.dart';
import 'package:qr_ops/features/qr_history/qr_history_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('copies the content directly from a history item', (
    tester,
  ) async {
    const content = 'Texto completo para copiar do histórico';
    final repository = _MemoryQrRecordRepository([
      QrRecord.read(
        content: content,
        symbology: 'qr',
        createdAt: DateTime.utc(2026, 10, 24),
      ),
    ]);
    final copiedData = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedData.add(
              (call.arguments as Map<Object?, Object?>)['text'] as String,
            );
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QrHistoryPage(
            repository: repository,
            refreshToken: 0,
            isActive: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(ValueKey('qr-history-copy-${repository.records.single.id}')),
    );
    await tester.pumpAndSettle();

    expect(copiedData, [content]);
    expect(
      find.text('Conteúdo copiado para a área de transferência.'),
      findsOneWidget,
    );
  });

  testWidgets('masks contact data in history but copies the full value', (
    tester,
  ) async {
    const content = '''BEGIN:VCARD
VERSION:3.0
FN:Maria Silva
TEL;TYPE=CELL:+55 11 99999-1234
EMAIL;TYPE=INTERNET:maria.silva@example.com
END:VCARD''';
    final repository = _MemoryQrRecordRepository([
      QrRecord.read(
        content: content,
        symbology: 'qr',
        contentType: 'vcard',
        createdAt: DateTime.utc(2026, 10, 24),
      ),
    ]);
    final copiedData = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedData.add(
              (call.arguments as Map<Object?, Object?>)['text'] as String,
            );
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QrHistoryPage(
            repository: repository,
            refreshToken: 0,
            isActive: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('TEL;TYPE=CELL:•••• 34'), findsOneWidget);
    expect(find.textContaining('+55 11 99999-1234'), findsNothing);
    expect(find.textContaining('maria.silva@example.com'), findsNothing);

    await tester.tap(
      find.byKey(ValueKey('qr-history-copy-${repository.records.single.id}')),
    );
    await tester.pumpAndSettle();
    expect(copiedData, [content]);

    await tester.tap(find.textContaining('BEGIN:VCARD'));
    await tester.pumpAndSettle();
    expect(find.text('Copiar conteúdo completo'), findsOneWidget);
    expect(find.textContaining('+55 11 99999-1234'), findsNothing);
  });

  testWidgets('shows bulk result actions when history items are selected', (
    tester,
  ) async {
    final repository = _MemoryQrRecordRepository([
      QrRecord.read(
        content: 'https://example.com/selected',
        symbology: 'qr',
        createdAt: DateTime.utc(2026, 10, 24),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QrHistoryPage(
            repository: repository,
            refreshToken: 0,
            isActive: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(ValueKey('qr-history-select-${repository.records.single.id}')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('qr-history-copy-selected')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('qr-history-download-selected')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('qr-history-share-selected')),
      findsOneWidget,
    );
  });

  testWidgets('searches history by record name and description', (
    tester,
  ) async {
    const content = 'https://example.com/asset/42';
    final repository = _MemoryQrRecordRepository([
      QrRecord.read(
        content: content,
        symbology: 'qr',
        contentType: 'url',
        name: 'Inventário',
        description: 'Setor manutenção',
        createdAt: DateTime.utc(2026, 10, 24),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QrHistoryPage(
            repository: repository,
            refreshToken: 0,
            isActive: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(content), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('qr-history-search')),
      'manutenção',
    );
    await tester.pumpAndSettle();

    expect(find.text(content), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('qr-history-search')),
      'não existe',
    );
    await tester.pumpAndSettle();

    expect(find.text(content), findsNothing);
  });
}

class _MemoryQrRecordRepository implements QrRecordRepository {
  _MemoryQrRecordRepository(this.records);

  final List<QrRecord> records;

  @override
  Future<QrRecord> insert(QrRecord record) async {
    records.add(record);
    return record;
  }

  @override
  Future<List<QrRecord>> listLatest({
    int limit = 100,
    QrRecordOperation? operation,
  }) async => records.reversed.take(limit).toList(growable: false);

  @override
  Future<QrRecord?> findById(String id) async {
    for (final record in records) {
      if (record.id == id) return record;
    }
    return null;
  }

  @override
  Future<int> pruneReadHistoryBefore(DateTime cutoffUtc) async => 0;

  @override
  Future<int> deleteAllReadHistory() async => 0;

  @override
  Future<bool> deleteById(String id) async => false;

  @override
  Future<bool> updateById(QrRecord record) async => false;
}
