class QrAuthUser {
  const QrAuthUser({
    required this.id,
    required this.email,
    this.displayName,
    this.provider,
  });

  final String id;
  final String email;
  final String? displayName;
  final String? provider;
}

/// A failure reported by the authentication service, with a message that can be
/// shown to the user.
class QrAuthException implements Exception {
  const QrAuthException(this.message, {this.code});

  final String message;

  /// `session_missing`, `same_password` and `weak_password` have their own
  /// explanations.
  final String? code;

  @override
  String toString() => 'QrAuthException: $message';
}

enum QrPasswordRecoveryEvent {
  /// The recovery link was accepted; a new password can be chosen now.
  ready,

  /// The link expired, was already used, or was opened somewhere else.
  linkRejected,
}

/// Authentication boundary; it does not own or replace local QR storage.
abstract interface class QrAuthGateway {
  QrAuthUser? get currentUser;

  Stream<QrAuthUser?> get authStateChanges;

  Future<void> signIn({required String email, required String password});

  Future<void> signInWithGoogle();

  Future<void> signUp({required String email, required String password});

  Future<void> sendPasswordReset({required String email});

  Stream<QrPasswordRecoveryEvent> get passwordRecoveryEvents;

  Future<void> updatePassword(String newPassword);

  Future<void> updateDisplayName(String displayName);

  Future<void> deleteAccount();

  Future<void> signOut();
}
