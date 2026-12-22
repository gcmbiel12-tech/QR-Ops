import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/qr_auth_gateway.dart';

/// Completes a password recovery. Pops with `true` after the password changes.
class QrNewPasswordDialog extends StatefulWidget {
  const QrNewPasswordDialog({super.key, required this.auth});

  final QrAuthGateway auth;

  @override
  State<QrNewPasswordDialog> createState() => _QrNewPasswordDialogState();
}

class _QrNewPasswordDialogState extends State<QrNewPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.updatePassword(_password.text);
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageFor(error);
      });
    }
  }

  String _messageFor(Object error) {
    if (error is AuthSessionMissingException) {
      return 'O link expirou. Peça um novo link de recuperação.';
    }
    if (error is AuthException) {
      return switch (error.code) {
        'same_password' => 'A nova senha precisa ser diferente da atual.',
        'weak_password' => 'Escolha uma senha mais forte.',
        _ => 'Não foi possível alterar a senha. Peça um novo link e tente novamente.',
      };
    }
    return 'Não foi possível alterar a senha. Verifique a conexão e tente novamente.';
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Definir nova senha'),
    content: SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const ValueKey('new-password'),
              controller: _password,
              autofocus: true,
              obscureText: true,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(labelText: 'Nova senha'),
              validator: (value) => (value ?? '').length < 8
                  ? 'Use pelo menos 8 caracteres.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('new-password-confirmation'),
              controller: _confirmation,
              obscureText: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: 'Confirme a nova senha',
              ),
              validator: (value) =>
                  value != _password.text ? 'As senhas não coincidem.' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: 12),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context, false),
        child: const Text('Agora não'),
      ),
      FilledButton(
        key: const ValueKey('save-new-password'),
        onPressed: _busy ? null : _submit,
        child: Text(_busy ? 'Salvando…' : 'Salvar senha'),
      ),
    ],
  );
}
