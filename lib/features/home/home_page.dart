import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../qr_create/qr_style_editor.dart';
import '../qr_create/qr_visual_config.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.onNavigate,
    this.onAccountTap,
    this.onStyleSelected,
  });

  final ValueChanged<int> onNavigate;
  final VoidCallback? onAccountTap;
  final ValueChanged<QrVisualModel>? onStyleSelected;

  static const _featured = [
    'home-cat',
    'home-coffee',
    'home-wifi',
    'party-birthday',
    'party-wedding',
    'home-plaque',
    'party-gift',
    'home-photo',
    'party-christmas',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        'QR Ops',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: colors.primary,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          height: 1.1,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('home-account-button'),
                      onPressed: onAccountTap,
                      icon: const Icon(Icons.person_outline, size: 19),
                      label: const Text('Conta'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.onSurface,
                        backgroundColor: colors.surfaceContainerHighest,
                        side: BorderSide(color: colors.outlineVariant),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF00564C), Color(0xFF0B7A6C)],
                    ),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Comece por aqui',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Crie, leia e organize códigos.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              key: const ValueKey('home-start-creating'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF00564C),
                              ),
                              onPressed: () => onNavigate(1),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Criar agora'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Transform.rotate(
                        angle: .06,
                        child: QrStyleThumbnail(
                          style: QrVisualLibrary.model('home-coffee').style,
                          size: 108,
                          radius: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onStyleSelected case final onStyleSelected?) ...[
                  const SizedBox(height: 24),
                  Text(
                    'QR Codes para decorar',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Toque em um estilo para usar no seu.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  QrSideScroller(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final id in _featured)
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: QrStyleCard(
                              key: ValueKey('home-style-$id'),
                              size: 124,
                              style: QrVisualLibrary.model(id).style,
                              label: QrVisualLibrary.model(id).name,
                              onTap: () =>
                                  onStyleSelected(QrVisualLibrary.model(id)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (kIsWeb && MediaQuery.sizeOf(context).width < 600) ...[
                  const SizedBox(height: 12),
                  const _InstallAppSuggestion(),
                ],
                const SizedBox(height: 24),
                Text('Acesso rápido', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                _AreaShortcut(
                  icon: Icons.qr_code_scanner_rounded,
                  title: 'Ler um código',
                  description: 'QR Codes e códigos de barras',
                  onTap: () => onNavigate(2),
                ),
                _AreaShortcut(
                  icon: Icons.document_scanner_outlined,
                  title: 'Escanear texto',
                  description: 'Texto em imagens e PDFs',
                  onTap: () => onNavigate(3),
                ),
                _AreaShortcut(
                  icon: Icons.folder_rounded,
                  title: 'Organizar códigos',
                  description: 'Biblioteca e histórico',
                  onTap: () => onNavigate(4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InstallAppSuggestion extends StatefulWidget {
  const _InstallAppSuggestion();

  @override
  State<_InstallAppSuggestion> createState() => _InstallAppSuggestionState();
}

class _InstallAppSuggestionState extends State<_InstallAppSuggestion> {
  static const _dismissedKey = 'qr_ops_install_suggestion_dismissed';
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _loadDismissedPreference();
  }

  Future<void> _loadDismissedPreference() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (mounted) {
        setState(
          () => _dismissed = preferences.getBool(_dismissedKey) ?? false,
        );
      }
    } on Object {
      // A falha na preferência não deve impedir o uso da tela inicial.
    }
  }

  Future<void> _dismissSuggestion() async {
    setState(() => _dismissed = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_dismissedKey, true);
    } on Object {
      // A sugestão permanece dispensada durante esta sessão.
    }
  }

  Future<void> _showInstructions() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adicionar QR Ops à tela inicial'),
        content: const Text(
          'Android (Chrome): abra o menu ⋮ do navegador e escolha “Instalar app” ou “Adicionar à tela inicial”.\n\niPhone (Safari): toque em Compartilhar e escolha “Adicionar à Tela de Início”.\n\nDepois disso, você poderá abrir o QR Ops pelo ícone, como um aplicativo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            const Icon(Icons.install_mobile_outlined),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tenha o QR Ops no celular',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text('Adicione à tela inicial para abrir como um app.'),
                ],
              ),
            ),
            TextButton(
              onPressed: _showInstructions,
              child: const Text('Como?'),
            ),
            IconButton(
              tooltip: 'Dispensar sugestão',
              onPressed: _dismissSuggestion,
              icon: const Icon(Icons.close, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaShortcut extends StatelessWidget {
  const _AreaShortcut({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 22, color: colors.onPrimaryContainer),
          ),
          title: Text(title),
          subtitle: Text(description),
          trailing: const Icon(Icons.chevron_right_rounded),
        ),
      ),
    );
  }
}
