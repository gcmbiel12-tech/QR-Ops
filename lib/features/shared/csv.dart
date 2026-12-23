import 'dart:convert';
import 'dart:typed_data';

/// Quotes a cell and neutralizes spreadsheet formulas from untrusted codes.
String csvCell(String value) {
  final safeValue = RegExp(r'^\s*[=+\-@]').hasMatch(value) ? "'$value" : value;
  return '"${safeValue.replaceAll('"', '""')}"';
}

/// Encodes rows as a semicolon-separated UTF-8 file that Excel opens correctly.
Uint8List encodeCsv(List<String> header, Iterable<List<String>> rows) {
  final lines = [
    header.join(';'),
    for (final row in rows) row.map(csvCell).join(';'),
  ];
  return Uint8List.fromList(utf8.encode('\uFEFF${lines.join('\r\n')}'));
}
