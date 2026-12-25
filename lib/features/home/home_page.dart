import 'package:flutter/material.dart';

import '../qr_create/qr_style_editor.dart';
import '../qr_create/qr_visual_config.dart';
import '../shared/brand.dart';
import '../shared/content_type_look.dart';
import 'install_app_suggestion.dart';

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
                    const QrOpsMark(size: 42),
                    const SizedBox(width: 12),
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
                    gradient: Brand.gradient,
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
                                backgroundColor: Brand.sun,
                                foregroundColor: Brand.deepGreen,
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
                const InstallAppSuggestion(),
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
                const SizedBox(height: 24),
                Text('Acesso rápido', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                _AreaShortcut(
                  icon: Icons.qr_code_scanner_rounded,
                  color: const Color(0xFF1769C9),
                  title: 'Ler um código',
                  description: 'QR Codes e códigos de barras',
                  onTap: () => onNavigate(2),
                ),
                _AreaShortcut(
                  icon: Icons.document_scanner_outlined,
                  color: const Color(0xFFC2500F),
                  title: 'Escanear texto',
                  description: 'Texto em imagens e PDFs',
                  onTap: () => onNavigate(3),
                ),
                _AreaShortcut(
                  icon: Icons.folder_rounded,
                  color: const Color(0xFFB82C78),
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

class _AreaShortcut extends StatelessWidget {
  const _AreaShortcut({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
          leading: ContentTypeBadge(look: ContentTypeLook(title, icon, color)),
          title: Text(title),
          subtitle: Text(description),
          trailing: const Icon(Icons.chevron_right_rounded),
        ),
      ),
    );
  }
}
