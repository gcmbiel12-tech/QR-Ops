import 'dart:async';
import 'dart:convert';

import 'package:desktop_drop/desktop_drop.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart' as launcher;

import 'barcode_format_label.dart';
import 'qr_batch_scan_page.dart';
import 'qr_image_decoder.dart';
import 'qr_pdf_decoder.dart';
import 'qr_scanner_zoom_control.dart';
import '../../domain/qr_content_interpreter.dart';
import '../../domain/qr_record.dart';
import '../../domain/qr_record_repository.dart';
import '../shared/save_user_file.dart';
import '../shared/offline_error.dart';

@immutable
class QrScanResult {
  const QrScanResult({required this.value, required this.format});

  final String value;
  final String format;
}

typedef QrScanPreviewBuilder = Widget Function(
  BuildContext context,
  ValueChanged<QrScanResult> onResult,
  ValueChanged<String> onError,
);
typedef QrScanUrlLauncher = Future<bool> Function(Uri uri);

class QrScanPage extends StatefulWidget {
  const QrScanPage({
    super.key,
    required this.isActive,
    this.previewBuilder,
    this.repository,
    this.onRecordRead,
    this.urlLauncher,
  });

  final bool isActive;
  final QrRecordRepository? repository;
  final VoidCallback? onRecordRead;
  final QrScanPreviewBuilder? previewBuilder;
  final QrScanUrlLauncher? urlLauncher;

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  late final MobileScannerController _controller;
  QrScanResult? _result;
  QrScanResult? _pendingCameraResult;
  List<QrPdfDecodeResult> _pdfResults = [];
  String? _pdfFileName;
  String? _errorMessage;

  bool _isStarting = false;
  bool _cameraEnabled = false;
  bool _hasRead = false;
  bool _isSavingResult = false;
  bool _resultSaved = false;
  bool _isDraggingImage = false;

  int _startAttempt = 0;

  bool get _usesTestPreview => widget.previewBuilder != null;

  bool get _supportsCamera =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  bool get _supportsZoom =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get _supportsFileDrop =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void initState() {
    super.initState();

    _controller = MobileScannerController(
      autoStart: false,
      detectionSpeed: DetectionSpeed.normal,
      // An empty format list enables every format supported by the plugin.
    );
  }

  @override
  void didUpdateWidget(covariant QrScanPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.isActive && !widget.isActive) {
      _startAttempt++;
      _cameraEnabled = false;
      _isStarting = false;
      _stopCamera();
    }
  }

  @override
  void dispose() {
    _startAttempt++;
    _controller.dispose();
    super.dispose();
  }

  Future<void> _startScanning() async {
    if (!mounted || !widget.isActive) return;
    if (_isStarting || _cameraEnabled) return;

    if (!_usesTestPreview && !_supportsCamera) {
      setState(() {
        _errorMessage =
            'A câmera não está disponível nesta versão. '
            'Use o aplicativo Android ou a versão Web do QR Ops.';
      });
      return;
    }

    final attempt = ++_startAttempt;

    setState(() {
      _result = null;
      _pendingCameraResult = null;
      _pdfResults = [];
      _pdfFileName = null;
      _errorMessage = null;
      _hasRead = false;
      _isStarting = !_usesTestPreview;
    });

    // O preview de teste não utiliza hardware.
    if (_usesTestPreview) {
      setState(() {
        _isStarting = false;
        _cameraEnabled = true;
      });
      return;
    }

    try {
      await _controller.start();

      if (!mounted) return;
      if (attempt != _startAttempt) {
        // A navegação ou o botão Parar pode invalidar a inicialização
        // enquanto o plugin ainda está concluindo start(). Garante que a
        // câmera não permaneça ativa após essa tentativa ter sido cancelada.
        await _stopCamera();
        return;
      }

      final scannerError = _controller.value.error;

      if (scannerError != null) {
        _setError(_messageForScannerError(scannerError));
        return;
      }

      setState(() {
        _isStarting = false;
        _cameraEnabled = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      if (attempt != _startAttempt) {
        await _stopCamera();
        return;
      }
      _setError(_messageForStartError(error));
    }
  }

  Future<void> _stopScanning() async {
    _startAttempt++;

    if (mounted) {
      setState(() {
        _cameraEnabled = false;
        _isStarting = false;
      });
    }

    await _stopCamera();
  }

  Future<void> _returnToScanHome() async {
    _startAttempt++;
    await _stopCamera();
    if (!mounted) return;

    setState(() {
      _result = null;
      _pendingCameraResult = null;
      _pdfResults = [];
      _pdfFileName = null;
      _errorMessage = null;
      _hasRead = false;
      _isStarting = false;
      _cameraEnabled = false;
      _isSavingResult = false;
      _resultSaved = false;
      _isDraggingImage = false;
    });
  }

  Future<void> _stopCamera() async {
    if (_usesTestPreview || !_supportsCamera) return;

    if (!_controller.value.isRunning && !_controller.value.isStarting) {
      return;
    }

    try {
      await _controller.stop();
    } on Object {
      // A câmera pode já ter sido interrompida.
    }
  }

  void _handleCapture(BarcodeCapture capture) {
    if (_hasRead || !widget.isActive || !_cameraEnabled) return;

    // A câmera identifica o código continuamente, mas a confirmação é manual.
    // Isso evita encerrar a câmera antes de o usuário alinhar e pressionar Capturar.
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value == null || value.isEmpty) continue;
      final candidate = QrScanResult(
        value: value,
        format: barcodeFormatLabel(barcode.format),
      );
      if (_pendingCameraResult?.value == candidate.value &&
          _pendingCameraResult?.format == candidate.format) {
        return;
      }
      setState(() {
        _pendingCameraResult = candidate;
        _errorMessage = null;
      });
      _provideDetectionFeedback();
      return;
    }
  }

  void _captureDetectedCode() {
    final candidate = _pendingCameraResult;
    if (candidate == null || !_cameraEnabled || _hasRead) return;
    _acceptResult(candidate);
  }

  Future<void> _setZoomScale(double value) async {
    try {
      await _controller.setZoomScale(value);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O controle de zoom não está disponível nesta câmera.'),
        ),
      );
    }
  }

  void _provideDetectionFeedback() {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    unawaited(HapticFeedback.mediumImpact().catchError((_) {}));
  }

  Future<void> _pickImageAndScan() async {
    if (!mounted || !widget.isActive || _hasRead || _isStarting) return;

    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (!mounted || image == null || !widget.isActive) return;
      if (await image.length() > maxQrImageBytes) {
        if (mounted) {
          setState(() => _errorMessage = 'A imagem excede o limite de 20 MB.');
        }
        return;
      }

      await _processFileBytes(
        image.name,
        await image.readAsBytes(),
        path: kIsWeb ? null : image.path,
      );
    } on Object {
      if (!mounted) return;
      setState(() {
        _isStarting = false;
        _errorMessage = 'Não foi possível abrir a galeria de imagens.';
      });
    }
  }

  Future<void> _pickPdfAndScan() async {
    if (!mounted || !widget.isActive || _hasRead || _isStarting) return;

    try {
      final selection = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (!mounted || selection.isEmpty || !widget.isActive) return;

      final file = selection.single;
      final fileSize = await file.length();
      if (fileSize != null && fileSize > maxQrPdfBytes) {
        setState(() => _errorMessage = 'O PDF excede o limite de 100 MB.');
        return;
      }
      await _processFileBytes(
        file.name,
        await file.readAsBytes(),
        path: file.path,
      );
    } on Object {
      if (!mounted) return;
      setState(() {
        _isStarting = false;
        _errorMessage = 'Não foi possível abrir o arquivo PDF selecionado.';
      });
    }
  }

  Future<void> _processFileBytes(
    String name,
    Uint8List bytes, {
    String? path,
  }) async {
    if (!mounted || !widget.isActive) return;
    if (bytes.isEmpty) {
      setState(() => _errorMessage = 'O arquivo selecionado está vazio.');
      return;
    }

    final isPdf = name.toLowerCase().endsWith('.pdf');
    if (!isPdf && bytes.length > maxQrImageBytes) {
      setState(() {
        _isStarting = false;
        _errorMessage = 'A imagem excede o limite de 20 MB.';
      });
      return;
    }

    if (!isPdf) {
      setState(() {
        _errorMessage = null;
        _isStarting = true;
      });

      if (!kIsWeb && _supportsCamera && path != null) {
        try {
          final capture = await _controller.analyzeImage(path);
          if (!mounted || !widget.isActive) return;
          if (capture == null ||
              capture.barcodes.every(
                (item) => item.rawValue == null || item.rawValue!.isEmpty,
              )) {
            setState(() {
              _isStarting = false;
              _errorMessage = 'Não encontramos um QR Code ou código de barras nessa imagem. Tente outra imagem mais nítida.';
            });
            return;
          }
          setState(() => _isStarting = false);
          _acceptCapture(capture, fromImage: true);
        } on Object {
          if (!mounted) return;
          setState(() {
            _isStarting = false;
            _errorMessage =
                'Não foi possível ler essa imagem. Tente outro arquivo.';
          });
        }
      } else {
        await _scanQrFromImageBytes(bytes);
      }
      return;
    }

    if (!kIsWeb) {
      setState(() {
        _errorMessage =
            'A leitura de QR Code em PDF está disponível na versão Web.';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
      _isStarting = true;
    });

    try {
      final results = await decodeQrFromPdfBytes(bytes);
      if (!mounted || !widget.isActive) return;

      setState(() => _isStarting = false);
      if (results.isEmpty) {
        setState(() {
          _errorMessage = 'Nenhum QR Code legível foi encontrado nas páginas do PDF. Tente um arquivo mais nítido.';
        });
        return;
      }

      setState(() {
        _pdfResults = results;
        _pdfFileName = name;
      });
      _acceptResult(
        QrScanResult(value: results.first.value, format: 'QR Code'),
        fromImage: true,
      );
      setState(() => _pdfResults = results);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${results.length} QR Code(s) encontrado(s) no PDF.'),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _isStarting = false;
        _errorMessage = error is UnsupportedError
            ? error.message
            : isOfflineError(error)
            ? 'Conecte-se à internet para ler o seu primeiro PDF. Depois funciona sem conexão.'
            : 'Não foi possível ler o PDF. Use um arquivo não protegido por senha, com até 100 páginas e 100 MB.';
      });
    }
  }

  Future<void> _handleDroppedFiles(DropDoneDetails details) async {
    if (!mounted || !widget.isActive || _hasRead || _isStarting) return;

    final files = details.files.where((file) {
      final type = file.mimeType?.toLowerCase() ?? '';
      final name = file.name.toLowerCase();
      return type.startsWith('image/') ||
          name.endsWith('.png') ||
          name.endsWith('.jpg') ||
          name.endsWith('.jpeg') ||
          name.endsWith('.webp') ||
          name.endsWith('.bmp') ||
          name.endsWith('.gif') ||
          (kIsWeb && name.endsWith('.pdf'));
    });
    final selectedFile = files.isEmpty ? null : files.first;

    setState(() => _isDraggingImage = false);
    if (selectedFile == null) {
      setState(() {
        _errorMessage = kIsWeb
            ? 'Envie uma imagem ou PDF.'
            : 'Envie uma imagem (PNG, JPG ou WebP).';
      });
      return;
    }

    try {
      final isPdf = selectedFile.name.toLowerCase().endsWith('.pdf');
      final maxBytes = isPdf ? maxQrPdfBytes : maxQrImageBytes;
      if (await selectedFile.length() > maxBytes) {
        setState(() {
          _errorMessage = isPdf
              ? 'O PDF excede o limite de 100 MB.'
              : 'A imagem excede o limite de 20 MB.';
        });
        return;
      }
      await _processFileBytes(
        selectedFile.name,
        await selectedFile.readAsBytes(),
      );
    } on Object {
      if (!mounted) return;
      setState(() {
        _isStarting = false;
        _errorMessage = 'Não foi possível processar esse arquivo.';
      });
    }
  }

  void _acceptCapture(BarcodeCapture capture, {bool fromImage = false}) {
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value == null || value.isEmpty) continue;
      _acceptResult(
        QrScanResult(value: value, format: barcodeFormatLabel(barcode.format)),
        fromImage: fromImage,
      );
      return;
    }
  }

  Future<void> _scanQrFromImageBytes(Uint8List bytes) async {
    if (!mounted || !widget.isActive) return;

    try {
      final value = decodeQrFromImageBytes(bytes);
      if (!mounted || !widget.isActive) return;
      setState(() => _isStarting = false);
      _acceptResult(
        QrScanResult(value: value, format: 'QR Code'),
        fromImage: true,
      );
    } on Object {
      if (!mounted) return;
      setState(() {
        _isStarting = false;
        _errorMessage = 'Não encontramos um QR Code legível nessa imagem. Tente uma imagem mais nítida, sem cortes e com bom contraste.';
      });
    }
  }

  void _acceptResult(QrScanResult result, {bool fromImage = false}) {
    if (_hasRead || !widget.isActive || result.value.isEmpty) return;

    // O preview simulado continua compatível com os testes existentes.
    if (!_usesTestPreview && !_cameraEnabled && !fromImage) return;

    _hasRead = true;
    _startAttempt++;

    setState(() {
      _result = result;
      _errorMessage = null;
      _isStarting = false;
      _cameraEnabled = false;
      _isSavingResult = false;
      _resultSaved = false;
    });

    // Interrompe a câmera assim que o código é reconhecido.
    unawaited(_stopCamera());
  }

  Future<void> _downloadPdfResults() async {
    if (_pdfResults.isEmpty) return;
    final buffer = StringBuffer()
      ..writeln('QR Ops - Resultados extraídos do PDF')
      ..writeln('Arquivo: ${_pdfFileName ?? 'documento.pdf'}')
      ..writeln('Total de QR Codes: ${_pdfResults.length}')
      ..writeln();
    for (var index = 0; index < _pdfResults.length; index++) {
      final item = _pdfResults[index];
      buffer
        ..writeln('QR Code ${index + 1}')
        ..writeln('Página: ${item.pageNumber} de ${item.totalPages}')
        ..writeln('Conteúdo:')
        ..writeln(item.value)
        ..writeln('-' * 48)
        ..writeln();
    }

    try {
      await saveUserFile(
        name: 'qr-ops-resultados-pdf',
        bytes: Uint8List.fromList(utf8.encode(buffer.toString())),
        extension: 'txt',
        mimeType: 'text/plain',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Arquivo TXT preparado para salvar.')),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível exportar o TXT.')),
        );
      }
    }
  }

  Future<void> _saveResult() async {
    final result = _result;
    final repository = widget.repository;
    if (result == null ||
        repository == null ||
        _isSavingResult ||
        _resultSaved) {
      return;
    }

    setState(() => _isSavingResult = true);
    try {
      await repository.insert(
        QrRecord.read(
          content: result.value,
          symbology: symbologyFromLabel(result.format),
          contentType: const QrContentInterpreter()
              .interpret(result.value)
              .kind
              .name,
        ),
      );

      if (!mounted) return;
      setState(() {
        _isSavingResult = false;
        _resultSaved = true;
      });
      widget.onRecordRead?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Leitura salva no histórico.')),
      );
    } on Object {
      if (!mounted) return;
      setState(() => _isSavingResult = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível salvar a leitura no histórico.'),
        ),
      );
    }
  }

  void _setError(String message) {
    if (!mounted) return;

    _startAttempt++;

    setState(() {
      _errorMessage = message;
      _isStarting = false;
      _cameraEnabled = false;
    });

    unawaited(_stopCamera());
  }

  String _messageForScannerError(MobileScannerException error) {
    return switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied =>
        'A permissão da câmera foi negada. Autorize o acesso '
            'nas configurações do aplicativo ou navegador e tente novamente.',
      MobileScannerErrorCode.unsupported =>
        'Nenhuma câmera compatível foi encontrada. '
            'Conecte ou habilite uma câmera e tente novamente.',
      _ => _messageForStartError(error),
    };
  }

  String _messageForStartError(Object error) {
    final message = error.toString().toLowerCase();

    if (message.contains('permission') ||
        message.contains('notallowederror') ||
        message.contains('denied')) {
      return 'O acesso à câmera foi negado. Permita o uso '
          'da câmera nas configurações do navegador ou aplicativo.';
    }

    if (message.contains('notfounderror') ||
        message.contains('no camera') ||
        message.contains('camera not found')) {
      return 'Nenhuma câmera foi encontrada. Conecte uma webcam '
          'ou habilite a câmera do dispositivo.';
    }

    if (message.contains('notreadableerror') ||
        message.contains('could not start video source') ||
        message.contains('in use')) {
      return 'A câmera está indisponível ou sendo usada por outro '
          'aplicativo. Feche os outros aplicativos que utilizam a câmera.';
    }

    return 'Não foi possível iniciar a câmera. Verifique as permissões '
        'e se outro aplicativo está utilizando a câmera.';
  }

  Future<void> _copyResult() async {
    final result = _result;
    if (result == null) return;

    await Clipboard.setData(ClipboardData(text: result.value));

    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Conte\u00FAdo copiado.')));
  }

  Future<void> _confirmOpenResultAction(Uri uri) async {
    const allowedSchemes = {
      'http',
      'https',
      'tel',
      'mailto',
      'sms',
      'whatsapp',
    };
    if (!allowedSchemes.contains(uri.scheme.toLowerCase())) return;

    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirmar ação externa'),
        content: Text(
          'O QR Code contém uma ação do tipo ${uri.scheme.toUpperCase()}. '
          'Deseja abrir um aplicativo compatível? Nenhuma mensagem será enviada pelo QR Ops.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (approved == true && mounted) await _openResultUrl(uri);
  }

  Future<void> _openResultUrl(Uri uri) async {
    try {
      final openUrl =
          widget.urlLauncher ??
          (value) => launcher.launchUrl(
            value,
            mode: launcher.LaunchMode.externalApplication,
          );
      final opened = await openUrl(uri);
      if (!opened) throw StateError('O navegador não confirmou a abertura.');
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir este link no navegador.'),
        ),
      );
    }
  }

  Future<void> _switchCamera() async {
    if (!_cameraEnabled || _usesTestPreview) return;

    try {
      await _controller.switchCamera();
    } on Object catch (error) {
      if (mounted) {
        _setError(_messageForStartError(error));
      }
    }
  }

  Future<void> _toggleTorch() async {
    if (!_cameraEnabled || _usesTestPreview) return;

    try {
      await _controller.toggleTorch();
    } on Object catch (error) {
      if (mounted) {
        _setError(_messageForStartError(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Ler código', style: textTheme.headlineMedium),

                if (widget.repository != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const ValueKey('qr-open-batch-scan'),
                      onPressed: () async {
                        final navigator = Navigator.of(context);
                        _startAttempt++;
                        await _stopCamera();
                        if (!mounted) return;
                        setState(() {
                          _cameraEnabled = false;
                          _isStarting = false;
                        });
                        await navigator.push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => QrBatchScanPage(
                              repository: widget.repository!,
                              onRecordsSaved: widget.onRecordRead ?? () {},
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.playlist_add_check),
                      label: const Text('Leitura em massa'),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _buildSecurityHint(textTheme),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isIdle) ...[
                          _buildCameraActions(),
                          const SizedBox(height: 12),
                        ],
                        _buildDropZone(),
                        const SizedBox(height: 12),
                        _buildPreview(),
                        if (_isStarting) ...[
                          const SizedBox(height: 12),
                          const Center(
                            child: CircularProgressIndicator(
                              semanticsLabel: 'Iniciando a câmera',
                            ),
                          ),
                        ],
                        if (_errorMessage case final message?) ...[
                          const SizedBox(height: 12),
                          _MessageCard(
                            key: const ValueKey('qr-scan-error'),
                            icon: Icons.error_outline_rounded,
                            message: message,
                            isError: true,
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            key: const ValueKey('qr-scan-retry'),
                            onPressed: _startScanning,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Tentar novamente'),
                          ),
                        ] else if (_result case final result?) ...[
                          const SizedBox(height: 12),
                          _ResultCard(
                            result: result,
                            onCopy: _copyResult,
                            onOpenUrl: _confirmOpenResultAction,
                            onSave: widget.repository == null
                                ? null
                                : _saveResult,
                            isSaving: _isSavingResult,
                            isSaved: _resultSaved,
                          ),
                          if (_pdfResults.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Card(
                              key: const ValueKey('qr-pdf-extraction-results'),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'QR Codes extraídos do PDF',
                                      style: textTheme.titleMedium,
                                    ),
                                    if (_pdfFileName != null)
                                      Text(
                                        _pdfFileName!,
                                        style: textTheme.bodySmall,
                                      ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${_pdfResults.length} código(s) encontrado(s)',
                                    ),
                                    const SizedBox(height: 8),
                                    for (
                                      var index = 0;
                                      index < _pdfResults.length;
                                      index++
                                    ) ...[
                                      const Divider(),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          CircleAvatar(
                                            radius: 16,
                                            child: Text('${index + 1}'),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                if (_pdfResults[index]
                                                    .imageBase64
                                                    .isNotEmpty)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          bottom: 8,
                                                        ),
                                                    child: Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Image.memory(
                                                        base64Decode(
                                                          _pdfResults[index]
                                                              .imageBase64,
                                                        ),
                                                        height: 112,
                                                        fit: BoxFit.contain,
                                                        errorBuilder:
                                                            (
                                                              _,
                                                              _,
                                                              _,
                                                            ) => const Icon(
                                                              Icons.qr_code_2,
                                                              size: 72,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                Text(
                                                  'QR Code ${index + 1} · Página ${_pdfResults[index].pageNumber}',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelLarge,
                                                ),
                                                const SizedBox(height: 4),
                                                SelectableText(
                                                  _maskedQrDisplayValue(
                                                    _pdfResults[index].value,
                                                  ),
                                                  key: ValueKey(
                                                    'qr-pdf-result-$index',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            tooltip:
                                                _hasMaskedQrContent(
                                                  _pdfResults[index].value,
                                                )
                                                ? 'Copiar conteúdo completo'
                                                : 'Copiar conteúdo',
                                            onPressed: () => Clipboard.setData(
                                              ClipboardData(
                                                text: _pdfResults[index].value,
                                              ),
                                            ),
                                            icon: const Icon(Icons.copy),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      key: const ValueKey(
                                        'qr-pdf-download-txt',
                                      ),
                                      onPressed: _downloadPdfResults,
                                      icon: const Icon(Icons.download_outlined),
                                      label: const Text(
                                        'Baixar resultados em TXT',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            key: const ValueKey('qr-scan-again'),
                            onPressed: _returnToScanHome,
                            icon: const Icon(Icons.qr_code_scanner_rounded),
                            label: const Text('Ler novamente'),
                          ),
                        ] else if (!_isIdle) ...[
                          const SizedBox(height: 12),
                          const _MessageCard(
                            icon: Icons.center_focus_strong_rounded,
                            message: 'Posicione o código na área da câmera para fazer a leitura.',
                          ),
                          const SizedBox(height: 8),
                          _buildCameraActions(),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Waiting for the user to choose between the camera and a file.
  bool get _isIdle =>
      !_cameraEnabled &&
      !_isStarting &&
      _result == null &&
      _errorMessage == null;

  Widget _buildSecurityHint(TextTheme textTheme) {
    if (!kIsWeb) return const SizedBox.shrink();

    return Text(
      'Envie uma imagem ou PDF, ou permita o acesso à câmera para fazer a leitura.',
      key: const ValueKey('qr-scan-web-permission-hint'),
      style: textTheme.bodySmall,
    );
  }

  Widget _buildDropZone() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final enabled = !_isStarting && !_hasRead;

    Widget uploadArea = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('qr-scan-pick-image'),
              onPressed: enabled ? _pickImageAndScan : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Imagem'),
            ),
            if (kIsWeb)
              OutlinedButton.icon(
                key: const ValueKey('qr-scan-pick-pdf'),
                onPressed: enabled ? _pickPdfAndScan : null,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('PDF'),
              ),
          ],
        ),
        if (_supportsFileDrop) ...[
          const SizedBox(height: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: _isDraggingImage
                  ? colorScheme.primaryContainer
                  : colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isDraggingImage
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
                width: _isDraggingImage ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _isDraggingImage
                      ? Icons.file_download_done_outlined
                      : Icons.upload_file_outlined,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _isDraggingImage
                        ? 'Solte o arquivo para iniciar'
                        : 'Ou arraste uma imagem ou PDF aqui',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    if (_supportsFileDrop) {
      uploadArea = DropTarget(
        enable: widget.isActive && enabled,
        onDragEntered: (_) {
          if (mounted) setState(() => _isDraggingImage = true);
        },
        onDragExited: (_) {
          if (mounted) setState(() => _isDraggingImage = false);
        },
        onDragDone: _handleDroppedFiles,
        child: uploadArea,
      );
    }

    return uploadArea;
  }

  Widget _buildPreview() {
    final builder = widget.previewBuilder;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        // An idle camera is only a black box, so it stays small.
        height: _isIdle && builder == null && _supportsCamera ? 120 : 300,
        child: _result != null
            ? const ColoredBox(
                color: Colors.black,
                child: Center(
                  child: Icon(
                    Icons.check_circle_outline_rounded,
                    color: Colors.white,
                    size: 56,
                  ),
                ),
              )
            : builder != null
            ? builder(context, _acceptResult, _setError)
            : !_supportsCamera
            ? const _MessageCard(
                key: ValueKey('qr-scan-platform-limit'),
                icon: Icons.info_outline_rounded,
                message: 'A leitura pela câmera não está disponível nesta versão do Windows. Use o QR Ops no navegador ou em um dispositivo compatível.',
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _controller,
                    onDetect: _handleCapture,
                    onDetectError: (error, _) {
                      _setError(_messageForStartError(error));
                    },
                    errorBuilder: _buildScannerError,
                  ),
                  if (_isIdle)
                    const ColoredBox(
                      color: Colors.black,
                      child: Center(
                        child: Icon(
                          Icons.videocam_off_outlined,
                          color: Colors.white70,
                          size: 36,
                        ),
                      ),
                    ),
                  if (_cameraEnabled)
                    IgnorePointer(
                      child: Center(
                        child: SizedBox(
                          width: 240,
                          height: 240,
                          child: CustomPaint(
                            painter: _ScanReticlePainter(
                              isDetected: _pendingCameraResult != null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_cameraEnabled && _supportsZoom)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: QrScannerZoomControl(
                        valueListenable: _controller,
                        onChanged: (value) => unawaited(_setZoomScale(value)),
                      ),
                    ),
                  if (_cameraEnabled)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.68),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                _pendingCameraResult == null
                                    ? 'Enquadre o código na área marcada'
                                    : 'Código identificado. Toque em Capturar.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildScannerError(
    BuildContext context,
    MobileScannerException error,
  ) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _MessageCard(
            icon: Icons.videocam_off_outlined,
            message: _messageForScannerError(error),
            isError: true,
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _startScanning,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraActions() {
    if (!_usesTestPreview && !_supportsCamera) {
      return const SizedBox.shrink();
    }

    return ValueListenableBuilder<MobileScannerState>(
      valueListenable: _controller,
      builder: (context, state, _) {
        final cameraCount = state.availableCameras ?? 0;
        final canUseTorch = state.torchState != TorchState.unavailable;

        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_isStarting)
              OutlinedButton.icon(
                key: const ValueKey('qr-scan-cancel-start'),
                onPressed: _stopScanning,
                icon: const Icon(Icons.close_rounded),
                label: const Text('Cancelar inicialização'),
              )
            else if (_cameraEnabled)
              FilledButton.icon(
                key: const ValueKey('qr-scan-stop'),
                onPressed: _stopScanning,
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('Parar câmera'),
              )
            else
              FilledButton.icon(
                key: const ValueKey('qr-scan-start'),
                onPressed: _startScanning,
                icon: const Icon(Icons.camera_alt_outlined),
                label: Text(
                  _usesTestPreview ? 'Ativar leitor' : 'Ativar câmera',
                ),
              ),
            if (_cameraEnabled && !_usesTestPreview)
              FilledButton.icon(
                key: const ValueKey('qr-scan-capture'),
                onPressed: _pendingCameraResult == null
                    ? null
                    : _captureDetectedCode,
                icon: const Icon(Icons.camera_alt_rounded),
                label: Text(
                  _pendingCameraResult == null
                      ? 'Enquadre um código'
                      : 'Capturar código',
                ),
              ),
            if (_cameraEnabled && !_usesTestPreview && cameraCount > 1)
              OutlinedButton.icon(
                key: const ValueKey('qr-scan-switch-camera'),
                onPressed: _switchCamera,
                icon: const Icon(Icons.cameraswitch_rounded),
                label: const Text('Frontal / traseira'),
              ),
            if (_cameraEnabled && !_usesTestPreview && canUseTorch)
              OutlinedButton.icon(
                key: const ValueKey('qr-scan-torch'),
                onPressed: _toggleTorch,
                icon: Icon(
                  state.torchState == TorchState.on
                      ? Icons.flashlight_off_rounded
                      : Icons.flashlight_on_rounded,
                ),
                label: Text(
                  state.torchState == TorchState.on
                      ? 'Desligar lanterna'
                      : 'Lanterna',
                ),
              ),
          ],
        );
      },
    );
  }
}

String _maskedQrDisplayValue(String value) {
  if (value.startsWith('WIFI:')) {
    final body = value.substring(5);
    final output = StringBuffer('WIFI:');
    var segmentStart = 0;
    var escaped = false;
    for (var index = 0; index < body.length; index++) {
      final character = body[index];
      if (escaped) {
        escaped = false;
      } else if (character == '\\') {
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
          return '${line.substring(0, separator + 1)}${_maskContactValue(label, line.substring(separator + 1))}';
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
              : '${part.substring(0, separator + 1)}${_maskContactValue(label, part.substring(separator + 1))}',
        );
      }
      segment.clear();
    }

    for (final character in body.split('')) {
      if (escaped) {
        segment.write(character);
        escaped = false;
      } else if (character == '\\') {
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

String _maskContactValue(String label, String value) {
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

bool _hasMaskedQrContent(String value) {
  final kind = const QrContentInterpreter().interpret(value).kind;
  return kind == QrContentKind.wifi || kind == QrContentKind.vcard;
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.onCopy,
    required this.onOpenUrl,
    required this.onSave,
    required this.isSaving,
    required this.isSaved,
  });

  final QrScanResult result;
  final VoidCallback onCopy;
  final ValueChanged<Uri> onOpenUrl;
  final VoidCallback? onSave;
  final bool isSaving;
  final bool isSaved;

  QrContentInterpretation get _interpretation {
    const numericRetailFormats = {'EAN-8', 'EAN-13', 'UPC-A', 'UPC-E'};
    if (numericRetailFormats.contains(result.format)) {
      return QrContentInterpretation(
        kind: QrContentKind.text,
        rawValue: result.value,
      );
    }
    return const QrContentInterpreter().interpret(result.value);
  }

  String get _kindLabel => switch (_interpretation.kind) {
    QrContentKind.url => 'Link',
    QrContentKind.phone => 'Telefone',
    QrContentKind.email => 'E-mail',
    QrContentKind.whatsapp => 'WhatsApp',
    QrContentKind.wifi => 'Rede Wi-Fi',
    QrContentKind.vcard => 'Contato (vCard)',
    QrContentKind.sms => 'SMS legado',
    QrContentKind.text => 'Texto',
  };

  String? get _actionLabel => switch (_interpretation.kind) {
    QrContentKind.url => 'Abrir link',
    QrContentKind.phone => 'Abrir discador',
    QrContentKind.email => 'Preparar e-mail',
    QrContentKind.whatsapp => 'Abrir WhatsApp',
    QrContentKind.sms => 'Abrir aplicativo de SMS',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final interpretation = _interpretation;
    final uri = interpretation.uri;
    return Card(
      key: const ValueKey('qr-scan-result'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Formato: ${result.format}',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            Text('Tipo identificado: $_kindLabel'),
            const SizedBox(height: 8),
            if (interpretation.kind == QrContentKind.wifi) ...[
              for (final entry in interpretation.fields.entries)
                if (entry.key != 'P' && entry.key != 'H')
                  Text(
                    '${switch (entry.key) {
                      'S' => 'Rede',
                      'T' => 'Segurança',
                      _ => entry.key,
                    }}: ${entry.value}',
                  ),
              if (interpretation.fields.containsKey('P'))
                const Text(
                  'A senha está presente no código. Copie o conteúdo apenas se necessário.',
                ),
            ],
            if (interpretation.kind == QrContentKind.vcard)
              for (final entry in interpretation.fields.entries)
                Text(
                  '${entry.key}: ${_maskContactValue(entry.key, entry.value)}',
                ),
            SelectableText(
              _maskedQrDisplayValue(result.value),
              key: const ValueKey('qr-scan-result-value'),
              onTap: uri == null ? null : () => onOpenUrl(uri),
              style: uri == null
                  ? null
                  : TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      decoration: TextDecoration.underline,
                    ),
            ),
            if (_actionLabel != null && uri != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('qr-scan-context-action'),
                onPressed: () => onOpenUrl(uri),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(_actionLabel!),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onSave != null)
                  FilledButton.icon(
                    key: const ValueKey('qr-scan-save'),
                    onPressed: isSaving || isSaved ? null : onSave,
                    icon: Icon(
                      isSaved
                          ? Icons.check_circle_outline
                          : Icons.save_outlined,
                    ),
                    label: Text(
                      isSaving
                          ? 'Salvando...'
                          : isSaved
                          ? 'Salvo no histórico'
                          : 'Salvar no histórico',
                    ),
                  ),
                TextButton.icon(
                  key: const ValueKey('qr-scan-copy'),
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy_rounded),
                  label: Text(
                    _hasMaskedQrContent(result.value)
                        ? 'Copiar conteúdo completo'
                        : 'Copiar',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanReticlePainter extends CustomPainter {
  const _ScanReticlePainter({required this.isDetected});

  final bool isDetected;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide * 0.78;
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );
    final border = Paint()
      ..color = isDetected ? Colors.greenAccent : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      border,
    );

    final line = Paint()
      ..color = isDetected ? Colors.greenAccent : Colors.redAccent
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(rect.left + 12, rect.center.dy),
      Offset(rect.right - 12, rect.center.dy),
      line,
    );

    final corners = Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const length = 26.0;
    for (final corner in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      final dx = corner == rect.topLeft || corner == rect.bottomLeft
          ? length
          : -length;
      final dy = corner == rect.topLeft || corner == rect.topRight
          ? length
          : -length;
      canvas
        ..drawLine(corner, corner.translate(dx, 0), corners)
        ..drawLine(corner, corner.translate(0, dy), corners);
    }
  }

  @override
  bool shouldRepaint(covariant _ScanReticlePainter oldDelegate) =>
      oldDelegate.isDetected != isDetected;
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    super.key,
    required this.icon,
    required this.message,
    this.isError = false,
  });

  final IconData icon;
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? Theme.of(context).colorScheme.error : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: TextStyle(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
