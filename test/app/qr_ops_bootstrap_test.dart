import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/app/qr_ops_app.dart';
import 'package:qr_ops/app/qr_ops_backend.dart';
import 'package:qr_ops/app/qr_ops_bootstrap.dart';
import 'package:qr_ops/domain/qr_auth_gateway.dart';
import 'package:qr_ops/domain/qr_record.dart';
import 'package:qr_ops/domain/qr_record_repository.dart';

void main() {
  testWidgets('shows a safe error and retries database initialization', (
    tester,
  ) async {
    var attempts = 0;

    Future<QrRecordRepository> failToOpenDatabase() async {
      attempts++;
      throw StateError('internal diagnostic that must not be shown');
    }

    await tester.pumpWidget(QrOpsBootstrap(openRepository: failToOpenDatabase));
    await tester.pumpAndSettle();

    expect(
      find.text('Não foi possível preparar o armazenamento local.'),
      findsOneWidget,
    );
    expect(find.textContaining('internal diagnostic'), findsNothing);
    expect(find.text('Tentar novamente'), findsOneWidget);

    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(
      find.text('Não foi possível preparar o armazenamento local.'),
      findsOneWidget,
    );
  });

  testWidgets('works only locally without a backend', (tester) async {
    await tester.pumpWidget(
      QrOpsBootstrap(openRepository: () async => _FakeRepository()),
    );
    await tester.pumpAndSettle();
    final app = tester.widget<QrOpsApp>(find.byType(QrOpsApp));
    expect(app.authGateway, isNull);
    expect(app.syncService, isNull);
  });

  testWidgets('uses the connected backend', (tester) async {
    final auth = _FakeAuth();
    await tester.pumpWidget(
      QrOpsBootstrap(
        openRepository: () async => _FakeRepository(),
        connectBackend: () async => QrOpsBackend(auth: auth),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<QrOpsApp>(find.byType(QrOpsApp)).authGateway,
      same(auth),
    );
  });

  testWidgets('keeps working locally when the backend fails', (tester) async {
    await tester.pumpWidget(
      QrOpsBootstrap(
        openRepository: () async => _FakeRepository(),
        connectBackend: () async => throw StateError('offline'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<QrOpsApp>(find.byType(QrOpsApp)).authGateway, isNull);
  });
}

class _FakeRepository extends Fake implements QrRecordRepository {
  @override
  Future<List<QrRecord>> listLatest({
    int limit = 100,
    QrRecordOperation? operation,
  }) async => const [];

  @override
  Future<int> pruneReadHistoryBefore(DateTime cutoff) async => 0;
}

class _FakeAuth extends Fake implements QrAuthGateway {
  @override
  QrAuthUser? get currentUser => null;

  @override
  Stream<QrAuthUser?> get authStateChanges => const Stream.empty();

  @override
  Stream<QrPasswordRecoveryEvent> get passwordRecoveryEvents =>
      const Stream.empty();
}
