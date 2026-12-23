import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/qr_content_interpreter.dart';
import '../../domain/qr_record.dart';
import '../../domain/qr_record_repository.dart';
import '../shared/csv.dart';
import 'barcode_format_label.dart';
import 'qr_image_decoder.dart';
import 'qr_scanner_zoom_control.dart';
import '../shared/save_user_file.dart';

/// A code captured in the current batch. [format] is its readable type.
class QrBatchScanItem {
  QrBatchScanItem(this.value, {this.format = 'QR Code'});

  final String value;
  final String format;

  /// Whether it is already in the history, so saving again skips it.
  bool saved = false;
}

class QrBatchScanPage extends StatefulWidget {
  const QrBatchScanPage({
    super.key,
    required this.repository,
    required this.onRecordsSaved,
    @visibleForTesting this.initialItems = const [],
  });

  final QrRecordRepository repository;
  final VoidCallback onRecordsSaved;
  final List<QrBatchScanItem> initialItems;

  @override
  State<QrBatchScanPage> createState() => _QrBatchScanPageState();
}

class _QrBatchScanPageState extends State<QrBatchScanPage> {
  late final MobileScannerController _controller;
  late final List<QrBatchScanItem> _items = [...widget.initialItems];
  late final Set<String> _seen = {for (final item in _items) item.value};
  bool _running = false;
  bool _finished = false;
  bool _allowDuplicates = false;
  bool _saving = false;
  String? _message;

  bool get _supportsZoom =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  QrBatchScanItem? _pending;

  int get _unsavedCount => _items.where((item) => !item.saved).length;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      autoStart: false,
      detectionSpeed: DetectionSpeed.normal,
      // Lista vazia habilita todos os formatos suportados pelo scanner.
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_running || _finished || _saving) return;
    try {
      await _controller.start();
      if (mounted) {
        setState(() {
          _running = true;
          _message = 'Leitura ativa. Posicione um código diante da câmera.';
          _pending = null;
        });
      }
    } on Object {
      if (mounted) {
        setState(
          () => _message = 'Não foi possível iniciar a câmera. Verifique as permissões do dispositivo.',
        );
      }
    }
  }

  Future<void> _pause() async {
    if (!_running) return;
    await _controller.stop();
    if (mounted) {
      setState(() {
        _running = false;
        _pending = null;
        _message = 'Leitura pausada. Pressione Retomar para continuar.';
      });
    }
  }

  Future<void> _setZoomScale(double value) async {
    try {
      await _controller.setZoomScale(value);
    } on Object {
      if (mounted) {
        setState(
          () =>
              _message = 'O controle de zoom não está disponível nesta câmera.',
        );
      }
    }
  }

  Future<void> _toggleTorch() async {
    if (!_running || _controller.value.torchState == TorchState.unavailable) {
      return;
    }
    try {
      await _controller.toggleTorch();
      if (mounted) {
        setState(() {
          _message = _controller.value.torchState == TorchState.on
              ? 'Lanterna ligada.'
              : 'Lanterna desligada.';
        });
      }
    } on Object {
      if (mounted) {
        setState(
          () => _message =
              'Não foi possível alterar a lanterna neste dispositivo.',
        );
      }
    }
  }

  void _capturePending() {
    final item = _pending;
    if (!_running || _finished || item == null) return;
    _addCaptured(item, source: 'câmera');
  }

  void _addCaptured(QrBatchScanItem item, {required String source}) {
    if (!_allowDuplicates && !_seen.add(item.value)) {
      setState(() {
        _pending = null;
        _message = 'Código duplicado ignorado.';
      });
      return;
    }

    _seen.add(item.value);
    setState(() {
      _items.add(item);
      _pending = null;
      _message = source == 'imagem' ? 'Código da imagem adicionado ao lote.' : 'Código capturado. Posicione o próximo QR Code na mira e pressione Capturar.';
    });
  }

  Future<void> _pickImage() async {
    if (_running || _finished || _saving) return;

    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (!mounted || image == null) return;
      if (await image.length() > maxQrImageBytes) {
        if (mounted) {
          setState(() => _message = 'A imagem excede o limite de 20 MB.');
        }
        return;
      }

      final bytes = await image.readAsBytes();
      if (bytes.isEmpty || bytes.length > maxQrImageBytes) {
        setState(
          () => _message = bytes.isEmpty
              ? 'A imagem selecionada está vazia.'
              : 'A imagem excede o limite de 20 MB.',
        );
        return;
      }

      String value;
      var format = 'QR Code';
      if (!kIsWeb && image.path.isNotEmpty) {
        final capture = await _controller.analyzeImage(image.path);
        final barcode = capture?.barcodes
            .where((item) => item.rawValue?.trim().isNotEmpty ?? false)
            .firstOrNull;
        value = barcode?.rawValue?.trim() ?? '';
        if (barcode != null) format = barcodeFormatLabel(barcode.format);
      } else {
        value = decodeQrFromImageBytes(bytes);
      }

      if (!mounted) return;
      if (value.isEmpty) {
        setState(
          () => _message = 'Nenhum QR Code ou código de barras legível foi encontrado na imagem.',
        );
        return;
      }

      _addCaptured(QrBatchScanItem(value, format: format), source: 'imagem');
    } on Object {
      if (mounted) {
        setState(
          () => _message = kIsWeb
              ? 'Não foi possível ler o QR Code da imagem selecionada.'
              : 'Não foi possível ler o código da imagem selecionada. Tente outra imagem.',
        );
      }
    }
  }

  Future<void> _finish() async {
    await _pause();
    if (mounted) {
      setState(() {
        _finished = true;
        _message = 'Revise os resultados antes de salvar ou exportar.';
      });
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_running || _finished || capture.size.isEmpty) return;
    final candidates = capture.barcodes
        .where((barcode) => barcode.rawValue?.trim().isNotEmpty ?? false)
        .where(
          (barcode) =>
              _allowDuplicates || !_seen.contains(barcode.rawValue!.trim()),
        )
        .toList(growable: false);
    if (candidates.isEmpty) return;

    final centered = candidates.where((barcode) {
      if (barcode.corners.isEmpty) return false;
      final center =
          barcode.corners.reduce((a, b) => a + b) /
          barcode.corners.length.toDouble();
      final x = center.dx / capture.size.width;
      final y = center.dy / capture.size.height;
      return x >= 0.25 && x <= 0.75 && y >= 0.15 && y <= 0.85;
    }).firstOrNull;

    final selected =
        centered ??
        (candidates.length == 1 && candidates.first.corners.isEmpty
            ? candidates.first
            : null);
    final value = selected?.rawValue?.trim();
    if (selected == null || value == null || value.isEmpty) {
      if (mounted && _pending != null) {
        setState(() => _pending = null);
      }
      return;
    }
    if (_pending?.value != value && mounted) {
      setState(() {
        _pending = QrBatchScanItem(
          value,
          format: barcodeFormatLabel(selected.format),
        );
        _message = 'QR Code enquadrado. Confira a mira e pressione Capturar.';
      });
    }
  }

  Future<void> _remove(int index) async {
    setState(() {
      _items.removeAt(index);
      _seen
        ..clear()
        ..addAll(_items.map((item) => item.value));
    });
  }

  Future<void> _clear() async {
    if (_items.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Limpar lote?'),
        content: Text(
          'Serão removidos ${_items.length} resultados temporários. O histórico salvo não será alterado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Limpar lote'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _items.clear();
      _seen.clear();
      _message = 'Lote limpo.';
    });
  }

  Future<void> _saveHistory() async {
    final unsaved = _items.where((item) => !item.saved).toList();
    if (_saving || unsaved.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Salvar leituras no histórico?'),
        content: Text(
          '${unsaved.length} resultados serão adicionados ao histórico local. A retenção existente do histórico será mantida.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salvar no histórico'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    var saved = 0;
    var failed = 0;
    try {
      for (final item in unsaved) {
        try {
          await widget.repository.insert(
            QrRecord.read(
              content: item.value,
              symbology: symbologyFromLabel(item.format),
              contentType: const QrContentInterpreter()
                  .interpret(item.value)
                  .kind
                  .name,
            ),
          );
          item.saved = true;
          saved++;
        } on Object {
          failed++;
        }
      }
      if (saved > 0) widget.onRecordsSaved();
      if (mounted) {
        setState(
          () => _message =
              '$saved de ${unsaved.length} leituras salvas.${failed == 0 ? '' : ' Falhas: $failed.'}',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _message = 'Conteúdo copiado.');
  }

  Future<void> _download() async {
    if (_items.isEmpty) return;

    try {
      await saveUserFile(
        name: 'qr-ops-leituras-lote',
        bytes: encodeCsv(
          const ['numero', 'formato', 'conteudo'],
          [
            for (final (index, item) in _items.indexed)
              ['${index + 1}', item.format, item.value],
          ],
        ),
        extension: 'csv',
        mimeType: 'text/csv',
      );
      if (mounted) {
        setState(() => _message = 'Arquivo CSV preparado para salvar.');
      }
    } on Object {
      if (mounted) {
        setState(() => _message = 'Não foi possível exportar o CSV.');
      }
    }
  }

  Future<void> _share() async {
    if (_items.isEmpty) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: _items
              .asMap()
              .entries
              .map((entry) => '${entry.key + 1}. ${entry.value.value}')
              .join('\n'),
          subject: 'Leituras em massa — QR Ops',
        ),
      );
    } on Object {
      if (mounted) {
        setState(() => _message = 'Não foi possível abrir o compartilhamento.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Leitura em massa')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: SizedBox(
                      height: 300,
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _finished
                            ? const ColoredBox(
                                color: Colors.black12,
                                child: Center(
                                  child: Icon(
                                    Icons.fact_check_outlined,
                                    size: 48,
                                  ),
                                ),
                              )
                            : Stack(
                                fit: StackFit.expand,
                                children: [
                                  MobileScanner(
                                    controller: _controller,
                                    onDetect: _onDetect,
                                    errorBuilder: (context, error) =>
                                        const Center(
                                          child: Text(
                                            'C\u00e2mera indispon\u00edvel. Verifique as permiss\u00f5es.',
                                          ),
                                        ),
                                  ),
                                  IgnorePointer(
                                    child: CustomPaint(
                                      painter: _BatchScanReticlePainter(
                                        isDetected: _pending != null,
                                      ),
                                    ),
                                  ),
                                  if (_running && _supportsZoom)
                                    Positioned(
                                      bottom: 10,
                                      left: 12,
                                      right: 12,
                                      child: QrScannerZoomControl(
                                        valueListenable: _controller,
                                        onChanged: _setZoomScale,
                                      ),
                                    ),
                                  if (_pending != null)
                                    const Positioned(
                                      top: 12,
                                      left: 12,
                                      right: 56,
                                      child: Center(
                                        child: Chip(
                                          avatar: Icon(
                                            Icons.center_focus_strong,
                                            size: 18,
                                          ),
                                          label: Text('QR Code enquadrado'),
                                        ),
                                      ),
                                    ),
                                  if (_running)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: IconButton.filledTonal(
                                        key: const ValueKey(
                                          'qr-batch-scan-torch',
                                        ),
                                        tooltip:
                                            _controller.value.torchState ==
                                                TorchState.on
                                            ? 'Desligar lanterna'
                                            : 'Ligar lanterna',
                                        onPressed:
                                            _controller.value.torchState ==
                                                TorchState.unavailable
                                            ? null
                                            : _toggleTorch,
                                        icon: Icon(
                                          _controller.value.torchState ==
                                                  TorchState.on
                                              ? Icons.flashlight_on
                                              : Icons.flashlight_off,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
                if (_running) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    key: const ValueKey('qr-batch-scan-capture'),
                    onPressed: _pending == null ? null : _capturePending,
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Capturar QR Code'),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Enquadre um QR Code na mira e toque em Capturar.',
                    textAlign: TextAlign.center,
                  ),
                ],
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _allowDuplicates,
                  onChanged: _running || _finished
                      ? null
                      : (value) =>
                            setState(() => _allowDuplicates = value ?? false),
                  title: const Text('Permitir códigos duplicados'),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!_running && !_finished)
                      OutlinedButton.icon(
                        key: const ValueKey('qr-batch-scan-pick-image'),
                        onPressed: _saving ? null : _pickImage,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Adicionar imagem'),
                      ),
                    if (!_running && !_finished)
                      FilledButton.icon(
                        key: const ValueKey('qr-batch-scan-start'),
                        onPressed: _saving ? null : _start,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Iniciar leitura'),
                      ),
                    if (_running)
                      OutlinedButton.icon(
                        key: const ValueKey('qr-batch-scan-pause'),
                        onPressed: _pause,
                        icon: const Icon(Icons.pause),
                        label: const Text('Pausar'),
                      ),
                    if (!_running && !_finished && _items.isNotEmpty)
                      FilledButton.icon(
                        key: const ValueKey('qr-batch-scan-resume'),
                        onPressed: _start,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Retomar'),
                      ),
                    if (!_finished && (_running || _items.isNotEmpty))
                      OutlinedButton.icon(
                        key: const ValueKey('qr-batch-scan-finish'),
                        onPressed: _finish,
                        icon: const Icon(Icons.check),
                        label: const Text('Finalizar e revisar'),
                      ),
                    if (_items.isNotEmpty)
                      TextButton.icon(
                        onPressed: _clear,
                        icon: const Icon(Icons.delete_sweep),
                        label: const Text('Limpar lote'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${_items.length} códigos capturados',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (_message != null)
                  Semantics(liveRegion: true, child: Text(_message!)),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) => Card(
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${index + 1}')),
                        title: Text(
                          _items[index].value,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text('Resultado ${index + 1}'),
                            content: SelectableText(_items[index].value),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Fechar'),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _copy(_items[index].value);
                                },
                                child: const Text('Copiar'),
                              ),
                            ],
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: 'Remover do lote',
                          onPressed: _running ? null : () => _remove(index),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_finished && _items.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        key: const ValueKey('qr-batch-scan-save'),
                        onPressed: _saving || _unsavedCount == 0
                            ? null
                            : _saveHistory,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(
                          _saving
                              ? 'Salvando…'
                              : _unsavedCount == 0
                              ? 'Salvo no histórico'
                              : 'Salvar no histórico',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _copy(_items.map((item) => item.value).join('\n')),
                        icon: const Icon(Icons.copy),
                        label: const Text('Copiar todos'),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey('qr-batch-scan-download'),
                        onPressed: _download,
                        icon: const Icon(Icons.download),
                        label: const Text('Baixar CSV'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _share,
                        icon: const Icon(Icons.share),
                        label: const Text('Compartilhar'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _BatchScanReticlePainter extends CustomPainter {
  const _BatchScanReticlePainter({this.isDetected = false});

  final bool isDetected;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.height * 0.72;
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.38);
    final cutout = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)));
    canvas.drawPath(cutout, shade);
    final border = Paint()
      ..color = isDetected ? Colors.greenAccent : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      border,
    );
    final guideLine = Paint()
      ..color = isDetected ? Colors.greenAccent : Colors.redAccent
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(rect.left + 10, rect.center.dy),
      Offset(rect.right - 10, rect.center.dy),
      guideLine,
    );
    final cornerPaint = Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const cornerLength = 28.0;
    for (final corner in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      final dx = corner == rect.topLeft || corner == rect.bottomLeft
          ? cornerLength
          : -cornerLength;
      final dy = corner == rect.topLeft || corner == rect.topRight
          ? cornerLength
          : -cornerLength;
      canvas
        ..drawLine(corner, corner.translate(dx, 0), cornerPaint)
        ..drawLine(corner, corner.translate(0, dy), cornerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BatchScanReticlePainter oldDelegate) =>
      oldDelegate.isDetected != isDetected;
}
