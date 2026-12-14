import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/data/qr_plan_entitlement_service.dart';

void main() {
  final now = DateTime.utc(2026, 12, 13, 12);

  Map<String, dynamic> entitlement({
    String plan = 'professional',
    String status = 'active',
    String startsAt = '2026-12-01T00:00:00Z',
    String? expiresAt,
  }) => {
    'plan_code': plan,
    'status': status,
    'starts_at': startsAt,
    'expires_at': expiresAt,
  };

  test('accepts a currently active professional entitlement', () {
    expect(
      SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
        entitlement(),
        now: now,
      ),
      isTrue,
    );
  });

  test(
    'rejects missing, future, expired, revoked and unknown entitlements',
    () {
      expect(
        SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
          entitlement(startsAt: '2026-12-14T00:00:00Z'),
          now: now,
        ),
        isFalse,
      );
      expect(
        SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
          entitlement(expiresAt: '2026-12-13T11:59:59Z'),
          now: now,
        ),
        isFalse,
      );
      expect(
        SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
          entitlement(status: 'revoked'),
          now: now,
        ),
        isFalse,
      );
      expect(
        SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
          entitlement(plan: 'free'),
          now: now,
        ),
        isFalse,
      );
      expect(
        SupabaseQrPlanEntitlementService.isProfessionalEntitlement({
          'plan_code': 'professional',
          'status': 'active',
        }, now: now),
        isFalse,
      );
    },
  );

  test('rejects an entitlement at its exact expiration boundary', () {
    expect(
      SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
        entitlement(expiresAt: now.toIso8601String()),
        now: now,
      ),
      isFalse,
    );
  });

  test('rejects malformed entitlement dates', () {
    expect(
      SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
        entitlement(startsAt: 'not-a-date'),
        now: now,
      ),
      isFalse,
    );
    expect(
      SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
        entitlement(expiresAt: 'not-a-date'),
        now: now,
      ),
      isFalse,
    );
  });
  test('accepts a non-expiring active entitlement', () {
    expect(
      SupabaseQrPlanEntitlementService.isProfessionalEntitlement(
        entitlement(),
        now: now,
      ),
      isTrue,
    );
  });
}
