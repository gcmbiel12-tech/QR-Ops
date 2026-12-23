import '../domain/qr_ops_plan.dart';

abstract interface class QrPlanEntitlementService {
  Future<QrOpsPlanCapabilities> loadCapabilities(String userId);
}

/// Whether an entitlement row grants the professional plan right now. Any
/// missing or invalid value keeps the free plan.
bool isProfessionalEntitlement(Map<String, dynamic> row, {DateTime? now}) {
  if (row['plan_code'] != 'professional' || row['status'] != 'active') {
    return false;
  }

  final startsAt = DateTime.tryParse(row['starts_at']?.toString() ?? '');
  if (startsAt == null) return false;

  final currentTime = (now ?? DateTime.now()).toUtc();
  if (startsAt.toUtc().isAfter(currentTime)) return false;

  final expiresAtValue = row['expires_at'];
  if (expiresAtValue == null) return true;
  final expiresAt = DateTime.tryParse(expiresAtValue.toString());
  return expiresAt != null && expiresAt.toUtc().isAfter(currentTime);
}
