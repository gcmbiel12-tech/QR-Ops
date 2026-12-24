import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/data/app_database.dart';
import 'package:qr_ops/data/sqlite_qr_record_repository.dart';
import 'package:qr_ops/domain/qr_content_interpreter.dart';
import 'package:qr_ops/domain/qr_ops_plan.dart';
import 'package:qr_ops/domain/qr_record.dart';
import 'package:qr_ops/features/qr_create/qr_batch_create_page.dart';
import 'package:qr_ops/features/qr_create/qr_code_preview.dart';
import 'package:qr_ops/features/qr_create/qr_create_page.dart';
import 'package:qr_ops/features/qr_create/qr_creation_service.dart';
import 'package:qr_ops/features/qr_create/qr_png_exporter.dart';
import 'package:qr_ops/features/qr_create/qr_visual_config.dart';
import 'package:qr_ops/features/qr_history/qr_library_page.dart';
import 'package:qr_ops/features/qr_history/qr_ocr_library_page.dart';
import 'package:qr_ops/features/qr_scan/qr_batch_scan_page.dart';
import 'package:qr_ops/features/shared/csv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _style = QrVisualStyle(
  foreground: Color(0xFF12345A),
  frame: QrFrameStyle.text,
  callToAction: 'Escaneie aqui',
);

void main() {
  late Database database;
  late SqliteQrRecordRepository repository;

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = await AppDatabase(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    ).open();
    repository = SqliteQrRecordRepository(database);
  });
  tearDown(() => database.close());

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> show(WidgetTester tester, Widget page) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
    await settle(tester);
  }

  Future<List<QrRecord>> records(WidgetTester tester) async =>
      (await tester.runAsync(repository.listLatest))!;

  Future<void> openBatch(WidgetTester tester, String input) async {
    await show(
      tester,
      QrBatchCreatePage(
        service: QrCreationService(repository),
        onRecordsCreated: () {},
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('qr-batch-input')), input);
    await tester.tap(find.byKey(const ValueKey('qr-batch-preview')));
    await tester.pumpAndSettle();
  }

  Future<void> editFirst(WidgetTester tester, String value) async {
    await tester.tap(find.byTooltip('Ações do item').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      value,
    );
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
  }

  Future<void> saveBatch(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('qr-batch-save-selected')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar selecionados'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Concluir'));
    await tester.pumpAndSettle();
  }

  bool saveEnabled(WidgetTester tester) =>
      tester
          .widget<ButtonStyleButton>(
            find.byKey(const ValueKey('qr-batch-save-selected')),
          )
          .onPressed !=
      null;

  test('counts only the requested operation towards the limit', () async {
    final now = DateTime.utc(2026, 12, 23);
    await repository.insert(
      QrRecord.read(content: 'lido', symbology: 'qr', createdAt: now),
    );
    for (var i = 1; i <= 100; i++) {
      await repository.insert(
        QrRecord.created(
          content: 'criado $i',
          createdAt: now.add(Duration(minutes: i)),
        ),
      );
    }
    final reads = await repository.listLatest(
      operation: QrRecordOperation.read,
    );
    expect(reads.single.content, 'lido');
  });

  test('only clear phone formats are treated as phone numbers', () {
    QrContentKind kind(String value) =>
        const QrContentInterpreter().interpret(value).kind;
    for (final value in [
      '7891234567895',
      '12345678909',
      '123.456.789-09',
      '2026-12-23',
      '23/12/2026',
      '01310-100',
    ]) {
      expect(kind(value), QrContentKind.text, reason: value);
    }
    for (final value in [
      '+5511999998888',
      '(11) 99999-8888',
      '11 3333-4444',
      '0800 123 4567',
      'tel:11999998888',
    ]) {
      expect(kind(value), QrContentKind.phone, reason: value);
    }
  });

  test('completes and trims web addresses but keeps rejecting bad ones', () {
    final service = QrCreationService(repository);
    String compose(String value) => service
        .compose(QrContentDraft(type: QrContentType.url, value: value))
        .value;
    expect(compose('https://exemplo.com '), 'https://exemplo.com');
    expect(compose('exemplo.com.br/a?b=1'), 'https://exemplo.com.br/a?b=1');
    expect(compose('exemplo.com:8080/a'), 'https://exemplo.com:8080/a');
    expect(compose('http://exemplo.com'), 'http://exemplo.com');
    for (final value in [
      'javascript:alert(1)',
      'mailto:a@b.com',
      'ftp://exemplo.com',
      'exemplo',
      'exemplo.com/a b',
    ]) {
      expect(
        () => compose(value),
        throwsA(isA<QrContentException>()),
        reason: value,
      );
    }
  });

  test('CSV keeps semicolons, quotes and neutralizes formulas', () {
    final text = utf8.decode(
      encodeCsv(
        const ['a', 'b'],
        [
          ['WIFI:T:WPA;S:x;P:y;;', '=1+1'],
          ['diz "oi"', 'ok'],
        ],
      ),
      allowMalformed: false,
    );
    expect(
      text.replaceFirst('\uFEFF', ''),
      'a;b\r\n"WIFI:T:WPA;S:x;P:y;;";"\'=1+1"\r\n"diz ""oi""";"ok"',
    );
  });

  test(
    'styles survive storage and invalid ones fall back to default',
    () async {
      final decoded = QrVisualStyle.decode(_style.encode());
      expect(decoded.foreground, _style.foreground);
      expect(decoded.background, _style.background);
      expect(decoded.frame, _style.frame);
      expect(decoded.callToAction, _style.callToAction);
      for (final value in ['', 'x', '{}', '{"foreground":1,"background":1}']) {
        expect(QrVisualStyle.decode(value).frame, QrFrameStyle.none);
      }
      final record = await repository.insert(
        QrRecord.created(content: 'a', visualStyle: _style.encode()),
      );
      final stored = (await repository.findById(record.id))!;
      expect(stored.visualStyle, _style.encode());
      expect(stored.withRevision(3).visualStyle, _style.encode());
    },
  );

  testWidgets('no logo is drawn unless the user chose one', (tester) async {
    final image = QrCreationService(repository).encode('SEM-LOGO');
    await show(tester, QrCodePreview(image: image));
    expect(find.byType(Image), findsNothing);

    final colors = await tester.runAsync(() async {
      final png = await const QrPngExporter().export(image, dimension: 512);
      final codec = await ui.instantiateImageCodec(png);
      final frame = (await codec.getNextFrame()).image;
      final data = (await frame.toByteData())!.buffer.asUint32List();
      return data.toSet();
    });
    expect(colors, hasLength(2), reason: 'only foreground and background');
  });

  testWidgets('editing batch items closes cleanly and unlocks saving', (
    tester,
  ) async {
    await openBatch(tester, '${'x' * 2000}\nB-2');
    expect(saveEnabled(tester), isFalse);
    await editFirst(tester, 'A-1');
    expect(tester.takeException(), isNull);
    expect(find.text('A-1'), findsOneWidget);
    expect(saveEnabled(tester), isTrue);
  });

  testWidgets('saving a batch again never duplicates items', (tester) async {
    await openBatch(tester, 'https://exemplo.com\nB-2');
    await saveBatch(tester);
    expect(saveEnabled(tester), isFalse);
    expect(find.text('B-2 • salvo'), findsOneWidget);
    expect(
      {for (final r in await records(tester)) r.content: r.contentType},
      {'https://exemplo.com': 'url', 'B-2': 'text'},
    );

    await editFirst(tester, 'C-3');
    expect(saveEnabled(tester), isTrue);
    await saveBatch(tester);
    expect((await records(tester)).map((r) => r.content).toList()..sort(), [
      'B-2',
      'C-3',
      'https://exemplo.com',
    ]);
  });

  testWidgets('batch scan stores the real format and saves only once', (
    tester,
  ) async {
    await show(
      tester,
      QrBatchScanPage(
        repository: repository,
        onRecordsSaved: () {},
        initialItems: [
          QrBatchScanItem('7891234567895', format: 'EAN-13'),
          QrBatchScanItem('https://exemplo.com'),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('qr-batch-scan-finish')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('qr-batch-scan-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar no histórico').last);
    await settle(tester);

    expect(
      {
        for (final r in await records(tester))
          r.content: '${r.symbology}/${r.contentType}',
      },
      {'7891234567895': 'ean-13/text', 'https://exemplo.com': 'qr_code/url'},
    );
    expect(find.text('Salvo no histórico'), findsOneWidget);
  });

  testWidgets('library copies one item per line', (tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.runAsync(() async {
      await repository.insert(QrRecord.created(content: 'a'));
      await repository.insert(QrRecord.created(content: 'b'));
    });
    await show(tester, QrLibraryPage(repository: repository, refreshToken: 0));
    await tester.tap(find.byKey(const ValueKey('qr-library-select-filtered')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copiar conteúdos'));
    await tester.pumpAndSettle();
    expect(copied!.split('\n').toSet(), {'a', 'b'});
  });

  testWidgets('library shows and keeps the saved look when editing', (
    tester,
  ) async {
    await tester.runAsync(
      () => repository.insert(
        QrRecord.created(
          content: 'a',
          name: 'Loja',
          visualStyle: _style.encode(),
        ),
      ),
    );
    await show(tester, QrLibraryPage(repository: repository, refreshToken: 0));
    await tester.tap(find.text('Loja'));
    await tester.pumpAndSettle();
    final preview = tester.widget<QrCodePreview>(find.byType(QrCodePreview));
    expect(preview.style.foreground, _style.foreground);
    expect(preview.style.frame, _style.frame);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ações do QR Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar nome e descrição'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('qr-library-category-input')),
      'Trabalho',
    );
    await tester.tap(find.text('Salvar'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    final saved = (await records(tester)).single;
    expect(saved.category, 'Trabalho');
    expect(saved.visualStyle, _style.encode());
  });

  testWidgets('OCR text dialog closes cleanly after saving', (tester) async {
    await tester.runAsync(
      () => repository.insert(QrRecord.ocr(content: 'texto', name: 'Nota')),
    );
    await show(
      tester,
      QrOcrLibraryPage(repository: repository, refreshToken: 0),
    );
    await tester.tap(find.text('Nota').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          )
          .last,
      'texto novo',
    );
    await tester.tap(find.text('Salvar alterações'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect((await records(tester)).single.content, 'texto novo');
  });

  testWidgets('recreating starts from the saved look and stores it again', (
    tester,
  ) async {
    await show(
      tester,
      QrCreatePage(
        service: QrCreationService(repository),
        onRecordCreated: () {},
        capabilities: QrOpsPlans.free,
        initialContent: 'exemplo.com',
        initialContentType: 'url',
        initialStyle: _style,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('https://exemplo.com'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('qr-save-button')));
    await tester.tap(find.byKey(const ValueKey('qr-save-button')));
    await settle(tester);
    final saved = (await records(tester)).single;
    expect(saved.content, 'https://exemplo.com');
    expect(saved.visualStyle, _style.encode());
  });

  testWidgets('a decorative style keeps the phrase and is stored', (
    tester,
  ) async {
    QrCreatePage page([QrStyleRequest? request]) => QrCreatePage(
      service: QrCreationService(repository),
      onRecordCreated: () {},
      styleRequest: request,
    );
    await show(tester, page());
    await show(tester, page(QrStyleRequest(QrVisualLibrary.model('home-cat'))));
    expect(find.text('Estilo: Gatinho'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('qr-type-url')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Endereço do site'),
      'exemplo.com',
    );
    await tester.pumpAndSettle();

    // The suggested phrase follows the style until the user writes one.
    Future<void> choose(String id) async {
      final model = find.byKey(ValueKey('qr-model-$id'));
      await tester.ensureVisible(model);
      await tester.tap(model);
      await tester.pumpAndSettle();
    }

    String phrase() => tester
        .widget<TextField>(find.byKey(const ValueKey('qr-frame-phrase')))
        .controller!
        .text;
    expect(phrase(), 'Miau!');
    await choose('home-coffee');
    expect(phrase(), 'Hora do café');
    await tester.enterText(
      find.byKey(const ValueKey('qr-frame-phrase')),
      'Café da Ana',
    );
    await choose('home-wifi');
    expect(phrase(), 'Café da Ana');

    await tester.ensureVisible(find.byKey(const ValueKey('qr-save-button')));
    await tester.tap(find.byKey(const ValueKey('qr-save-button')));
    await settle(tester);
    final saved = QrVisualStyle.decode(
      (await records(tester)).single.visualStyle,
    );
    expect(
      saved,
      QrVisualLibrary.model('home-wifi').style
          .copyWith(callToAction: 'Café da Ana'),
    );
  });

  testWidgets('the preview follows the typing and errors wait for the user', (
    tester,
  ) async {
    await show(
      tester,
      QrCreatePage(
        service: QrCreationService(repository),
        onRecordCreated: () {},
      ),
    );
    await tester.tap(find.byKey(const ValueKey('qr-type-text')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('qr-content-field'));
    final preview = find.byType(QrCodePreview);
    final error = find.byKey(const ValueKey('qr-validation-message'));
    expect(find.text('Exemplo'), findsOneWidget);
    expect(preview, findsNothing);

    await tester.enterText(field, 'a');
    await tester.pump();
    final first = tester.widget<QrCodePreview>(preview).image;
    await tester.enterText(field, 'ab');
    await tester.pump();
    expect(tester.widget<QrCodePreview>(preview).image, isNot(same(first)));

    await tester.enterText(field, '');
    await tester.pump();
    expect(preview, findsNothing);
    expect(error, findsNothing);
    await tester.tap(find.byKey(const ValueKey('qr-save-button')));
    await tester.pumpAndSettle();
    expect(error, findsOneWidget);
    expect(await records(tester), isEmpty);

    await tester.enterText(field, 'x' * 5000);
    await tester.pump();
    expect(
      find.text('O conteúdo é longo demais para um QR Code.'),
      findsOneWidget,
    );
  });

  testWidgets('gallery selects with a long press and recreates a code', (
    tester,
  ) async {
    await tester.runAsync(
      () => repository.insert(QrRecord.created(content: 'a', name: 'Loja')),
    );
    await show(tester, QrLibraryPage(repository: repository, refreshToken: 0));
    await tester.longPress(find.text('Loja'));
    await tester.pumpAndSettle();
    expect(find.text('1 selecionado de 1'), findsOneWidget);
    await tester.tap(find.text('Loja'));
    await tester.pumpAndSettle();
    expect(find.text('1 item'), findsOneWidget);

    await tester.tap(find.byTooltip('Ações do QR Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recriar / editar conteúdo'));
    await tester.pumpAndSettle();
    expect(find.text('Recriar QR Code'), findsOneWidget);
    expect(find.byType(QrCodePreview), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('typing goes on when the keyboard takes part of the screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QrCreatePage(
            service: QrCreationService(repository),
            onRecordCreated: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('qr-type-text')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('qr-content-field'));
    await tester.showKeyboard(field);
    final input = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    final before = tester.state(input);
    tester.view.physicalSize = const Size(390, 400);
    await tester.pumpAndSettle();
    expect(tester.state(input), same(before));
    expect(tester.widget<EditableText>(input).focusNode.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });
}
