enum QrContentKind { url, phone, email, whatsapp, wifi, vcard, sms, text }

class QrContentInterpretation {
  const QrContentInterpretation({
    required this.kind,
    required this.rawValue,
    this.uri,
    this.fields = const {},
  });

  final QrContentKind kind;
  final String rawValue;
  final Uri? uri;
  final Map<String, String> fields;

  bool get hasExternalAction => uri != null;
}

/// Conservative, side-effect-free interpretation of data decoded from a code.
/// This class never opens links, sends messages, or joins networks.
class QrContentInterpreter {
  const QrContentInterpreter();

  QrContentInterpretation interpret(String value) {
    final raw = value.trim();
    if (raw.isEmpty) {
      return QrContentInterpretation(kind: QrContentKind.text, rawValue: value);
    }

    final wifi = _parseWifi(raw);
    if (wifi != null) {
      return QrContentInterpretation(
        kind: QrContentKind.wifi,
        rawValue: value,
        fields: wifi,
      );
    }

    if (raw.toUpperCase().startsWith('BEGIN:VCARD')) {
      return QrContentInterpretation(
        kind: QrContentKind.vcard,
        rawValue: value,
        fields: _parseVcard(raw),
      );
    }

    if (raw.toUpperCase().startsWith('MECARD:')) {
      final fields = _parseMeCard(raw);
      if (fields.isNotEmpty) {
        return QrContentInterpretation(
          kind: QrContentKind.vcard,
          rawValue: value,
          fields: fields,
        );
      }
    }

    final uri = Uri.tryParse(raw);
    if (uri != null) {
      final scheme = uri.scheme.toLowerCase();
      if ((scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty) {
        if (uri.host.toLowerCase() == 'wa.me' ||
            uri.host.toLowerCase().endsWith('.whatsapp.com')) {
          return QrContentInterpretation(
            kind: QrContentKind.whatsapp,
            rawValue: value,
            uri: uri,
          );
        }
        return QrContentInterpretation(
          kind: QrContentKind.url,
          rawValue: value,
          uri: uri,
        );
      }
      if (scheme == 'tel' && uri.path.isNotEmpty) {
        return QrContentInterpretation(
          kind: QrContentKind.phone,
          rawValue: value,
          uri: uri,
        );
      }
      if (scheme == 'mailto' && uri.path.contains('@')) {
        return QrContentInterpretation(
          kind: QrContentKind.email,
          rawValue: value,
          uri: uri,
        );
      }
      if (scheme == 'sms' && uri.path.isNotEmpty) {
        return QrContentInterpretation(
          kind: QrContentKind.sms,
          rawValue: value,
          uri: uri,
        );
      }
      if (scheme == 'whatsapp' && uri.host == 'send') {
        return QrContentInterpretation(
          kind: QrContentKind.whatsapp,
          rawValue: value,
          uri: uri,
        );
      }
    }

    if (_looksLikePhone(raw)) {
      final phone = raw.replaceAll(RegExp(r'[^+0-9]'), '');
      return QrContentInterpretation(
        kind: QrContentKind.phone,
        rawValue: value,
        uri: Uri(scheme: 'tel', path: phone),
      );
    }
    if (_looksLikeEmail(raw)) {
      return QrContentInterpretation(
        kind: QrContentKind.email,
        rawValue: value,
        uri: Uri(scheme: 'mailto', path: raw),
      );
    }

    return QrContentInterpretation(kind: QrContentKind.text, rawValue: value);
  }

  bool _looksLikePhone(String value) {
    // Bare digits are usually product codes, documents or dates, so only an
    // international prefix, a separated area code or 0800 marks a phone.
    if (RegExp(r'^\+[0-9().\-\s]+$').hasMatch(value)) {
      final digits = value.replaceAll(RegExp(r'\D'), '').length;
      return digits >= 7 && digits <= 15;
    }
    return RegExp(
      r'^(?:(?:\(\d{2}\)\s?|\d{2}\s)9?\d{4}[-\s]?\d{4}|0800[-\s]?\d{3}[-\s]?\d{4})$',
    ).hasMatch(value);
  }

  bool _looksLikeEmail(String value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);

  Map<String, String> _parseMeCard(String value) {
    final fields = <String, String>{};
    final body = value.substring(value.indexOf(':') + 1);
    const labels = {
      'N': 'Nome',
      'TEL': 'Telefone',
      'EMAIL': 'E-mail',
      'ORG': 'Organiza\u00e7\u00e3o',
      'URL': 'Site',
      'ADR': 'Endere\u00e7o',
      'NOTE': 'Observa\u00e7\u00e3o',
    };

    for (final part in body.split(';')) {
      final separator = part.indexOf(':');
      if (separator <= 0) continue;
      final key = part.substring(0, separator).toUpperCase();
      final label = labels[key];
      if (label == null) continue;
      final content = part.substring(separator + 1).trim();
      if (content.isNotEmpty) fields.putIfAbsent(label, () => content);
    }
    return Map.unmodifiable(fields);
  }

  Map<String, String> _parseVcard(String value) {
    final fields = <String, String>{};
    for (final line in value.split(RegExp(r'\r?\n'))) {
      final separator = line.indexOf(':');
      if (separator <= 0) continue;
      final property = line
          .substring(0, separator)
          .split(';')
          .first
          .toUpperCase();
      const allowed = {'FN', 'N', 'ORG', 'TITLE', 'TEL', 'EMAIL', 'URL'};
      if (!allowed.contains(property)) continue;
      final content = line.substring(separator + 1).trim();
      if (content.isEmpty) continue;
      final label = switch (property) {
        'FN' => 'Nome',
        'N' => 'Nome estruturado',
        'ORG' => 'Organização',
        'TITLE' => 'Cargo',
        'TEL' => 'Telefone',
        'EMAIL' => 'E-mail',
        'URL' => 'Site',
        _ => property,
      };
      fields.putIfAbsent(label, () => content);
    }
    return Map.unmodifiable(fields);
  }

  Map<String, String>? _parseWifi(String value) {
    if (!value.startsWith('WIFI:')) return null;
    final body = value.substring(5);
    final fields = <String, String>{};
    final parts = <String>[];
    final buffer = StringBuffer();
    var escaped = false;
    for (final rune in body.runes) {
      final char = String.fromCharCode(rune);
      if (escaped) {
        buffer.write(char);
        escaped = false;
      } else if (char == r'\') {
        escaped = true;
      } else if (char == ';') {
        parts.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    if (buffer.isNotEmpty) parts.add(buffer.toString());
    for (final part in parts) {
      final separator = part.indexOf(':');
      if (separator <= 0) continue;
      final key = part.substring(0, separator);
      if (const {'S', 'T', 'P', 'H'}.contains(key)) {
        fields[key] = part.substring(separator + 1);
      }
    }
    return fields.containsKey('S') ? Map.unmodifiable(fields) : null;
  }
}

/// Returns a presentation-safe version of QR content without changing the
/// original value used for storage, synchronization, copying, or export.
String maskQrContentForDisplay(String value) {
  if (value.startsWith('WIFI:')) {
    final body = value.substring(5);
    final output = StringBuffer('WIFI:');
    var segmentStart = 0;
    var escaped = false;
    for (var index = 0; index < body.length; index++) {
      final character = body[index];
      if (escaped) {
        escaped = false;
      } else if (character == r'\') {
        escaped = true;
      } else if (character == ';') {
        final segment = body.substring(segmentStart, index);
        output
          ..write(segment.startsWith('P:') ? 'P:••••' : segment)
          ..write(';');
        segmentStart = index + 1;
      }
    }
    final lastSegment = body.substring(segmentStart);
    output.write(lastSegment.startsWith('P:') ? 'P:••••' : lastSegment);
    return output.toString();
  }

  if (value.toUpperCase().startsWith('BEGIN:VCARD')) {
    return value
        .split(RegExp(r'\r?\n'))
        .map((line) {
          final separator = line.indexOf(':');
          if (separator <= 0) return line;
          final property = line
              .substring(0, separator)
              .split(';')
              .first
              .toUpperCase();
          final label = switch (property) {
            'TEL' => 'Telefone',
            'EMAIL' => 'E-mail',
            'ADR' => 'Endereço',
            'NOTE' => 'Observação',
            _ => null,
          };
          if (label == null) return line;
          return '${line.substring(0, separator + 1)}${maskQrContactField(label, line.substring(separator + 1))}';
        })
        .join('\n');
  }

  if (value.toUpperCase().startsWith('MECARD:')) {
    final body = value.substring(value.indexOf(':') + 1);
    final output = StringBuffer('MECARD:');
    final segment = StringBuffer();
    var escaped = false;

    void flushSegment() {
      final part = segment.toString();
      final separator = part.indexOf(':');
      if (separator <= 0) {
        output.write(part);
      } else {
        final key = part.substring(0, separator).toUpperCase();
        final label = switch (key) {
          'TEL' => 'Telefone',
          'EMAIL' => 'E-mail',
          'ADR' => 'Endereço',
          'NOTE' => 'Observação',
          _ => null,
        };
        output.write(
          label == null
              ? part
              : '${part.substring(0, separator + 1)}${maskQrContactField(label, part.substring(separator + 1))}',
        );
      }
      segment.clear();
    }

    for (final character in body.split('')) {
      if (escaped) {
        segment.write(character);
        escaped = false;
      } else if (character == r'\') {
        segment.write(character);
        escaped = true;
      } else if (character == ';') {
        flushSegment();
        output.write(';');
      } else {
        segment.write(character);
      }
    }
    flushSegment();
    return output.toString();
  }

  return value;
}

String maskQrContactField(String label, String value) {
  switch (label.toLowerCase()) {
    case 'telefone':
      final digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits.length <= 2) return '••••';
      return '•••• ${digits.substring(digits.length - 2)}';
    case 'e-mail':
      final separator = value.indexOf('@');
      if (separator <= 0) return '••••';
      final local = value.substring(0, separator);
      final visible = local.isEmpty ? '' : local.substring(0, 1);
      return '$visible••••${value.substring(separator)}';
    case 'endereço':
    case 'observação':
      return '••••';
    default:
      return value;
  }
}

bool qrContentContainsSensitiveFields(String value) {
  final kind = const QrContentInterpreter().interpret(value).kind;
  return kind == QrContentKind.wifi || kind == QrContentKind.vcard;
}
