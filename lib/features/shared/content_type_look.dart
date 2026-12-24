import 'package:flutter/material.dart';

/// Name, icon and color of a content type, the same on every screen.
class ContentTypeLook {
  const ContentTypeLook(this.label, this.icon, this._color);

  final String label;
  final IconData icon;
  final Color _color;

  static const _looks = {
    'text': ContentTypeLook('Texto', Icons.text_fields, Color(0xFFA86200)),
    'url': ContentTypeLook('Link', Icons.language, Color(0xFF5B4FCF)),
    'whatsapp': ContentTypeLook('WhatsApp', Icons.chat, Color(0xFF14833F)),
    'wifi': ContentTypeLook('Wi-Fi', Icons.wifi, Color(0xFF1769C9)),
    'phone': ContentTypeLook('Telefone', Icons.phone, Color(0xFF007A6C)),
    'email': ContentTypeLook('E-mail', Icons.email_outlined, Color(0xFFC2500F)),
    'sms': ContentTypeLook('SMS', Icons.sms_outlined, Color(0xFF7B4BB7)),
    'image': ContentTypeLook('Imagem', Icons.image_outlined, Color(0xFFB82C78)),
    'pdf': ContentTypeLook(
      'PDF',
      Icons.picture_as_pdf_outlined,
      Color(0xFFC62828),
    ),
    'vcard': ContentTypeLook(
      'Contato',
      Icons.person_outline,
      Color(0xFF4A6572),
    ),
  };

  static final Iterable<String> types = _looks.keys;

  static ContentTypeLook of(String type) =>
      _looks[type] ??
      ContentTypeLook(type, Icons.qr_code, _looks['text']!._color);

  /// Readable over [tint] and over the screen, in light and dark themes.
  Color color(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light
      ? _color
      : Color.lerp(_color, Colors.white, .55)!;

  Color tint(BuildContext context) => Color.alphaBlend(
    color(context).withValues(alpha: .12),
    Theme.of(context).brightness == Brightness.light
        ? Colors.white
        : Theme.of(context).colorScheme.surface,
  );
}

/// The icon of a type in a block of its color.
class ContentTypeBadge extends StatelessWidget {
  const ContentTypeBadge({super.key, required this.look, this.size = 42});

  final ContentTypeLook look;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: look.color(context),
      borderRadius: BorderRadius.circular(size * .31),
    ),
    child: Icon(
      look.icon,
      color: Theme.of(context).colorScheme.surface,
      size: size * .54,
    ),
  );
}
