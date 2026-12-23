import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/data/qr_sync_service.dart';
import 'package:qr_ops/domain/qr_auth_gateway.dart';
import 'package:qr_ops/domain/qr_record.dart';
import 'package:qr_ops/domain/qr_record_repository.dart';
import 'package:qr_ops/domain/qr_sync_contract.dart';
import 'package:qr_ops/features/auth/qr_sync_notice_card.dart';
import 'package:qr_ops/features/navigation/qr_ops_shell.dart';

void main() {
  group('password recovery', () {
    testWidgets('asks for a new password after a valid link', (tester) async {
      final auth = _FakeAuth();
      await tester.pumpWidget(
        MaterialApp(
          home: QrOpsShell(repository: _FakeRepository(), authGateway: auth),
        ),
      );
      auth.recovery.add(QrPasswordRecoveryEvent.ready);
      await tester.pumpAndSettle();
      expect(find.text('Definir nova senha'), findsOneWidget);

      final password = find.byKey(const ValueKey('new-password'));
      final confirmation = find.byKey(
        const ValueKey('new-password-confirmation'),
      );
      final save = find.byKey(const ValueKey('save-new-password'));

      await tester.enterText(password, 'short');
      await tester.enterText(confirmation, 'other');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Use pelo menos 8 caracteres.'), findsOneWidget);
      expect(find.text('As senhas não coincidem.'), findsOneWidget);
      expect(auth.updatedPasswords, isEmpty);

      await tester.enterText(password, 'new-long-password');
      await tester.enterText(confirmation, 'new-long-password');
      auth.failUpdate = true;
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.textContaining('Verifique a conexão'), findsOneWidget);

      auth.failUpdate = false;
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(auth.updatedPasswords, ['new-long-password']);
      expect(find.text('Definir nova senha'), findsNothing);
      expect(find.text('Senha alterada com sucesso.'), findsOneWidget);
    });

    testWidgets('explains a rejected link', (tester) async {
      final auth = _FakeAuth();
      await tester.pumpWidget(
        MaterialApp(
          home: QrOpsShell(repository: _FakeRepository(), authGateway: auth),
        ),
      );
      auth.recovery.add(QrPasswordRecoveryEvent.linkRejected);
      await tester.pumpAndSettle();
      expect(find.textContaining('Este link expirou'), findsOneWidget);
      expect(find.text('Definir nova senha'), findsNothing);
    });
  });

  group('sync notices', () {
    Future<void> pump(WidgetTester tester, _FakeSync sync) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QrSyncNoticeCard(syncService: sync, ownerId: 'user-a'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('stays hidden when there is nothing to decide', (tester) async {
      await pump(tester, _FakeSync());
      expect(find.byType(Card), findsNothing);
    });

    testWidgets('imports local items only after confirmation', (tester) async {
      final sync = _FakeSync()..local = [QrRecord.created(content: 'old')];
      await pump(tester, sync);
      final button = find.byKey(const ValueKey('sync-import-local'));

      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(sync.imports, 0);

      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trazer para a conta').last);
      await tester.pumpAndSettle();
      expect(sync.imports, 1);
      expect(find.byType(Card), findsNothing);
    });

    testWidgets('lets the user keep both conflicting versions', (tester) async {
      final record = QrRecord.created(content: 'WIFI:T:WPA;S:Casa;P:secret;;');
      final sync = _FakeSync()
        ..pendingConflicts = [
          QrSyncConflict(recordId: record.id, localRecord: record),
        ];
      await pump(tester, sync);
      await tester.tap(find.byKey(const ValueKey('sync-review-conflict')));
      await tester.pumpAndSettle();
      expect(find.textContaining('secret'), findsNothing);
      await tester.tap(find.text('Manter as duas'));
      await tester.pumpAndSettle();
      expect(sync.choices, [QrSyncConflictChoice.keepBoth]);
      expect(find.byType(Card), findsNothing);
    });
  });
}

class _FakeRepository extends Fake implements QrRecordRepository {
  @override
  Future<List<QrRecord>> listLatest({
    int limit = 100,
    QrRecordOperation? operation,
  }) async => const [];
}

class _FakeSync extends Fake implements QrSyncService {
  @override
  final ValueNotifier<int> changes = ValueNotifier(0);
  List<QrRecord> local = [];
  List<QrSyncConflict> pendingConflicts = [];
  final choices = <QrSyncConflictChoice>[];
  int imports = 0;

  @override
  Future<List<QrRecord>> localRecordsForImport(String ownerId) async => local;

  @override
  Future<List<QrSyncConflict>> conflicts(String ownerId) async =>
      pendingConflicts;

  @override
  Future<int> importLocalRecords({
    required String ownerId,
    required bool consentGranted,
  }) async {
    imports++;
    local = [];
    return 1;
  }

  @override
  Future<void> resolveConflict(
    String ownerId,
    String recordId,
    QrSyncConflictChoice choice,
  ) async {
    choices.add(choice);
    pendingConflicts = [];
  }

  @override
  Future<QrSyncReport> syncOnce(String ownerId) async =>
      throw StateError('offline');
}

class _FakeAuth extends Fake implements QrAuthGateway {
  final recovery = StreamController<QrPasswordRecoveryEvent>.broadcast();
  final updatedPasswords = <String>[];
  bool failUpdate = false;

  @override
  QrAuthUser? get currentUser => null;

  @override
  Stream<QrAuthUser?> get authStateChanges => const Stream.empty();

  @override
  Stream<QrPasswordRecoveryEvent> get passwordRecoveryEvents => recovery.stream;

  @override
  Future<void> updatePassword(String newPassword) async {
    if (failUpdate) throw StateError('offline');
    updatedPasswords.add(newPassword);
  }
}
