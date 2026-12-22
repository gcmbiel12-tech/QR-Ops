import 'package:flutter/material.dart';

import '../../data/qr_sync_service.dart';
import '../../domain/qr_content_interpreter.dart';
import '../../domain/qr_record.dart';
import '../../domain/qr_sync_contract.dart';

/// Shows account items that need a decision: records created before signing in
/// and sync conflicts. Takes no space when there is nothing to decide.
class QrSyncNoticeCard extends StatefulWidget {
  const QrSyncNoticeCard({
    super.key,
    required this.syncService,
    required this.ownerId,
    this.canPostponeImport = false,
  });

  final QrSyncService syncService;
  final String ownerId;
  final bool canPostponeImport;

  @override
  State<QrSyncNoticeCard> createState() => _QrSyncNoticeCardState();
}

class _QrSyncNoticeCardState extends State<QrSyncNoticeCard> {
  int _localItems = 0;
  List<QrSyncConflict> _conflicts = const [];
  bool _importPostponed = false;
  bool _busy = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    widget.syncService.changes.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(covariant QrSyncNoticeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.syncService == widget.syncService &&
        oldWidget.ownerId == widget.ownerId) {
      return;
    }
    oldWidget.syncService.changes.removeListener(_load);
    widget.syncService.changes.addListener(_load);
    _localItems = 0;
    _conflicts = const [];
    _importPostponed = false;
    _load();
  }

  @override
  void dispose() {
    widget.syncService.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    try {
      final local = await widget.syncService.localRecordsForImport(
        widget.ownerId,
      );
      final conflicts = await widget.syncService.conflicts(widget.ownerId);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _localItems = local.length;
        _conflicts = conflicts;
      });
    } on Object {
      // The account may have changed meanwhile; the next change reloads.
    }
  }

  Future<void> _run(
    Future<void> Function() action, {
    required String success,
    required String failure,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    var message = success;
    try {
      await action();
    } on Object {
      message = failure;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(message)));
    await _load();
  }

  /// Being offline is not a failure here: the outbox resumes on the next cycle.
  Future<void> _syncNow() async {
    try {
      await widget.syncService.syncOnce(widget.ownerId);
    } on Object {
      return;
    }
  }

  Future<void> _import() async {
    final ownerId = widget.ownerId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Trazer itens para esta conta?'),
        content: const Text(
          'Os itens criados neste dispositivo antes do login passarão a pertencer a esta conta. QR Codes e leituras serão enviados à nuvem com o conteúdo completo, que pode incluir dados pessoais ou senhas. Textos OCR continuam somente neste dispositivo.\n\nDepois disso, eles só aparecem com esta conta conectada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Trazer para a conta'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || ownerId != widget.ownerId) return;
    await _run(
      () async {
        await widget.syncService.importLocalRecords(
          ownerId: ownerId,
          consentGranted: true,
        );
        await _syncNow();
      },
      success: 'Itens adicionados à sua conta.',
      failure: 'Não foi possível trazer os itens. Tente novamente.',
    );
  }

  Future<void> _reviewConflict() async {
    final ownerId = widget.ownerId;
    final conflict = _conflicts.first;
    final local = conflict.localRecord;
    final choice = await showDialog<QrSyncConflictChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Qual versão manter?'),
        content: SingleChildScrollView(
          child: Text(
            local == null
                ? 'Você excluiu este item aqui, mas ele foi alterado em outro dispositivo. Ao usar a versão da nuvem, ele volta a aparecer.'
                : 'O item abaixo foi alterado aqui e em outro dispositivo.\n\n${_describe(local)}\n\nUsar a versão da nuvem descarta a alteração feita aqui; se o item foi excluído em outro dispositivo, ele também sai deste. Manter as duas salva a versão deste dispositivo como um novo item.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Decidir depois'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, QrSyncConflictChoice.useCloud),
            child: const Text('Usar versão da nuvem'),
          ),
          if (local != null)
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, QrSyncConflictChoice.keepBoth),
              child: const Text('Manter as duas'),
            ),
        ],
      ),
    );
    if (choice == null || !mounted || ownerId != widget.ownerId) return;
    await _run(
      () async {
        await widget.syncService.resolveConflict(
          ownerId,
          conflict.recordId,
          choice,
        );
        await _syncNow();
      },
      success: 'Conflito resolvido.',
      failure: 'Não foi possível resolver o conflito. Tente novamente.',
    );
  }

  String _describe(QrRecord record) {
    final name = record.name.trim();
    final content = maskQrContentForDisplay(record.content);
    final short = content.length > 120
        ? '${content.substring(0, 120)}…'
        : content;
    return name.isEmpty ? short : '$name\n$short';
  }

  @override
  Widget build(BuildContext context) {
    final showImport = _localItems > 0 && !_importPostponed;
    if (!showImport && _conflicts.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showImport)
          _notice(
            icon: Icons.move_to_inbox_outlined,
            text: _localItems == 1
                ? '1 item criado neste dispositivo ainda não está na sua conta.'
                : '$_localItems itens criados neste dispositivo ainda não estão na sua conta.',
            actions: [
              if (widget.canPostponeImport)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _importPostponed = true),
                  child: const Text('Agora não'),
                ),
              FilledButton(
                key: const ValueKey('sync-import-local'),
                onPressed: _busy ? null : _import,
                child: const Text('Trazer para a conta'),
              ),
            ],
          ),
        if (_conflicts.isNotEmpty)
          _notice(
            icon: Icons.sync_problem_outlined,
            text: _conflicts.length == 1
                ? '1 item foi alterado em mais de um dispositivo e parou de sincronizar.'
                : '${_conflicts.length} itens foram alterados em mais de um dispositivo e pararam de sincronizar.',
            actions: [
              FilledButton(
                key: const ValueKey('sync-review-conflict'),
                onPressed: _busy ? null : _reviewConflict,
                child: const Text('Resolver'),
              ),
            ],
          ),
      ],
    );
  }

  Widget _notice({
    required IconData icon,
    required String text,
    required List<Widget> actions,
  }) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 12),
              Expanded(child: Text(text)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.end, spacing: 8, children: actions),
        ],
      ),
    ),
  );
}
