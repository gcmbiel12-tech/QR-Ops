import 'dart:convert';

import 'package:flutter/material.dart';

enum QrVisualCategory {
  home('Casa'),
  celebrations('Festas'),
  creators('Redes sociais'),
  business('Empresas'),
  commerce('Comércio'),
  events('Eventos');

  const QrVisualCategory(this.label);
  final String label;
}

enum QrFrameStyle {
  none('Sem moldura'),
  simple('Clássica'),
  text('Com frase', hasCallToAction: true),
  plaque('Plaquinha', hasCallToAction: true, isObject: true),
  mug('Xícara', hasCallToAction: true, isObject: true),
  house('Casinha', hasCallToAction: true, isObject: true),
  cat('Gatinho', hasCallToAction: true, isObject: true),
  polaroid('Foto', hasCallToAction: true, isObject: true),
  wreath('Guirlanda', hasCallToAction: true, isObject: true),
  sticker('Adesivo', hasCallToAction: true, isObject: true),
  gift('Presente', hasCallToAction: true, isObject: true),
  party('Festa', hasCallToAction: true, isObject: true),
  christmas('Natal', hasCallToAction: true, isObject: true),
  floral('Flores'),
  botanical('Folhas'),
  stars('Estrelas'),
  hearts('Corações'),
  confetti('Confetes');

  const QrFrameStyle(
    this.label, {
    this.hasCallToAction = false,
    this.isObject = false,
  });

  final String label;
  final bool hasCallToAction;

  /// Drawn as an object that holds the code, instead of a border around it.
  final bool isObject;
}

enum QrModuleShape {
  square('Quadrados'),
  rounded('Suaves'),
  dots('Bolinhas'),
  hearts('Corações'),
  sparkles('Brilhos');

  const QrModuleShape(this.label);
  final String label;
}

enum QrEyeShape {
  square('Retos'),
  rounded('Suaves'),
  circle('Redondos'),
  leaf('Folha');

  const QrEyeShape(this.label);
  final String label;
}

/// The look saved with a QR Code. The custom logo is kept only on the device.
@immutable
class QrVisualStyle {
  const QrVisualStyle({
    this.foreground = const Color(0xFF000000),
    this.background = const Color(0xFFFFFFFF),
    this.accent,
    this.gradient = false,
    this.modules = QrModuleShape.square,
    this.eyes = QrEyeShape.square,
    this.frame = QrFrameStyle.none,
    this.callToAction = '',
  });

  static const minimumContrast = 4.5;

  final Color foreground;
  final Color background;

  /// Second color, for the frame, the corners and the gradient.
  final Color? accent;
  final bool gradient;
  final QrModuleShape modules;
  final QrEyeShape eyes;
  final QrFrameStyle frame;
  final String callToAction;

  Color get accentColor => accent ?? foreground;

  /// The phrase to draw; empty when the frame has no place for it.
  String get label => frame.hasCallToAction ? callToAction.trim() : '';

  bool get _accentIsReadable =>
      contrastRatio(accentColor, background) >= minimumContrast;

  bool get usesGradient => gradient && _accentIsReadable;

  /// Center of the three corners; a pale accent would harm the reading.
  Color get pupilColor => _accentIsReadable ? accentColor : foreground;

  QrVisualStyle copyWith({
    Color? foreground,
    Color? background,
    Color? Function()? accent,
    bool? gradient,
    QrModuleShape? modules,
    QrEyeShape? eyes,
    QrFrameStyle? frame,
    String? callToAction,
  }) => QrVisualStyle(
    foreground: foreground ?? this.foreground,
    background: background ?? this.background,
    accent: accent == null ? this.accent : accent(),
    gradient: gradient ?? this.gradient,
    modules: modules ?? this.modules,
    eyes: eyes ?? this.eyes,
    frame: frame ?? this.frame,
    callToAction: callToAction ?? this.callToAction,
  );

  String encode() => jsonEncode({
    'foreground': foreground.toARGB32(),
    'background': background.toARGB32(),
    if (accent case final accent?) 'accent': accent.toARGB32(),
    'gradient': gradient,
    'modules': modules.name,
    'eyes': eyes.name,
    'frame': frame.name,
    'call_to_action': callToAction,
  });

  /// Falls back to the default look for missing, invalid or unreadable styles.
  /// Styles saved before the shapes existed keep the square ones.
  static QrVisualStyle decode(String value) {
    if (value.isEmpty) return const QrVisualStyle();
    try {
      final data = jsonDecode(value) as Map<String, dynamic>;
      Color opaque(Object? argb) => Color(0xFF000000 | (argb as int));
      final style = QrVisualStyle(
        foreground: opaque(data['foreground']),
        background: opaque(data['background']),
        accent: data['accent'] == null ? null : opaque(data['accent']),
        gradient: data['gradient'] as bool? ?? false,
        modules: QrModuleShape.values.byName(
          data['modules'] as String? ?? 'square',
        ),
        eyes: QrEyeShape.values.byName(data['eyes'] as String? ?? 'square'),
        frame: QrFrameStyle.values.byName(data['frame'] as String),
        callToAction: data['call_to_action'] as String? ?? '',
      );
      return contrastRatio(style.foreground, style.background) < minimumContrast
          ? const QrVisualStyle()
          : style;
    } on Object {
      return const QrVisualStyle();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is QrVisualStyle &&
      other.foreground == foreground &&
      other.background == background &&
      other.accent == accent &&
      other.gradient == gradient &&
      other.modules == modules &&
      other.eyes == eyes &&
      other.frame == frame &&
      other.callToAction == callToAction;

  @override
  int get hashCode => Object.hash(
    foreground,
    background,
    accent,
    gradient,
    modules,
    eyes,
    frame,
    callToAction,
  );
}

class QrVisualPalette {
  const QrVisualPalette({
    required this.id,
    required this.name,
    required this.foreground,
    required this.background,
    this.accent,
  });

  final String id;
  final String name;
  final Color foreground;
  final Color background;
  final Color? accent;
}

class QrVisualModel {
  const QrVisualModel({
    required this.id,
    required this.name,
    required this.category,
    required this.paletteId,
    this.frame = QrFrameStyle.none,
    this.modules = QrModuleShape.square,
    this.eyes = QrEyeShape.square,
    this.gradient = false,
    this.callToAction = '',
  });

  final String id;
  final String name;
  final QrVisualCategory category;
  final String paletteId;
  final QrFrameStyle frame;
  final QrModuleShape modules;
  final QrEyeShape eyes;
  final bool gradient;

  /// Suggested phrase, which the user can change.
  final String callToAction;

  QrVisualStyle get style {
    final palette = QrVisualLibrary.palette(paletteId);
    return QrVisualStyle(
      foreground: palette.foreground,
      background: palette.background,
      accent: palette.accent,
      gradient: gradient,
      modules: modules,
      eyes: eyes,
      frame: frame,
      callToAction: callToAction,
    );
  }
}

/// Central registry for reusable styles. A model only changes visual settings,
/// never the content encoded in the QR matrix.
class QrVisualLibrary {
  QrVisualLibrary._();

  static const palettes = <QrVisualPalette>[
    QrVisualPalette(
      id: 'coffee',
      name: 'Café',
      foreground: Color(0xFF4A2C1D),
      background: Color(0xFFFFFBF5),
      accent: Color(0xFF9A5B33),
    ),
    QrVisualPalette(
      id: 'olive',
      name: 'Oliva',
      foreground: Color(0xFF39462B),
      background: Color(0xFFFCFBF4),
      accent: Color(0xFF7C8B4F),
    ),
    QrVisualPalette(
      id: 'rose',
      name: 'Rosé',
      foreground: Color(0xFF7A1F3D),
      background: Color(0xFFFFF8F9),
      accent: Color(0xFFC2456B),
    ),
    QrVisualPalette(
      id: 'sky',
      name: 'Céu',
      foreground: Color(0xFF0F3D66),
      background: Color(0xFFF7FBFF),
      accent: Color(0xFF2B7CB8),
    ),
    QrVisualPalette(
      id: 'night-cat',
      name: 'Noite',
      foreground: Color(0xFF2B2745),
      background: Color(0xFFFFFFFF),
      accent: Color(0xFF5B4B8A),
    ),
    QrVisualPalette(
      id: 'party',
      name: 'Festa',
      foreground: Color(0xFF43167A),
      background: Color(0xFFFFFFFF),
      accent: Color(0xFFD6337C),
    ),
    QrVisualPalette(
      id: 'christmas',
      name: 'Natal',
      foreground: Color(0xFF14512F),
      background: Color(0xFFFFFDF8),
      accent: Color(0xFFC0272D),
    ),
    QrVisualPalette(
      id: 'tropical',
      name: 'Tropical',
      foreground: Color(0xFF0B4F4A),
      background: Color(0xFFFFFDF6),
      accent: Color(0xFFD2512A),
    ),
    QrVisualPalette(
      id: 'classic',
      name: 'Preto e branco',
      foreground: Color(0xFF000000),
      background: Color(0xFFFFFFFF),
    ),
    QrVisualPalette(
      id: 'corporate-blue',
      name: 'Azul corporativo',
      foreground: Color(0xFF12345A),
      background: Color(0xFFFFFFFF),
    ),
    QrVisualPalette(
      id: 'blue-white',
      name: 'Azul e branco',
      foreground: Color(0xFF0756A5),
      background: Color(0xFFFFFFFF),
    ),
    QrVisualPalette(
      id: 'purple-pink',
      name: 'Roxo e rosa claro',
      foreground: Color(0xFF542078),
      background: Color(0xFFFFF5FA),
    ),
    QrVisualPalette(
      id: 'green-white',
      name: 'Verde e branco',
      foreground: Color(0xFF14532D),
      background: Color(0xFFFFFFFF),
    ),
    QrVisualPalette(
      id: 'minimal',
      name: 'Minimalista quente',
      foreground: Color(0xFF292524),
      background: Color(0xFFFFFDF5),
    ),
    QrVisualPalette(
      id: 'berry',
      name: 'Vinho e creme',
      foreground: Color(0xFF721C35),
      background: Color(0xFFFFF7ED),
    ),
    QrVisualPalette(
      id: 'ocean',
      name: 'Oceano',
      foreground: Color(0xFF064E63),
      background: Color(0xFFEFFBFF),
    ),
    QrVisualPalette(
      id: 'forest',
      name: 'Floresta',
      foreground: Color(0xFF17452B),
      background: Color(0xFFF3F9F0),
    ),
    QrVisualPalette(
      id: 'sunset',
      name: 'Pôr do sol',
      foreground: Color(0xFF7C2D12),
      background: Color(0xFFFFF7ED),
    ),
    QrVisualPalette(
      id: 'lavender',
      name: 'Lavanda',
      foreground: Color(0xFF4C1D95),
      background: Color(0xFFF5F0FF),
    ),
    QrVisualPalette(
      id: 'charcoal',
      name: 'Grafite e gelo',
      foreground: Color(0xFF20262E),
      background: Color(0xFFF5F7FA),
    ),
  ];

  static const models = <QrVisualModel>[
    QrVisualModel(
      id: 'home-wifi',
      name: 'Casinha do Wi-Fi',
      category: QrVisualCategory.home,
      paletteId: 'sky',
      frame: QrFrameStyle.house,
      modules: QrModuleShape.rounded,
      eyes: QrEyeShape.rounded,
      callToAction: 'Wi-Fi da casa',
    ),
    QrVisualModel(
      id: 'home-coffee',
      name: 'Cantinho do café',
      category: QrVisualCategory.home,
      paletteId: 'coffee',
      frame: QrFrameStyle.mug,
      modules: QrModuleShape.rounded,
      eyes: QrEyeShape.circle,
      callToAction: 'Hora do café',
    ),
    QrVisualModel(
      id: 'home-plaque',
      name: 'Plaquinha',
      category: QrVisualCategory.home,
      paletteId: 'olive',
      frame: QrFrameStyle.plaque,
      modules: QrModuleShape.rounded,
      eyes: QrEyeShape.leaf,
      callToAction: 'Boas-vindas',
    ),
    QrVisualModel(
      id: 'home-cat',
      name: 'Gatinho',
      category: QrVisualCategory.home,
      paletteId: 'night-cat',
      frame: QrFrameStyle.cat,
      modules: QrModuleShape.dots,
      eyes: QrEyeShape.circle,
      callToAction: 'Miau!',
    ),
    QrVisualModel(
      id: 'home-photo',
      name: 'Foto instantânea',
      category: QrVisualCategory.home,
      paletteId: 'rose',
      frame: QrFrameStyle.polaroid,
      modules: QrModuleShape.dots,
      eyes: QrEyeShape.rounded,
      callToAction: 'Nossos momentos',
    ),
    QrVisualModel(
      id: 'party-birthday',
      name: 'Aniversário',
      category: QrVisualCategory.celebrations,
      paletteId: 'party',
      frame: QrFrameStyle.party,
      modules: QrModuleShape.dots,
      eyes: QrEyeShape.circle,
      gradient: true,
      callToAction: 'Feliz aniversário',
    ),
    QrVisualModel(
      id: 'party-christmas',
      name: 'Natal',
      category: QrVisualCategory.celebrations,
      paletteId: 'christmas',
      frame: QrFrameStyle.christmas,
      modules: QrModuleShape.sparkles,
      eyes: QrEyeShape.rounded,
      callToAction: 'Feliz Natal',
    ),
    QrVisualModel(
      id: 'party-gift',
      name: 'Presente',
      category: QrVisualCategory.celebrations,
      paletteId: 'rose',
      frame: QrFrameStyle.gift,
      modules: QrModuleShape.rounded,
      eyes: QrEyeShape.rounded,
      callToAction: 'Para você',
    ),
    QrVisualModel(
      id: 'party-wedding',
      name: 'Casamento',
      category: QrVisualCategory.celebrations,
      paletteId: 'olive',
      frame: QrFrameStyle.wreath,
      modules: QrModuleShape.dots,
      eyes: QrEyeShape.leaf,
      callToAction: 'Nosso grande dia',
    ),
    QrVisualModel(
      id: 'party-love',
      name: 'Com amor',
      category: QrVisualCategory.celebrations,
      paletteId: 'rose',
      frame: QrFrameStyle.sticker,
      modules: QrModuleShape.hearts,
      eyes: QrEyeShape.circle,
      callToAction: 'Com amor',
    ),
    QrVisualModel(
      id: 'creator-gradient',
      name: 'Degradê',
      category: QrVisualCategory.creators,
      paletteId: 'party',
      modules: QrModuleShape.rounded,
      eyes: QrEyeShape.rounded,
      gradient: true,
    ),
    QrVisualModel(
      id: 'creator-sticker',
      name: 'Adesivo',
      category: QrVisualCategory.creators,
      paletteId: 'tropical',
      frame: QrFrameStyle.sticker,
      modules: QrModuleShape.dots,
      eyes: QrEyeShape.circle,
      callToAction: 'Me siga',
    ),
    QrVisualModel(
      id: 'commerce-menu',
      name: 'Cardápio',
      category: QrVisualCategory.commerce,
      paletteId: 'coffee',
      frame: QrFrameStyle.plaque,
      modules: QrModuleShape.rounded,
      eyes: QrEyeShape.rounded,
      callToAction: 'Nosso cardápio',
    ),
    QrVisualModel(
      id: 'creator-pop',
      name: 'Criador vibrante',
      category: QrVisualCategory.creators,
      paletteId: 'purple-pink',
      frame: QrFrameStyle.stars,
    ),
    QrVisualModel(
      id: 'creator-clean',
      name: 'Perfil minimalista',
      category: QrVisualCategory.creators,
      paletteId: 'classic',
      frame: QrFrameStyle.none,
    ),
    QrVisualModel(
      id: 'creator-floral',
      name: 'Floral delicado',
      category: QrVisualCategory.creators,
      paletteId: 'lavender',
      frame: QrFrameStyle.floral,
    ),
    QrVisualModel(
      id: 'business-blue',
      name: 'Corporativo azul',
      category: QrVisualCategory.business,
      paletteId: 'corporate-blue',
      frame: QrFrameStyle.simple,
    ),
    QrVisualModel(
      id: 'business-minimal',
      name: 'Profissional essencial',
      category: QrVisualCategory.business,
      paletteId: 'minimal',
      frame: QrFrameStyle.text,
    ),
    QrVisualModel(
      id: 'commerce-green',
      name: 'Serviços em verde',
      category: QrVisualCategory.commerce,
      paletteId: 'forest',
      frame: QrFrameStyle.botanical,
    ),
    QrVisualModel(
      id: 'commerce-blue',
      name: 'Cardápio e avaliações',
      category: QrVisualCategory.commerce,
      paletteId: 'ocean',
      frame: QrFrameStyle.simple,
    ),
    QrVisualModel(
      id: 'event-scan',
      name: 'Convite festivo',
      category: QrVisualCategory.events,
      paletteId: 'sunset',
      frame: QrFrameStyle.confetti,
    ),
    QrVisualModel(
      id: 'event-contact',
      name: 'Romântico',
      category: QrVisualCategory.events,
      paletteId: 'berry',
      frame: QrFrameStyle.hearts,
    ),
  ];

  static QrVisualPalette palette(String id) =>
      palettes.firstWhere((palette) => palette.id == id);

  static QrVisualModel model(String id) =>
      models.firstWhere((model) => model.id == id);
}

/// WCAG relative-luminance contrast ratio. QR colors below 4.5:1 are rejected.
double contrastRatio(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}
