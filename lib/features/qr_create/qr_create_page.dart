import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:qr/qr.dart' as qr;

import '../../domain/qr_ops_plan.dart';
import '../shared/content_type_look.dart';
import '../shared/save_celebration.dart';
import 'qr_batch_create_page.dart';
import 'qr_code_download.dart';
import 'qr_code_preview.dart';
import 'qr_png_exporter.dart';
import 'qr_pdf_exporter.dart';
import 'qr_creation_service.dart';
import 'qr_style_editor.dart';
import 'qr_visual_config.dart';

typedef QrPngDownloadHandler = Future<void> Function(
  Uint8List bytes, {
  required String filename,
});
typedef QrPngExportHandler = Future<Uint8List> Function(qr.QrImage image);

/// Asks for a style chosen elsewhere; each instance is applied once.
class QrStyleRequest {
  QrStyleRequest(this.model);

  final QrVisualModel model;
}

class QrCreatePage extends StatefulWidget {
  const QrCreatePage({
    super.key,
    required this.service,
    required this.onRecordCreated,
    this.downloadHandler,
    this.pngExportHandler,
    this.initialContent,
    this.initialContentType = 'text',
    this.initialName = '',
    this.initialDescription = '',
    this.initialStyle = const QrVisualStyle(),
    this.capabilities = QrOpsPlans.free,
    this.styleRequest,
  });

  final QrCreationService service;
  final VoidCallback onRecordCreated;
  final QrPngDownloadHandler? downloadHandler;
  final QrPngExportHandler? pngExportHandler;
  final String? initialContent;
  final String initialContentType;
  final String initialName;
  final String initialDescription;

  /// Used with [initialContent]; new QR Codes start with the last saved look.
  final QrVisualStyle initialStyle;
  final QrOpsPlanCapabilities capabilities;
  final QrStyleRequest? styleRequest;

  @override
  State<QrCreatePage> createState() => _QrCreatePageState();
}

class _QrCreatePageState extends State<QrCreatePage> {
  static const _visibleTypes = <QrContentType>[
    QrContentType.text,
    QrContentType.url,
    QrContentType.image,
    QrContentType.pdf,
    QrContentType.phone,
    QrContentType.email,
    QrContentType.wifi,
    QrContentType.whatsapp,
  ];

  static const _hints = <QrContentType, String>{
    QrContentType.text: 'Recado, frase ou aviso',
    QrContentType.url: 'Abre uma página',
    QrContentType.image: 'Link de uma foto',
    QrContentType.pdf: 'Link de um arquivo',
    QrContentType.phone: 'Liga para você',
    QrContentType.email: 'Escreve para você',
    QrContentType.wifi: 'Conecta sem digitar',
    QrContentType.whatsapp: 'Abre a conversa',
  };

  late final TextEditingController _valueController;
  late final TextEditingController _secondaryController;
  late final TextEditingController _tertiaryController;
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  final TextEditingController _phraseController = TextEditingController();

  late final Map<QrContentType, List<String>> _fieldsByType = {
    for (final type in QrContentType.values) type: ['', '', ''],
  };

  QrContentType _type = QrContentType.text;
  String _security = 'WPA';
  bool _hiddenNetwork = false;
  QrVisualStyle _style = const QrVisualStyle();

  /// Style asked for from another screen, shown while choosing the content.
  QrVisualModel? _requestedModel;
  String _foregroundHexInput = '#000000';
  String _backgroundHexInput = '#FFFFFF';
  int _pngResolution = 1024;
  Uint8List? _customLogoBytes;
  double _logoFraction = 0.12;
  bool _logoLoading = false;
  static const _savedLogoKey = 'qr_ops_custom_logo_base64_v1';
  static const _savedVisualConfigKey = 'qr_ops_visual_config_v1';

  /// The user's code, or null while the content is not valid yet.
  qr.QrImage? _preview;
  String _encodedValue = '';
  final _validationKey = GlobalKey();
  String? _validationMessage;
  String? _saveError;
  String? _downloadError;

  bool _typeSelected = false;
  bool _saving = false;
  int _savedCount = 0;
  bool _downloading = false;
  bool _customizationOpen = false;
  bool _initialContentLoadedAsText = false;

  @override
  void initState() {
    super.initState();
    _valueController = TextEditingController();
    _secondaryController = TextEditingController();
    _tertiaryController = TextEditingController();
    _nameController = TextEditingController();
    _descriptionController = TextEditingController();
    final initialContent = widget.initialContent;
    if (initialContent != null) {
      const editableTypes = {
        QrContentType.text,
        QrContentType.url,
        QrContentType.image,
        QrContentType.pdf,
      };
      final requestedType = QrContentType.values
          .where((type) => type.name == widget.initialContentType)
          .firstOrNull;
      _type = requestedType != null && editableTypes.contains(requestedType)
          ? requestedType
          : QrContentType.text;
      _initialContentLoadedAsText =
          _type == QrContentType.text &&
          widget.initialContentType != QrContentType.text.name;
      _typeSelected = true;
      _valueController.text = initialContent;
      _nameController.text = widget.initialName;
      _descriptionController.text = widget.initialDescription;
      final style = widget.initialStyle;
      _setStyle(
        widget.capabilities.visualFrames.contains(style.frame.name)
            ? style
            : style.copyWith(frame: QrFrameStyle.none),
      );
    } else if (widget.styleRequest case final request?) {
      _requestedModel = request.model;
      _setStyle(request.model.style);
    } else {
      _loadSavedVisualConfig();
    }
    _updatePreview();
    _loadSavedLogo();
  }

  @override
  void didUpdateWidget(covariant QrCreatePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final request = widget.styleRequest;
    if (request != null && !identical(request, oldWidget.styleRequest)) {
      _applyRequest(request);
    }
  }

  void _applyRequest(QrStyleRequest request) {
    _requestedModel = request.model;
    _applyModel(request.model);
  }

  /// Keeps the fields that mirror the style in step with it.
  void _setStyle(QrVisualStyle style) {
    _style = style;
    _foregroundHexInput = _hexColor(style.foreground);
    _backgroundHexInput = _hexColor(style.background);
    if (_phraseController.text != style.callToAction) {
      _phraseController.text = style.callToAction;
    }
  }

  Future<void> _loadSavedVisualConfig() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(_savedVisualConfigKey);
      if (!mounted || encoded == null) return;
      final config = jsonDecode(encoded);
      if (config is! Map<String, dynamic>) return;
      final style = QrVisualStyle.decode(config['style'] as String? ?? '');
      final resolution = config['resolution'];
      final logoFraction = config['logoFraction'];
      final colorsAllowed =
          widget.capabilities.customVisualColors ||
          QrVisualLibrary.palettes.any(
            (palette) =>
                widget.capabilities.visualPaletteIds.contains(palette.id) &&
                palette.foreground == style.foreground &&
                palette.background == style.background,
          );
      setState(() {
        if (colorsAllowed &&
            _requestedModel == null &&
            widget.capabilities.visualFrames.contains(style.frame.name)) {
          _setStyle(style);
        }
        if (resolution is int &&
            widget.capabilities.pngResolutions.contains(resolution)) {
          _pngResolution = resolution;
        }
        if (logoFraction is num &&
            logoFraction >= 0.08 &&
            logoFraction <= 0.2) {
          _logoFraction = logoFraction.toDouble();
        }
      });
    } on Object {
      // Configuração antiga ou inválida não deve impedir a criação.
    }
  }

  Future<void> _persistVisualConfig() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        _savedVisualConfigKey,
        jsonEncode({
          'style': _style.encode(),
          'resolution': _pngResolution,
          'logoFraction': _logoFraction,
        }),
      );
    } on Object {
      // A falha ao persistir preferências visuais não bloqueia o salvamento.
    }
  }

  Future<void> _loadSavedLogo() async {
    if (!widget.capabilities.customLogo) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(_savedLogoKey);
      if (!mounted || encoded == null) return;
      final bytes = base64Decode(encoded);
      if (_isSupportedImage(bytes)) setState(() => _customLogoBytes = bytes);
    } on Object {
      // A corrupt or unavailable preference must not prevent QR creation.
    }
  }

  bool _isSupportedImage(Uint8List bytes) {
    final png =
        bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A;
    final jpeg =
        bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF;
    final webp =
        bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50;
    return png || jpeg || webp;
  }

  Future<void> _pickCustomLogo() async {
    if (_logoLoading || !widget.capabilities.customLogo) return;
    setState(() => _logoLoading = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 1024 * 1024 || !_isSupportedImage(bytes)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Use uma imagem PNG, JPEG ou WebP de até 1 MB.'),
            ),
          );
        }
        return;
      }
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_savedLogoKey, base64Encode(bytes));
      if (mounted) setState(() => _customLogoBytes = bytes);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível carregar a imagem.')),
        );
      }
    } finally {
      if (mounted) setState(() => _logoLoading = false);
    }
  }

  Future<void> _restoreDefaultLogo() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_savedLogoKey);
      if (mounted) setState(() => _customLogoBytes = null);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível remover a logo.')),
        );
      }
    }
  }

  @override
  void dispose() {
    _valueController.dispose();
    _secondaryController.dispose();
    _tertiaryController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _phraseController.dispose();
    super.dispose();
  }

  QrContentDraft get _draft => QrContentDraft(
    type: _type,
    value: _valueController.text,
    secondary: _secondaryController.text,
    tertiary: _tertiaryController.text,
    wifiSecurity: _security,
    hiddenNetwork: _hiddenNetwork,
  );

  String _messageFor(QrContentProblem problem) => switch (problem) {
    QrContentProblem.empty => 'Preencha o conteúdo para gerar o QR Code.',
    QrContentProblem.invalid => 'Confira os dados informados para este tipo.',
    QrContentProblem.urlSchemeRequired =>
      'A URL precisa começar com http:// ou https://.',
    QrContentProblem.malformedUrl =>
      'A URL está malformada ou contém caracteres inválidos.',
    QrContentProblem.tooLong => 'O conteúdo é longo demais para um QR Code.',
  };

  /// Follows what the user types. Unfinished content is not an error yet: the
  /// message appears when they try to use the code, or when it no longer fits.
  void _updatePreview() {
    try {
      final encoded = widget.service.compose(_draft);
      _preview = widget.service.encode(encoded.value);
      _encodedValue = encoded.value;
      _validationMessage = null;
    } on QrContentException catch (error) {
      _preview = null;
      _validationMessage =
          _validationMessage != null ||
              error.problem == QrContentProblem.tooLong
          ? _messageFor(error.problem)
          : null;
    }
    _saveError = null;
    _downloadError = null;
  }

  /// Explains what is missing when there is no code to save or download.
  bool _requirePreview() {
    if (_preview != null) return true;
    try {
      widget.service.encode(widget.service.compose(_draft).value);
    } on QrContentException catch (error) {
      setState(() => _validationMessage = _messageFor(error.problem));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final message = _validationKey.currentContext;
        if (message != null) {
          Scrollable.ensureVisible(
            message,
            alignment: .8,
            duration: const Duration(milliseconds: 250),
          );
        }
      });
    }
    return false;
  }

  void _changeType(QrContentType type) {
    _fieldsByType[_type] = [
      _valueController.text,
      _secondaryController.text,
      _tertiaryController.text,
    ];

    final fields = _fieldsByType[type]!;

    _valueController.text = fields[0];
    _secondaryController.text = fields[1];
    _tertiaryController.text = fields[2];

    setState(() {
      _type = type;
      _customizationOpen = false;
      _initialContentLoadedAsText = false;
      _validationMessage = null;
      _updatePreview();
    });
  }

  void _applyModel(QrVisualModel model) {
    if (!widget.capabilities.visualModelIds.contains(model.id)) return;
    final current = _style.callToAction;
    final isSuggestion = QrVisualLibrary.models.any(
      (other) => other.callToAction == current,
    );
    setState(() {
      // A phrase the user wrote survives trying other styles.
      _setStyle(
        isSuggestion
            ? model.style
            : model.style.copyWith(callToAction: current),
      );
    });
  }

  String _hexColor(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  Color? _parseHexColor(String value) {
    final normalized = value.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(normalized)) return null;
    return Color(0xFF000000 | int.parse(normalized, radix: 16))
        .withValues(alpha: 1);
  }

  void _applyCustomColors() {
    if (!widget.capabilities.customVisualColors) return;
    final foreground = _parseHexColor(_foregroundHexInput);
    final background = _parseHexColor(_backgroundHexInput);
    if (foreground == null || background == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe as cores no formato #RRGGBB.')),
      );
      return;
    }
    if (contrastRatio(foreground, background) < 4.5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Contraste insuficiente. Use uma combinação com pelo menos 4,5:1.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _setStyle(
        _style.copyWith(foreground: foreground, background: background),
      );
    });
  }

  Future<void> _pickColor({required bool foreground}) async {
    if (!widget.capabilities.customVisualColors) return;
    final initial = foreground ? _style.foreground : _style.background;
    final hsv = HSVColor.fromColor(initial);
    var hue = hsv.hue;
    var saturation = hsv.saturation;
    var value = hsv.value;
    final picked = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) {
          final color = HSVColor.fromAHSV(1, hue, saturation, value).toColor();
          return AlertDialog(
            title: Text(
              foreground ? 'Escolher cor do QR' : 'Escolher cor do fundo',
            ),
            content: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    key: const ValueKey('qr-hue-wheel'),
                    onPanDown: (details) => _updateWheel(
                      details.localPosition,
                      (h, s) => updateDialog(() {
                        hue = h;
                        saturation = s;
                      }),
                    ),
                    onPanUpdate: (details) => _updateWheel(
                      details.localPosition,
                      (h, s) => updateDialog(() {
                        hue = h;
                        saturation = s;
                      }),
                    ),
                    child: CustomPaint(
                      size: const Size(220, 220),
                      painter: _HueWheelPainter(
                        hue: hue,
                        saturation: saturation,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(_hexColor(color))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const SizedBox(width: 74, child: Text('Luminosidade')),
                      Expanded(
                        child: Slider(
                          value: value,
                          min: 0.15,
                          max: 1,
                          onChanged: (next) => updateDialog(() => value = next),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Selecione a tonalidade no círculo e ajuste a luminosidade.',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, color),
                child: const Text('Usar esta cor'),
              ),
            ],
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    if (foreground && contrastRatio(picked, _style.background) < 4.5 ||
        !foreground && contrastRatio(_style.foreground, picked) < 4.5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Essa combinação tem pouco contraste para leitura. Ajuste a outra cor e tente novamente.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _setStyle(
        foreground
            ? _style.copyWith(foreground: picked)
            : _style.copyWith(background: picked),
      );
    });
  }

  void _updateWheel(
    Offset position,
    void Function(double hue, double saturation) update,
  ) {
    const center = 110.0;
    final dx = position.dx - center;
    final dy = position.dy - center;
    final radius = math.sqrt(dx * dx + dy * dy);
    if (radius > 108) return;
    final hue = (math.atan2(dy, dx) * 180 / math.pi + 360) % 360;
    update(hue, (radius / 108).clamp(0.12, 1.0));
  }

  /// Browsers already show their own download notice.
  void _confirmSaved() {
    if (kIsWeb || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Arquivo salvo.')));
  }

  Future<void> _downloadPng() async {
    if (_downloading || !_requirePreview()) return;
    final preview = _preview!;

    setState(() {
      _downloading = true;
      _downloadError = null;
    });

    try {
      final bytes = widget.pngExportHandler != null
          ? await widget.pngExportHandler!(preview)
          : await const QrPngExporter().export(
              preview,
              dimension: _pngResolution,
              style: _style,
              logoBytes: widget.capabilities.customLogo
                  ? _customLogoBytes
                  : null,
              logoFraction: _customLogoBytes == null ? 0.14 : _logoFraction,
            );
      final download = widget.downloadHandler ?? downloadQrCodePng;
      await download(bytes, filename: 'qr-code.png');
      _confirmSaved();
    } on Object {
      if (mounted) {
        setState(() {
          _downloadError = 'Não foi possível baixar o PNG. Tente novamente.';
        });
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _downloadPdf() async {
    if (_downloading || !_requirePreview()) return;
    final preview = _preview!;
    setState(() {
      _downloading = true;
      _downloadError = null;
    });
    try {
      final pngBytes = widget.pngExportHandler != null
          ? await widget.pngExportHandler!(preview)
          : await const QrPngExporter().export(
              preview,
              dimension: widget.capabilities.pngResolutions.last,
              style: _style,
              logoBytes: widget.capabilities.customLogo
                  ? _customLogoBytes
                  : null,
              logoFraction: _customLogoBytes == null ? 0.14 : _logoFraction,
            );
      final pdfBytes = await const QrPdfExporter().export(pngBytes);
      await downloadQrCodePdf(pdfBytes, filename: 'qr-code-a4.pdf');
      _confirmSaved();
    } on Object {
      if (mounted) {
        setState(() {
          _downloadError = 'Não foi possível exportar o PDF. Tente novamente.';
        });
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _showExpandedPreview(qr.QrImage preview) async {
    final screen = MediaQuery.sizeOf(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: screen.width * 0.85,
              maxHeight: screen.height * 0.75,
            ),
            child: AspectRatio(
              aspectRatio: 1,
              child: InteractiveViewer(
                minScale: 0.75,
                maxScale: 2.5,
                child: QrCodePreview(
                  image: preview,
                  size: 420,
                  style: _style,
                  logoBytes: widget.capabilities.customLogo
                      ? _customLogoBytes
                      : null,
                  logoFraction: _customLogoBytes == null ? 0.14 : _logoFraction,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving || !_requirePreview()) return;

    setState(() {
      _saving = true;
      _saveError = null;
      _downloadError = null;
    });

    try {
      final encoded = widget.service.compose(_draft);

      await widget.service.create(
        encoded.value,
        contentType: encoded.type.storageValue,
        name: _nameController.text,
        description: _descriptionController.text,
        visualStyle: _style.encode(),
      );
      await _persistVisualConfig();

      if (!mounted) return;

      widget.onRecordCreated();
      setState(() => _savedCount++);
      unawaited(HapticFeedback.mediumImpact());

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('QR Code salvo na biblioteca local.')),
      );
    } on QrContentException catch (error) {
      if (mounted) {
        setState(() {
          _preview = null;
          _validationMessage = _messageFor(error.problem);
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _saveError = 'Não foi possível salvar na biblioteca local.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    Key? key,
    String? hint,
    TextInputType keyboardType = TextInputType.text,
    bool multiline = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        key: key,
        controller: controller,
        keyboardType: keyboardType,
        minLines: multiline ? 2 : 1,
        maxLines: multiline ? 4 : 1,
        onChanged: (_) => setState(_updatePreview),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          alignLabelWithHint: multiline,
        ),
      ),
    );
  }

  List<Widget> _contentFields() => switch (_type) {
    QrContentType.text => [
      _field(
        controller: _valueController,
        key: const ValueKey('qr-content-field'),
        label: 'Texto',
        hint: 'Digite o conteúdo que será codificado',
        multiline: true,
      ),
    ],
    QrContentType.url || QrContentType.image || QrContentType.pdf => [
      _field(
        controller: _valueController,
        key: const ValueKey('qr-content-field-url'),
        label: _type == QrContentType.image
            ? 'URL pública da imagem'
            : _type == QrContentType.pdf
            ? 'URL pública do PDF'
            : 'Endereço do site',
        hint: _type == QrContentType.image
            ? 'https://exemplo.com/imagem.png'
            : _type == QrContentType.pdf
            ? 'https://exemplo.com/documento.pdf'
            : 'https://exemplo.com.br',
        keyboardType: TextInputType.url,
      ),
      if (_type == QrContentType.image || _type == QrContentType.pdf)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text(
            'O QR Code contém somente o link. O arquivo precisa estar hospedado em um serviço externo com acesso público; o QR Ops não faz upload nem confirma a disponibilidade do arquivo.',
          ),
        ),
    ],
    QrContentType.phone => [
      _field(
        controller: _valueController,
        key: const ValueKey('qr-content-field-phone'),
        label: 'Telefone',
        hint: '+55 11 99999-9999',
        keyboardType: TextInputType.phone,
      ),
    ],
    QrContentType.email => [
      _field(
        controller: _valueController,
        label: 'E-mail',
        hint: 'nome@exemplo.com.br',
        keyboardType: TextInputType.emailAddress,
      ),
      _field(controller: _secondaryController, label: 'Assunto (opcional)'),
      _field(
        controller: _tertiaryController,
        label: 'Mensagem (opcional)',
        multiline: true,
      ),
    ],
    QrContentType.sms => [
      _field(
        controller: _valueController,
        label: 'Telefone',
        hint: '+55 11 99999-9999',
        keyboardType: TextInputType.phone,
      ),
      _field(
        controller: _secondaryController,
        label: 'Mensagem (opcional)',
        multiline: true,
      ),
    ],
    QrContentType.whatsapp => [
      _field(
        controller: _valueController,
        key: const ValueKey('qr-content-field-whatsapp-phone'),
        label: 'Telefone do WhatsApp com código do país',
        hint: '+55 11 99999-9999',
        keyboardType: TextInputType.phone,
      ),
      _field(
        controller: _secondaryController,
        key: const ValueKey('qr-content-field-whatsapp-message'),
        label: 'Mensagem pré-preenchida (opcional)',
        hint: 'Olá! Gostaria de mais informações.',
        multiline: true,
      ),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'Use o telefone em formato internacional, incluindo + e código do país.',
        ),
      ),
    ],
    QrContentType.wifi => [
      _field(
        controller: _valueController,
        label: 'Nome da rede (SSID)',
        hint: 'Nome visível da rede',
      ),
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: DropdownButtonFormField<String>(
          key: const ValueKey('qr-wifi-security'),
          initialValue: _security,
          decoration: const InputDecoration(labelText: 'Segurança da rede'),
          items: const [
            DropdownMenuItem(value: 'WPA', child: Text('WPA / WPA2 / WPA3')),
            DropdownMenuItem(value: 'WEP', child: Text('WEP')),
            DropdownMenuItem(value: 'nopass', child: Text('Sem senha')),
          ],
          onChanged: (value) {
            if (value == null) return;

            setState(() {
              _security = value;
              _updatePreview();
            });
          },
        ),
      ),
      if (_security != 'nopass')
        _field(
          controller: _secondaryController,
          label: 'Senha da rede',
          keyboardType: TextInputType.visiblePassword,
        ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Rede oculta'),
        value: _hiddenNetwork,
        onChanged: (value) {
          setState(() {
            _hiddenNetwork = value ?? false;
            _updatePreview();
          });
        },
      ),
      const Text(
        'A senha fica somente no QR Code e no histórico local '
        'deste dispositivo.',
      ),
    ],
  };

  Widget _chosenStyleCard(QrVisualModel model, TextTheme textTheme) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          QrStyleThumbnail(style: model.style, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Estilo: ${model.name}', style: textTheme.titleMedium),
                const Text('Agora escolha o conteúdo.'),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _typeCard(QrContentType type, TextTheme textTheme) {
    final colors = Theme.of(context).colorScheme;
    final look = ContentTypeLook.of(type.name);
    return Card(
      clipBehavior: Clip.antiAlias,
      color: look.tint(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        key: ValueKey('qr-type-${type.name}'),
        onTap: () {
          _changeType(type);
          setState(() => _typeSelected = true);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ContentTypeBadge(look: look),
              const SizedBox(height: 12),
              Text(
                type.label,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _hints[type]!,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeSelection(TextTheme textTheme) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Criar QR Code', style: textTheme.headlineMedium),
                const SizedBox(height: 4),
                Text(
                  'O que você quer compartilhar?',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (_requestedModel case final model?) ...[
                  const SizedBox(height: 16),
                  _chosenStyleCard(model, textTheme),
                ],
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 560 ? 4 : 2;
                    return Column(
                      children: [
                        for (
                          var start = 0;
                          start < _visibleTypes.length;
                          start += columns
                        )
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = start; i < start + columns; i++)
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          left: i == start ? 0 : 12,
                                        ),
                                        child: _typeCard(
                                          _visibleTypes[i],
                                          textTheme,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 4),
                OutlinedButton.icon(
                  key: const ValueKey('qr-batch-open'),
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => QrBatchCreatePage(
                        service: widget.service,
                        onRecordsCreated: widget.onRecordCreated,
                        capabilities: widget.capabilities,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.library_add_check_outlined),
                  label: const Text('Criar vários de uma vez'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _customColors() {
    final enabled = widget.capabilities.customVisualColors;
    Widget colorButton(String label, Color color, {required bool foreground}) =>
        OutlinedButton.icon(
          key: ValueKey(
            foreground ? 'qr-pick-foreground' : 'qr-pick-background',
          ),
          onPressed: enabled ? () => _pickColor(foreground: foreground) : null,
          icon: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
          ),
          label: Text('$label ${_hexColor(color)}'),
        );
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('Usar as minhas cores'),
      subtitle: enabled ? null : const Text('Disponível no Premium'),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              colorButton('Código', _style.foreground, foreground: true),
              colorButton('Fundo', _style.background, foreground: false),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: ValueKey('qr-foreground-hex-$_foregroundHexInput'),
                initialValue: _foregroundHexInput,
                enabled: enabled,
                decoration: const InputDecoration(
                  labelText: 'Cor do código',
                  hintText: '#123456',
                ),
                onChanged: (value) => _foregroundHexInput = value,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                key: ValueKey('qr-background-hex-$_backgroundHexInput'),
                initialValue: _backgroundHexInput,
                enabled: enabled,
                decoration: const InputDecoration(
                  labelText: 'Fundo',
                  hintText: '#FFFFFF',
                ),
                onChanged: (value) => _backgroundHexInput = value,
              ),
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('qr-apply-custom-colors'),
            onPressed: enabled ? _applyCustomColors : null,
            icon: const Icon(Icons.color_lens_outlined),
            label: const Text('Aplicar cores digitadas'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      child: KeyedSubtree(
        key: ValueKey(_typeSelected),
        child: _typeSelected
            ? _buildEditor(textTheme)
            : _buildTypeSelection(textTheme),
      ),
    );
  }

  Widget _buildEditor(TextTheme textTheme) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight;
          final width = constraints.maxWidth;
          if (width >= 700) {
            final size = math.min(height - 230, 340.0).clamp(120.0, 340.0);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: width >= 900 ? 420 : 320,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 12, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _header(textTheme),
                            _previewPanel(
                              math.min(size, width >= 900 ? 340 : 240),
                            ),
                            const SizedBox(height: 12),
                            _actions(),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(12, 12, 20, 24),
                        child: _form(textTheme),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          // The preview stays in sight while the form scrolls below it, and
          // shrinks when the keyboard takes part of the screen.
          final size = math.min((height * .36).clamp(96.0, 300.0), width - 80);
          final roomy = height >= 560;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (roomy)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
                  child: _header(textTheme),
                ),
              if (height >= 300)
                Padding(
                  padding: EdgeInsets.fromLTRB(20, roomy ? 4 : 8, 20, 0),
                  child: _previewPanel(size),
                ),
              // The key keeps the focused field when the rows around it change.
              Expanded(
                key: const ValueKey('qr-form'),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _form(textTheme),
                      if (!roomy) ...[const SizedBox(height: 20), _actions()],
                    ],
                  ),
                ),
              ),
              if (roomy)
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                    child: _actions(),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _header(TextTheme textTheme) => Row(
    children: [
      IconButton(
        key: const ValueKey('qr-change-type'),
        tooltip: 'Trocar tipo',
        onPressed: _saving
            ? null
            : () => setState(() {
                _typeSelected = false;
                _validationMessage = null;
                _customizationOpen = false;
              }),
        icon: const Icon(Icons.arrow_back),
      ),
      const SizedBox(width: 4),
      ContentTypeBadge(look: ContentTypeLook.of(_type.name), size: 34),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          _type.label,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );

  Widget _previewPanel(double size) {
    final look = ContentTypeLook.of(_type.name);
    final colors = Theme.of(context).colorScheme;
    final preview = _preview;
    final isLink = const {
      QrContentType.url,
      QrContentType.image,
      QrContentType.pdf,
    }.contains(_type);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      decoration: BoxDecoration(
        color: look.tint(context),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          SaveCelebration(
            count: _savedCount,
            child: Material(
              color: _style.background,
              elevation: 3,
              shadowColor: Colors.black38,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: preview == null
                  ? Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: .28,
                          child: QrStyleThumbnail(style: _style, size: size),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Exemplo',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                      ],
                    )
                  : InkWell(
                      key: const ValueKey('qr-expand-preview-button'),
                      onTap: () => _showExpandedPreview(preview),
                      child: QrCodePreview(
                        image: preview,
                        size: size,
                        style: _style,
                        logoBytes: widget.capabilities.customLogo
                            ? _customLogoBytes
                            : null,
                        logoFraction: _logoFraction,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            preview == null
                ? 'Preencha e veja o seu QR Code aqui'
                : isLink
                ? _encodedValue
                : 'Toque para ampliar',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  Widget _form(TextTheme textTheme) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ..._contentFields(),
      if (_validationMessage case final message?) ...[
        const SizedBox(height: 8),
        Semantics(
          key: _validationKey,
          liveRegion: true,
          child: Text(
            message,
            key: const ValueKey('qr-validation-message'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
      if (_initialContentLoadedAsText) ...[
        const SizedBox(height: 8),
        const Text(
          'O conteúdo original foi carregado como texto para preservar exatamente os dados do QR Code. Você pode editar antes de salvar uma nova cópia.',
        ),
      ],
      _sectionTitle('Escolha um estilo'),
      QrModelPicker(
        style: _style,
        capabilities: widget.capabilities,
        onSelected: _applyModel,
      ),
      if (_style.frame.hasCallToAction) ...[
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('qr-frame-phrase'),
          controller: _phraseController,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Frase da moldura',
            hintText: 'Ex.: Bem-vindos à nossa casa',
          ),
          onChanged: (value) =>
              setState(() => _style = _style.copyWith(callToAction: value)),
        ),
      ],
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const ValueKey('qr-customize-appearance-button'),
        onPressed: () =>
            setState(() => _customizationOpen = !_customizationOpen),
        icon: const Icon(Icons.palette_outlined),
        label: Text(
          _customizationOpen
              ? 'Fechar personalização'
              : 'Personalizar aparência',
        ),
      ),
      if (_customizationOpen) ...[
        QrStyleDetails(
          style: _style,
          capabilities: widget.capabilities,
          onChanged: (style) => setState(() => _setStyle(style)),
        ),
        const SizedBox(height: 8),
        _customColors(),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('qr-style-reset'),
            onPressed: () => setState(() => _setStyle(const QrVisualStyle())),
            icon: const Icon(Icons.restart_alt),
            label: const Text('Voltar ao estilo padrão'),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: const ValueKey('qr-png-resolution'),
          initialValue: _pngResolution,
          decoration: const InputDecoration(
            labelText: 'Resolução do PNG',
            helperText: 'Define as dimensões do arquivo exportado.',
          ),
          items: [
            for (final resolution in widget.capabilities.pngResolutions)
              DropdownMenuItem(
                value: resolution,
                child: Text('$resolution × $resolution px'),
              ),
          ],
          onChanged: (value) {
            if (value != null) {
              setState(() => _pngResolution = value);
            }
          },
        ),
        const SizedBox(height: 8),
        ExpansionTile(
          key: const ValueKey('qr-logo-settings'),
          tilePadding: EdgeInsets.zero,
          title: const Text('Logo central'),
          subtitle: Text(
            _customLogoBytes == null ? 'Sem logo' : 'Logo personalizada',
          ),
          leading: SizedBox.square(
            dimension: 40,
            child: _customLogoBytes == null
                ? const Icon(Icons.image_not_supported_outlined)
                : Image.memory(_customLogoBytes!, fit: BoxFit.contain),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _logoLoading || !widget.capabilities.customLogo
                    ? null
                    : _pickCustomLogo,
                icon: _logoLoading
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.image_outlined),
                label: Text(
                  !widget.capabilities.customLogo
                      ? 'Disponível no Premium'
                      : _logoLoading
                      ? 'Carregando...'
                      : 'Escolher logo',
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _customLogoBytes == null
                    ? null
                    : _restoreDefaultLogo,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remover logo'),
              ),
            ),
            if (_customLogoBytes != null)
              Row(
                children: [
                  const Text('Tamanho da logo carregada'),
                  Expanded(
                    child: Slider(
                      value: _logoFraction,
                      min: 0.08,
                      max: 0.14,
                      divisions: 6,
                      label: '${(_logoFraction * 100).round()}%',
                      onChanged: (value) =>
                          setState(() => _logoFraction = value),
                    ),
                  ),
                ],
              ),
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'PNG, JPEG ou WebP · até 1 MB · salvo neste dispositivo',
                ),
              ),
            ),
          ],
        ),
      ],
      _sectionTitle('Para achar depois'),
      _field(
        controller: _nameController,
        label: 'Nome (opcional)',
        hint: 'Ex.: Cardápio da loja',
      ),
      _field(
        controller: _descriptionController,
        label: 'Descrição (opcional)',
        multiline: true,
      ),
    ],
  );

  Widget _actions() {
    Widget spinner() => const SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
    final busy = _saving || _downloading;
    final compact = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 14),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_downloadError case final message?)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              message,
              key: const ValueKey('qr-download-error'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_saveError case final message?)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('qr-save-button'),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? spinner()
                    : const Icon(Icons.bookmark_add_outlined),
                label: Text(_saving ? 'Salvando...' : 'Salvar'),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Baixar PNG',
              child: OutlinedButton.icon(
                key: const ValueKey('qr-download-png-button'),
                style: compact,
                onPressed: busy ? null : _downloadPng,
                icon: _downloading
                    ? spinner()
                    : const Icon(Icons.download_outlined),
                label: const Text('PNG'),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Exportar PDF A4',
              child: OutlinedButton.icon(
                key: const ValueKey('qr-download-pdf-button'),
                style: compact,
                onPressed: busy ? null : _downloadPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('PDF'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HueWheelPainter extends CustomPainter {
  const _HueWheelPainter({required this.hue, required this.saturation});

  final double hue;
  final double saturation;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 2;
    for (var degree = 0; degree < 360; degree++) {
      final paint = Paint()
        ..color = HSVColor.fromAHSV(1, degree.toDouble(), 1, 1).toColor()
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke;
      final start = (degree - 90) * math.pi / 180;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        math.pi / 180 * 1.5,
        false,
        paint,
      );
    }
    final selectedRadius = radius * saturation;
    final point = Offset(
      center.dx + math.cos(hue * math.pi / 180) * selectedRadius,
      center.dy + math.sin(hue * math.pi / 180) * selectedRadius,
    );
    canvas.drawCircle(point, 8, Paint()..color = Colors.white);
    canvas.drawCircle(
      point,
      6,
      Paint()..color = HSVColor.fromAHSV(1, hue, saturation, 1).toColor(),
    );
  }

  @override
  bool shouldRepaint(covariant _HueWheelPainter oldDelegate) =>
      oldDelegate.hue != hue || oldDelegate.saturation != saturation;
}
