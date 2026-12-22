import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/data/app_database.dart';
import 'package:qr_ops/data/qr_plan_entitlement_service.dart';
import 'package:qr_ops/data/sqlite_qr_record_repository.dart';
import 'package:qr_ops/domain/qr_auth_gateway.dart';
import 'package:qr_ops/domain/qr_ops_plan.dart';
import 'package:qr_ops/features/navigation/qr_ops_shell.dart';
import 'package:qr_ops/features/qr_create/qr_create_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database database;
  late SqliteQrRecordRepository repository;
  late _FakeAuthGateway auth;
  late _ControlledEntitlementService entitlements;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    database = await AppDatabase(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    ).open();
    repository = SqliteQrRecordRepository(database);
    auth = _FakeAuthGateway(const QrAuthUser(id: 'user-a', email: 'a@test'));
    entitlements = _ControlledEntitlementService();
  });

  tearDown(() async {
    await auth.dispose();
    await database.close();
  });

  testWidgets('account switch ignores a stale Premium response', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: QrOpsShell(
          repository: repository,
          authGateway: auth,
          planEntitlementService: entitlements,
        ),
      ),
    );

    final firstRequest = entitlements.requests['user-a']!;
    auth.changeUser(const QrAuthUser(id: 'user-b', email: 'b@test'));
    await tester.pump();

    entitlements.requests['user-b']!.complete(QrOpsPlans.free);
    await tester.pump();
    firstRequest.complete(QrOpsPlans.professional);
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('nav-criar')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<QrCreatePage>(find.byType(QrCreatePage)).capabilities,
      QrOpsPlans.free,
    );
  });
  testWidgets('account switch drops the previous Premium before loading', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: QrOpsShell(
          repository: repository,
          authGateway: auth,
          planEntitlementService: entitlements,
        ),
      ),
    );

    entitlements.requests['user-a']!.complete(QrOpsPlans.professional);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-criar')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<QrCreatePage>(find.byType(QrCreatePage))
          .capabilities
          .customLogo,
      isTrue,
    );

    auth.changeUser(const QrAuthUser(id: 'user-b', email: 'b@test'));
    await tester.pump();
    expect(
      tester
          .widget<QrCreatePage>(find.byType(QrCreatePage))
          .capabilities
          .customLogo,
      isFalse,
    );

    entitlements.requests['user-b']!.complete(QrOpsPlans.free);
    await tester.pump();
  });
  testWidgets('revalidates the entitlement when the app resumes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: QrOpsShell(
          repository: repository,
          authGateway: auth,
          planEntitlementService: entitlements,
        ),
      ),
    );

    entitlements.requests['user-a']!.complete(QrOpsPlans.free);
    await tester.pump();
    expect(entitlements.callCount, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(entitlements.callCount, 2);
    entitlements.requests['user-a']!.complete(QrOpsPlans.free);
    await tester.pump();
  });

  testWidgets('entitlement lookup failure keeps the account on Free', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: QrOpsShell(
          repository: repository,
          authGateway: auth,
          planEntitlementService: entitlements,
        ),
      ),
    );

    entitlements.requests['user-a']!.completeError(
      StateError('network unavailable'),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-criar')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<QrCreatePage>(find.byType(QrCreatePage))
          .capabilities
          .customLogo,
      isFalse,
    );
  });
  testWidgets('signing out returns the app to Free', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: QrOpsShell(
          repository: repository,
          authGateway: auth,
          planEntitlementService: entitlements,
        ),
      ),
    );

    entitlements.requests['user-a']!.complete(QrOpsPlans.professional);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-criar')));
    await tester.pumpAndSettle();

    auth.changeUser(null);
    await tester.pump();

    expect(
      tester
          .widget<QrCreatePage>(find.byType(QrCreatePage))
          .capabilities
          .customLogo,
      isFalse,
    );
  });
}

class _ControlledEntitlementService implements QrPlanEntitlementService {
  final Map<String, Completer<QrOpsPlanCapabilities>> requests = {};
  int callCount = 0;

  @override
  Future<QrOpsPlanCapabilities> loadCapabilities(String userId) {
    callCount++;
    final request = Completer<QrOpsPlanCapabilities>();
    requests[userId] = request;
    return request.future;
  }
}

class _FakeAuthGateway implements QrAuthGateway {
  _FakeAuthGateway(this._currentUser);

  QrAuthUser? _currentUser;
  final recovery = StreamController<QrPasswordRecoveryEvent>.broadcast();
  final updatedPasswords = <String>[];

  final StreamController<QrAuthUser?> _controller =
      StreamController<QrAuthUser?>.broadcast(sync: true);

  @override
  QrAuthUser? get currentUser => _currentUser;

  @override
  Stream<QrAuthUser?> get authStateChanges => _controller.stream;

  void changeUser(QrAuthUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  Future<void> dispose() => _controller.close();

  @override
  Stream<QrPasswordRecoveryEvent> get passwordRecoveryEvents =>
      recovery.stream;

  @override
  Future<void> updatePassword(String newPassword) async {
    updatedPasswords.add(newPassword);
  }

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signOut() async => changeUser(null);

  @override
  Future<void> signUp({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> updateDisplayName(String displayName) async {}
}
