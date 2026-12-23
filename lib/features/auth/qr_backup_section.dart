import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/qr_backup.dart';
import '../../domain/qr_record_repository.dart';
import '../shared/save_user_file.dart';

/// Lets the user keep a copy of the library and bring it back.
class QrBackupSection extends StatefulWidget {
  const QrBackupSection({
    super.key,
    required this.repository,
    required this.onImported,
    @visibleForTesting this.pickFile = _pickBackupFile,
    @visibleForTesting this.saveFile = _saveBackupFile,
  });

  final QrRecordRepository repository;
  final VoidCallback onImported;

  /// Returns null when the user cancels.
  final Future<Uint8List?> Function() pickFile;
  final Future<void> Function(String name, Uint8List bytes) saveFile;

  @override
  State<QrBackupSection> createState() => _QrBackupSectionState();
}

class _FileTooLarge implements Exception {
  const _FileTooLarge();
}

Future<Uint8List?> _pickBackupFile() async {
  // Android does not reliably recognize the JSON type, so any file is listed.
  final files = await FilePicker.pickFiles();
  if (files.isEmpty) return null;
  final file = files.single;
  final size = await file.length();
  if (size != null && size > QrBackup.maxFileBytes) throw const _FileTooLarge();
  return file.readAsBytes();
}

Future<void> _saveBackupFile(String name, Uint8List bytes) => saveUserFile(
  name: name,
  bytes: bytes,
  extension: 'json',
  mimeType: 'application/json',
);

class _QrBackupSectionState extends State<QrBackupSection> {
  bool _busy = false;
  String? _message;
  bool _failed = false;

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _failed = false;
    });
    String? message;
    var failed = false;
    try {
      message = await action();
    } on _FileTooLarge {
      failed = true;
      message = 'O arquivo é grande demais para ser um backup do QR Ops.';
    } on FormatException {
      failed = true;
      message = 'Este arquivo não é um backup do QR Ops.';
    } on Object {
      failed = true;
      message = 'Não foi possível concluir. Tente novamente.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
      _failed = failed;
    });
  }

  Future<String?> _export() async {
    final backup = await QrBackup(widget.repository).export();
    if (backup.count == 0) return 'Ainda não há nada para guardar.';
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    final date =
        '${now.year}-${two(now.month)}-${two(now.day)}-${two(now.hour)}${two(now.minute)}${two(now.second)}';
    await widget.saveFile('qr-ops-backup-$date', backup.bytes);
    return 'Backup criado com ${_items(backup.count)}.';
  }

  Future<String?> _import() async {
    final bytes = await widget.pickFile();
    if (bytes == null) return null;
    final result = await QrBackup(widget.repository).import(bytes);
    if (result.added > 0) widget.onImported();
    return [
      result.added == 0
          ? 'Nenhum item novo.'
          : 'Trouxemos ${_items(result.added)}.',
      if (result.alreadyPresent > 0)
        '${_items(result.alreadyPresent)} já existiam aqui e não mudaram.',
      if (result.failed > 0)
        'Não foi possível trazer ${_items(result.failed)}.',
    ].join(' ');
  }

  static String _items(int count) => count == 1 ? '1 item' : '$count itens';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Backup', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        const Text(
          'Guarde uma cópia da biblioteca, do histórico e dos textos. Sem ela, limpar os dados do navegador ou desinstalar o app apaga tudo.',
        ),
        const SizedBox(height: 4),
        Text(
          'O arquivo não é protegido por senha e pode conter senhas de Wi-Fi.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.icon(
              key: const ValueKey('qr-backup-export'),
              onPressed: _busy ? null : () => _run(_export),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Fazer backup'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('qr-backup-import'),
              onPressed: _busy ? null : () => _run(_import),
              icon: const Icon(Icons.restore_rounded),
              label: const Text('Restaurar'),
            ),
          ],
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(semanticsLabel: 'Aguarde'),
          ),
        if (_message case final message?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                key: const ValueKey('qr-backup-message'),
                style: _failed
                    ? TextStyle(color: theme.colorScheme.error)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}
