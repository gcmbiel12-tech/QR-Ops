import '../data/qr_plan_entitlement_service.dart';
import '../domain/qr_auth_gateway.dart';
import '../domain/qr_sync_contract.dart';

/// Remote services of the app. None is connected yet: to add one, implement
/// these contracts and pass a factory to `QrOpsBootstrap.connectBackend`.
class QrOpsBackend {
  const QrOpsBackend({
    required this.auth,
    this.syncTransport,
    this.planEntitlements,
  });

  final QrAuthGateway auth;
  final QrSyncPullTransport? syncTransport;
  final QrPlanEntitlementService? planEntitlements;
}
