import 'dart:convert';

import 'package:flutter/material.dart';

import '../../data/qr_sync_service.dart';
import '../../domain/qr_record.dart';
import '../../domain/qr_record_repository.dart';
import 'qr_backup_section.dart';

class QrStorageSummaryCard extends StatefulWidget {
  const QrStorageSummaryCard({
    super.key,
    required this.repository,
    this.syncService,
    this.ownerId,
  });

  final QrRecordRepository repository;
  final QrSyncService? syncService;
  final String? ownerId;

  @override
  State<QrStorageSummaryCard> createState() => _QrStorageSummaryCardState();
}

class _QrStorageSummaryCardState extends State<QrStorageSummaryCard> {
  static const _recordLimit = 10000;
  late Future<_StorageSummary> _summary;

  @override
  void initState() {
    super.initState();
    _summary = _load();
  }

  @override
  void didUpdateWidget(covariant QrStorageSummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.syncService != widget.syncService ||
        oldWidget.ownerId != widget.ownerId) {
      _summary = _load();
    }
  }

  Future<_StorageSummary> _load() async {
    final loadedRecords = await widget.repository.listLatest(
      limit: _recordLimit + 1,
    );
    final records = loadedRecords.take(_recordLimit).toList(growable: false);
    var estimatedBytes = 0;
    var saved = 0;
    var reads = 0;
    var ocr = 0;

    for (final record in records) {
      estimatedBytes += utf8.encode(record.content).length;
      estimatedBytes += utf8.encode(record.name).length;
      estimatedBytes += utf8.encode(record.description).length;
      estimatedBytes += utf8.encode(record.category).length;
      switch (record.operation) {
        case QrRecordOperation.create:
          saved++;
        case QrRecordOperation.read:
          reads++;
        case QrRecordOperation.ocr:
          ocr++;
      }
    }

    final ownerId = widget.ownerId;
    final sync = widget.syncService;
    int? pending;
    DateTime? lastSync;
    var syncUnavailable = false;
    if (ownerId != null && sync != null) {
      try {
        pending = await sync.pendingCount(ownerId);
        lastSync = await sync.lastSyncAt(ownerId);
      } on Object {
        pending = null;
        lastSync = null;
        syncUnavailable = true;
      }
    }

    return _StorageSummary(
      total: records.length,
      saved: saved,
      reads: reads,
      ocr: ocr,
      estimatedBytes: estimatedBytes,
      isTruncated: loadedRecords.length > _recordLimit,
      pendingSync: pending,
      lastSyncAt: lastSync,
      syncUnavailable: syncUnavailable,
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes bytes';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} às $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('qr-storage-summary-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.storage_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Armazenamento neste dispositivo',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Atualizar armazenamento',
                  onPressed: () => setState(() => _summary = _load()),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            FutureBuilder<_StorageSummary>(
              future: _summary,
              builder: (context, snapshot) {
                // Old numbers stay while reloading, so the page does not jump.
                if (snapshot.connectionState != ConnectionState.done &&
                    !snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  return const Text(
                    'Não foi possível consultar o armazenamento local.',
                  );
                }
                final summary = snapshot.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _metric(
                      'Registros armazenados',
                      summary.isTruncated
                          ? '${_number(summary.total)} (máx.)'
                          : _number(summary.total),
                    ),
                    _metric('QR Codes salvos', _number(summary.saved)),
                    _metric('Leituras', _number(summary.reads)),
                    _metric('Textos OCR', _number(summary.ocr)),
                    _metric(
                      'Conteúdo e metadados (estimativa)',
                      _formatBytes(summary.estimatedBytes),
                    ),
                    if (summary.pendingSync != null) ...[
                      const Divider(height: 20),
                      _metric(
                        'Operações aguardando sincronização',
                        _number(summary.pendingSync!),
                      ),
                      _metric(
                        'Última sincronização',
                        summary.lastSyncAt == null
                            ? 'Ainda não realizada'
                            : _formatDate(summary.lastSyncAt!),
                      ),
                    ] else if (summary.syncUnavailable) ...[
                      const Divider(height: 20),
                      const Text(
                        'Não foi possível consultar a fila de sincronização.',
                      ),
                    ],
                    if (summary.isTruncated)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'A contagem está limitada aos 10.000 registros mais recentes.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'O tamanho é uma estimativa do conteúdo textual, não o tamanho físico do banco de dados.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Leituras são removidas automaticamente após 7 dias. QR Codes salvos permanecem até você excluí-los.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                );
              },
            ),
            const Divider(height: 28),
            QrBackupSection(
              repository: widget.repository,
              onImported: () => setState(() => _summary = _load()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  String _number(int value) => value.toString();
}

class _StorageSummary {
  const _StorageSummary({
    required this.total,
    required this.saved,
    required this.reads,
    required this.ocr,
    required this.estimatedBytes,
    required this.isTruncated,
    required this.pendingSync,
    required this.lastSyncAt,
    required this.syncUnavailable,
  });

  final int total;
  final int saved;
  final int reads;
  final int ocr;
  final int estimatedBytes;
  final bool isTruncated;
  final int? pendingSync;
  final DateTime? lastSyncAt;
  final bool syncUnavailable;
}
