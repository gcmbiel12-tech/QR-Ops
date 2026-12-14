import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/qr_ops_plan.dart';

abstract interface class QrPlanEntitlementService {
  Future<QrOpsPlanCapabilities> loadCapabilities(String userId);
}

class SupabaseQrPlanEntitlementService implements QrPlanEntitlementService {
  SupabaseQrPlanEntitlementService(this.client);

  final SupabaseClient client;

  @override
  Future<QrOpsPlanCapabilities> loadCapabilities(String userId) async {
    if (userId.isEmpty || client.auth.currentUser?.id != userId) {
      return QrOpsPlans.free;
    }

    try {
      final row = await client
          .from('user_entitlements')
          .select('plan_code,status,starts_at,expires_at')
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null || !isProfessionalEntitlement(row)) {
        return QrOpsPlans.free;
      }
      return QrOpsPlans.professional;
    } on Object {
      // Fail closed: unavailable or invalid entitlement never unlocks Premium.
      return QrOpsPlans.free;
    }
  }

  static bool isProfessionalEntitlement(
    Map<String, dynamic> row, {
    DateTime? now,
  }) {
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
}
