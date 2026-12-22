import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/data/supabase_qr_auth_gateway.dart';
import 'package:qr_ops/data/supabase_qr_sync_transport.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('downloads every record and tombstone beyond the API row limit', () async {
    const userId = '00000000-0000-4000-8000-00000000000a';
    String id(int n) =>
        '10000000-0000-4000-8000-${n.toString().padLeft(12, '0')}';

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final query = request.uri.queryParameters;
      final isRecords = request.uri.path.endsWith('/qr_records');
      final key = isRecords ? 'id' : 'record_id';
      final after = query[key]?.replaceFirst('gt.', '') ?? '';
      final total = isRecords ? 1203 : 1000;
      final limit = int.parse(query['limit']!).clamp(1, 1000);
      final rows = [
        for (var n = 0; n < total; n++)
          if (id(n).compareTo(after) > 0)
            isRecords
                ? {
                    'id': id(n),
                    'operation_type': 'create',
                    'symbology': 'qr',
                    'content_type': 'text',
                    'content': 'item $n',
                    'created_at': '2026-12-01T00:00:00Z',
                    'revision': 1,
                  }
                : {'record_id': id(n), 'revision': 2},
      ].take(limit).toList();
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(rows));
      await request.response.close();
    });

    final client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    addTearDown(client.dispose);
    String part(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final expiresAt = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    await client.auth.setInitialSession(
      jsonEncode({
        'access_token':
            '${part({'alg': 'HS256'})}.${part({'sub': userId, 'exp': expiresAt})}.c2ln',
        'token_type': 'bearer',
        'refresh_token': 'test-refresh',
        'expires_in': 3600,
        'user': {
          'id': userId,
          'aud': 'authenticated',
          'created_at': '2026-12-01T00:00:00Z',
          'app_metadata': <String, Object>{},
          'user_metadata': <String, Object>{},
        },
      }),
    );

    final snapshot = await SupabaseQrSyncTransport(client)
        .fetchSnapshot(userId);

    expect(
      snapshot.records.map((record) => record.id).toSet(),
      hasLength(1203),
    );
    expect(snapshot.tombstones, hasLength(1000));
  });

  test('recognizes rejected recovery links among other auth errors', () {
    bool rejected(Object error) =>
        SupabaseQrAuthGateway.isRejectedLinkError(error);

    expect(
      rejected(
        const AuthException(
          'Email link is invalid or has expired',
          statusCode: 'otp_expired',
          code: 'access_denied',
        ),
      ),
      isTrue,
    );
    expect(
      rejected(
        const AuthException(
          'Code verifier could not be found in local storage.',
        ),
      ),
      isTrue,
    );
    expect(rejected(const AuthException('Invalid Refresh Token')), isFalse);
    expect(rejected(StateError('offline')), isFalse);
  });
}
