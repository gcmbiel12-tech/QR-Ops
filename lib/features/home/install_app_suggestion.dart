import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shared/brand.dart';
import 'app_installer.dart';

/// Suggests installing QR Ops to whoever opens the site on a phone without it.
class InstallAppSuggestion extends StatefulWidget {
  const InstallAppSuggestion({super.key, this.installer});

  final AppInstaller? installer;

  @override
  State<InstallAppSuggestion> createState() => _InstallAppSuggestionState();
}

class _InstallAppSuggestionState extends State<InstallAppSuggestion> {
  static const _dismissedAtKey = 'qr_ops_install_suggestion_dismissed_at';
  static const _pause = Duration(days: 30);

  late final AppInstaller _installer = widget.installer ?? createAppInstaller();

  // Hidden until the preference is read, so that it does not flash.
  bool _dismissed = true;

  @override
  void initState() {
    super.initState();
    _installer.onChanged = () {
      if (mounted) setState(() {});
    };
    _loadDismissal();
  }

  @override
  void dispose() {
    _installer.onChanged = null;
    super.dispose();
  }

  Future<void> _loadDismissal() async {
    var dismissed = false;
    try {
      final preferences = await SharedPreferences.getInstance();
      final at = preferences.getInt(_dismissedAtKey);
      dismissed =
          at != null &&
          DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(at)) <
              _pause;
    } on Object {
      // Sem a preferência, a sugestão aparece normalmente.
    }
    if (mounted) setState(() => _dismissed = dismissed);
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setInt(
        _dismissedAtKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } on Object {
      // A sugestão permanece dispensada durante esta sessão.
    }
  }

  Future<void> _install() async {
    if (_installer.option != InstallOption.ready) return _showSteps();
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await _installer.install()) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Instalando. O QR Ops vai aparecer entre os seus apps.',
            ),
          ),
        );
      }
    } on Object {
      if (mounted) await _showSteps();
    }
  }

  Future<void> _showSteps() {
    final (steps, note) = switch (_installer.option) {
      InstallOption.iosShare => (
        const [
          (Icons.ios_share, 'Toque em Compartilhar no navegador.'),
          (Icons.add_box_outlined, 'Escolha “Adicionar à Tela de Início”.'),
          (Icons.check_rounded, 'Toque em “Adicionar”.'),
        ],
        'No iPhone, o app começa com a biblioteca vazia. Se você já salvou códigos aqui, use “Fazer backup” em Conta e restaure o arquivo no app.',
      ),
      InstallOption.insideApp => (
        const [
          (Icons.more_vert, 'Abra o menu desta tela.'),
          (Icons.open_in_browser, 'Escolha abrir no navegador.'),
          (Icons.install_mobile_outlined, 'No navegador, toque em “Instalar”.'),
        ],
        'O site foi aberto dentro de outro app, que não permite instalar.',
      ),
      _ => (
        const [
          (Icons.more_vert, 'Abra o menu do navegador.'),
          (
            Icons.install_mobile_outlined,
            'Escolha “Instalar app” ou “Adicionar à tela inicial”.',
          ),
          (Icons.check_rounded, 'Confirme em “Instalar”.'),
        ],
        null,
      ),
    };
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Instalar o QR Ops', style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                for (final (icon, text) in steps)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon, color: theme.colorScheme.primary),
                    title: Text(text),
                  ),
                if (note != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    note,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Entendi'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed || _installer.option == InstallOption.none) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        key: const ValueKey('install-app-suggestion'),
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            children: [
              const QrOpsMark(size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Instale o app', style: theme.textTheme.titleMedium),
                    Text(
                      'Abre pelo ícone, até sem internet.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('install-app-button'),
                onPressed: _install,
                child: const Text('Instalar'),
              ),
              IconButton(
                tooltip: 'Agora não',
                onPressed: _dismiss,
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
