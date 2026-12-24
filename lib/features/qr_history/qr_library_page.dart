import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr/qr.dart' show QrImage;
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/qr_content_interpreter.dart';
import '../../domain/qr_record.dart';
import '../../domain/qr_ops_plan.dart';
import '../../domain/qr_record_repository.dart';
import '../qr_create/qr_batch_export_service.dart';
import '../qr_create/qr_code_download.dart';
import '../qr_create/qr_creation_service.dart';
import '../qr_create/qr_code_preview.dart';
import '../qr_create/qr_png_exporter.dart';
import '../qr_create/qr_create_page.dart';
import '../qr_create/qr_style_editor.dart';
import '../qr_create/qr_visual_config.dart';
import '../shared/content_type_look.dart';
import '../shared/text_controllers_scope.dart';

/// Saved QR Codes are records explicitly created by the user; scanned items
/// remain in the separate reading history.
class QrLibraryPage extends StatefulWidget {
  const QrLibraryPage({
    super.key,
    required this.repository,
    required this.refreshToken,
    this.capabilities = QrOpsPlans.free,
  });

  final QrRecordRepository repository;
  final int refreshToken;
  final QrOpsPlanCapabilities capabilities;

  @override
  State<QrLibraryPage> createState() => _QrLibraryPageState();
}

class _QrLibraryPageState extends State<QrLibraryPage> {
  late Future<List<QrRecord>> _records;
  String _query = '';
  String _type = 'all';
  bool _oldestFirst = false;

  /// Null follows the screen size: open when there is room for the filters.
  bool? _filtersOpen;
  bool _favoritesOnly = false;
  String _category = 'all';
  String _exportSize = 'Médio';
  final Set<String> _selectedIds = {};

  static const _viewKey = 'qr_ops_library_as_list';
  bool _asList = false;

  @override
  void initState() {
    super.initState();
    _records = _load();
    _loadView();
  }

  @override
  void didUpdateWidget(covariant QrLibraryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken ||
        oldWidget.repository != widget.repository) {
      _records = _load();
    }
  }

  Future<List<QrRecord>> _load() async {
    final all = await widget.repository.listLatest(
      limit: 10000,
      operation: QrRecordOperation.create,
    );
    return all
        .where((record) => record.operation == QrRecordOperation.create)
        .toList(growable: false);
  }

  Future<void> _loadView() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final asList = preferences.getBool(_viewKey) ?? false;
      if (mounted && asList != _asList) setState(() => _asList = asList);
    } on Object {
      // The gallery is shown when the choice cannot be read.
    }
  }

  Future<void> _toggleView() async {
    setState(() => _asList = !_asList);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_viewKey, _asList);
    } on Object {
      // The choice still holds until the app closes.
    }
  }

  void _toggleSelected(QrRecord record) => setState(() {
    if (!_selectedIds.remove(record.id)) _selectedIds.add(record.id);
  });

  void _reload() => setState(() {
    _records = _load();
  });

  Future<void> _copy(QrRecord record) async {
    await Clipboard.setData(ClipboardData(text: record.content));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Conteúdo copiado.')));
  }

  Future<void> _exportPng(QrRecord record) async {
    try {
      final matrix = QrCreationService(widget.repository)
          .encode(record.content);
      final style = QrVisualStyle.decode(record.visualStyle);
      final bytes = await const QrPngExporter().export(
        matrix,
        dimension: widget.capabilities.pngResolutions.last,
        style: style,
      );
      final safeName = (record.name.trim().isEmpty ? 'qr-code' : record.name)
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      final filename = '${safeName.isEmpty ? 'qr-code' : safeName}.png';
      await downloadQrCodePng(bytes, filename: filename);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('PNG exportado.')));
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível exportar o PNG nesta plataforma.'),
          ),
        );
      }
    }
  }

  Future<void> _details(QrRecord record) async {
    final qrImage = QrCreationService(widget.repository).encode(record.content);
    final style = QrVisualStyle.decode(record.visualStyle);
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(record.name.trim().isEmpty ? 'QR Code salvo' : record.name),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(dialogContext)
                        .colorScheme
                        .surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: QrCodePreview(
                        image: qrImage,
                        size: 260,
                        style: style,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (record.description.trim().isNotEmpty) ...[
                  Text(
                    record.description,
                    style: Theme.of(dialogContext).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Conteúdo do QR Code',
                  style: Theme.of(dialogContext).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                SelectableText(maskQrContentForDisplay(record.content)),
                const SizedBox(height: 8),
                Text(
                  'Tipo: ${record.contentType.toUpperCase()}',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fechar'),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _copy(record);
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text(
              qrContentContainsSensitiveFields(record.content)
                  ? 'Copiar conteúdo completo'
                  : 'Copiar',
            ),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _exportPng(record);
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Exportar PNG'),
          ),
        ],
      ),
    );
  }

  Future<void> _editMetadata(QrRecord record) async {
    try {
      final values = await showDialog<List<String>>(
        context: context,
        builder: (_) => TextControllersScope(
          initialTexts: [record.name, record.description, record.category],
          builder: (context, controllers) => AlertDialog(
            title: const Text('Editar detalhes'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: controllers[0],
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Nome',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controllers[1],
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Descrição',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('qr-library-category-input'),
                    controller: controllers[2],
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Categoria',
                      hintText: 'Ex.: Trabalho, Pessoal, Estoque',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, [
                  for (final controller in controllers) controller.text.trim(),
                ]),
                child: const Text('Salvar'),
              ),
            ],
          ),
        ),
      );
      if (values == null || !mounted) return;
      final updated = QrRecord(
        id: record.id,
        operation: record.operation,
        symbology: record.symbology,
        contentType: record.contentType,
        content: record.content,
        name: values[0],
        description: values[1],
        isFavorite: record.isFavorite,
        category: values[2],
        visualStyle: record.visualStyle,
        createdAt: record.createdAt,
      );
      final success = await widget.repository.updateById(updated);
      if (!mounted) return;
      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('O QR Code não foi encontrado.')),
        );
        return;
      }
      _reload();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Detalhes atualizados.')));
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível atualizar os detalhes.'),
          ),
        );
      }
    }
  }

  Future<void> _toggleFavorite(QrRecord record) async {
    final updated = QrRecord(
      id: record.id,
      operation: record.operation,
      symbology: record.symbology,
      contentType: record.contentType,
      content: record.content,
      name: record.name,
      description: record.description,
      isFavorite: !record.isFavorite,
      category: record.category,
      visualStyle: record.visualStyle,
      createdAt: record.createdAt,
      revision: record.revision,
    );
    try {
      final success = await widget.repository.updateById(updated);
      if (!mounted) return;
      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('O QR Code não foi encontrado.')),
        );
        return;
      }
      _reload();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível atualizar o favorito.'),
          ),
        );
      }
    }
  }

  void _recreate(QrRecord record) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Recriar QR Code')),
          body: QrCreatePage(
            service: QrCreationService(widget.repository),
            onRecordCreated: _reload,
            capabilities: widget.capabilities,
            initialContent: record.content,
            initialContentType: record.contentType,
            initialName: record.name,
            initialDescription: record.description,
            initialStyle: QrVisualStyle.decode(record.visualStyle),
          ),
        ),
      ),
    );
  }

  Future<void> _duplicate(QrRecord record) async {
    try {
      final duplicate = QrRecord.created(
        content: record.content,
        contentType: record.contentType,
        name: record.name.trim().isEmpty
            ? 'Cópia de QR Code'
            : '${record.name} (cópia)',
        description: record.description,
        category: record.category,
        visualStyle: record.visualStyle,
      );
      await widget.repository.insert(duplicate);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cópia criada na biblioteca.')),
      );
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível duplicar o QR Code.')),
        );
      }
    }
  }

  Future<void> _delete(QrRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir QR Code salvo?'),
        content: const Text(
          'Esta ação remove o item da biblioteca local. O histórico de leituras não será alterado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.repository.deleteById(record.id);
      _reload();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível excluir o QR Code.')),
        );
      }
    }
  }

  Future<void> _exportLibrary(
    List<QrRecord> records, {
    required bool selectedOnly,
    required String format,
  }) async {
    final target = records
        .where((record) => !selectedOnly || _selectedIds.contains(record.id))
        .toList();
    if (target.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione ao menos um QR Code para exportar.'),
        ),
      );
      return;
    }
    try {
      final service = QrCreationService(widget.repository);
      const exporter = QrBatchExportService();
      final contents = target
          .map((record) => record.content)
          .toList(growable: false);
      if (format == 'zip') {
        await exporter.saveZip(
          contents,
          service,
          size: _exportSize,
          styles: [
            for (final record in target)
              QrVisualStyle.decode(record.visualStyle),
          ],
        );
      } else {
        await exporter.savePdf(
          contents,
          service,
          size: _exportSize,
          labelSheet: format == 'labels',
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${target.length} QR Codes exportados.')),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível exportar os QR Codes.'),
          ),
        );
      }
    }
  }

  Future<void> _copySelected(List<QrRecord> records) async {
    final selected = records
        .where((record) => _selectedIds.contains(record.id))
        .toList();
    if (selected.isEmpty) return;
    await Clipboard.setData(
      ClipboardData(text: selected.map((record) => record.content).join('\n')),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${selected.length} conteúdos copiados.')),
    );
  }

  Future<void> _deleteSelected(List<QrRecord> records) async {
    final selected = records
        .where((record) => _selectedIds.contains(record.id))
        .toList();
    if (selected.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir QR Codes selecionados?'),
        content: Text(
          '${selected.length} QR Codes serão removidos da biblioteca local. O histórico de leituras será preservado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir selecionados'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    var deleted = 0;
    final failures = <String>[];
    for (final record in selected) {
      try {
        if (await widget.repository.deleteById(record.id)) {
          deleted++;
        } else {
          failures.add(record.id);
        }
      } on Object {
        failures.add(record.id);
      }
    }
    if (!mounted) return;
    setState(() => _selectedIds.removeAll(selected.map((record) => record.id)));
    _reload();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$deleted de ${selected.length} itens excluídos.${failures.isEmpty ? '' : ' Falhas: ${failures.length}.'}',
        ),
      ),
    );
  }

  final _thumbnailImages = <String, QrImage?>{};

  /// The code as it was designed; blank if its content no longer fits in one.
  Widget _thumbnail(
    QrRecord record, {
    required double size,
    required double radius,
  }) {
    final image = _thumbnailImages.putIfAbsent(record.content, () {
      try {
        return QrCreationService(widget.repository).encode(record.content);
      } on QrContentException {
        return null;
      }
    });
    return image == null
        ? SizedBox.square(dimension: size)
        : QrStyleThumbnail(
            style: QrVisualStyle.decode(record.visualStyle),
            image: image,
            size: size,
            radius: radius,
          );
  }

  Widget _favoriteButton(QrRecord record) => IconButton(
    key: ValueKey('qr-library-favorite-${record.id}'),
    tooltip: record.isFavorite
        ? 'Remover dos favoritos'
        : 'Adicionar aos favoritos',
    onPressed: () => _toggleFavorite(record),
    icon: Icon(
      record.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
      color: record.isFavorite ? const Color(0xFFE09B00) : null,
    ),
  );

  Widget _actionsMenu(QrRecord record) => PopupMenuButton<VoidCallback>(
    tooltip: 'Ações do QR Code',
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      for (final (label, action) in [
        ('Ver detalhes', () => _details(record)),
        (
          _selectedIds.contains(record.id) ? 'Desmarcar' : 'Selecionar',
          () => _toggleSelected(record),
        ),
        ('Duplicar QR Code', () => _duplicate(record)),
        ('Recriar / editar conteúdo', () => _recreate(record)),
        ('Editar nome e descrição', () => _editMetadata(record)),
        ('Copiar conteúdo', () => _copy(record)),
        ('Exportar PNG', () => _exportPng(record)),
        ('Excluir', () => _delete(record)),
      ])
        PopupMenuItem(value: action, child: Text(label)),
    ],
  );

  String _title(QrRecord record) => record.name.trim().isEmpty
      ? maskQrContentForDisplay(record.content)
      : record.name;

  Widget _typeChips(Set<String> types, String selected) => QrSideScroller(
    child: Row(
      children: [
        for (final type in [
          'all',
          ...ContentTypeLook.types.where(types.contains),
        ])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Builder(
              builder: (context) {
                final look = type == 'all' ? null : ContentTypeLook.of(type);
                return ChoiceChip(
                  key: ValueKey('qr-library-type-$type'),
                  avatar: look == null
                      ? null
                      : Icon(look.icon, size: 18, color: look.color(context)),
                  label: Text(look?.label ?? 'Todos'),
                  showCheckmark: false,
                  selectedColor: look?.tint(context),
                  side: selected == type && look != null
                      ? BorderSide(color: look.color(context), width: 1.5)
                      : null,
                  selected: selected == type,
                  onSelected: (_) => setState(() => _type = type),
                );
              },
            ),
          ),
      ],
    ),
  );

  Widget _galleryCard(QrRecord record, {required bool selecting}) {
    final theme = Theme.of(context);
    final selected = _selectedIds.contains(record.id);
    final look = ContentTypeLook.of(record.contentType);
    // The start of an address says nothing in such a small space.
    final title = _title(record)
        .replaceFirst(RegExp(r'^https?://(www\.)?', caseSensitive: false), '');
    return Card(
      key: ValueKey('qr-library-card-${record.id}'),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: selected
            ? BorderSide(color: theme.colorScheme.primary, width: 2.5)
            : BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: () => selecting ? _toggleSelected(record) : _details(record),
        onLongPress: () => _toggleSelected(record),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, constraints) => _thumbnail(
                        record,
                        size: constraints.maxWidth,
                        radius: 0,
                      ),
                    ),
                  ),
                  if (selecting)
                    Positioned(
                      left: 4,
                      top: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Checkbox(
                          key: ValueKey('qr-library-select-${record.id}'),
                          shape: const CircleBorder(),
                          value: selected,
                          onChanged: (_) => _toggleSelected(record),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: look.tint(context),
                padding: const EdgeInsets.only(left: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(
                                look.icon,
                                size: 14,
                                color: look.color(context),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  record.category.trim().isEmpty
                                      ? look.label
                                      : record.category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: look.color(context),
                                  ),
                                ),
                              ),
                              if (record.isFavorite) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.star_rounded,
                                  size: 15,
                                  color: Color(0xFFE09B00),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    _actionsMenu(record),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gallery(List<QrRecord> records, {required bool selecting}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          const gap = 12.0;
          final columns = (constraints.maxWidth / 210).round().clamp(2, 5);
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return GridView.builder(
            padding: const EdgeInsets.only(bottom: 12),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: gap,
              mainAxisSpacing: gap,
              mainAxisExtent:
                  width + MediaQuery.textScalerOf(context).scale(58),
            ),
            itemCount: records.length,
            itemBuilder: (_, index) =>
                _galleryCard(records[index], selecting: selecting),
          );
        },
      );

  Widget _listTile(QrRecord record) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
      horizontalTitleGap: 10,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(
            visualDensity: VisualDensity.compact,
            key: ValueKey('qr-library-select-${record.id}'),
            value: _selectedIds.contains(record.id),
            onChanged: (_) => _toggleSelected(record),
          ),
          _thumbnail(record, size: 52, radius: 8),
        ],
      ),
      title: Text(_title(record), maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: ContentTypeLook.of(record.contentType).label,
                  style: TextStyle(
                    color: ContentTypeLook.of(record.contentType)
                        .color(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(text: ' • ${_date(record.createdAt)}'),
              ],
            ),
          ),
          if (record.category.trim().isNotEmpty)
            Chip(
              key: ValueKey('qr-library-category-${record.id}'),
              visualDensity: VisualDensity.compact,
              label: Text(record.category),
            ),
          if (record.description.trim().isNotEmpty)
            Text(
              record.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
      onTap: () => _details(record),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [_favoriteButton(record), _actionsMenu(record)],
      ),
    ),
  );

  Widget _exportMenu(List<QrRecord> records, {required bool selectedOnly}) {
    final label = selectedOnly ? 'Exportar selecionados' : 'Exportar';
    return PopupMenuButton<String>(
      tooltip: label,
      onSelected: (action) {
        if (_exportSizes.contains(action)) {
          setState(() => _exportSize = action);
        } else {
          _exportLibrary(records, selectedOnly: selectedOnly, format: action);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'zip', child: Text('ZIP com imagens PNG')),
        const PopupMenuItem(value: 'labels', child: Text('PDF de etiquetas')),
        const PopupMenuItem(value: 'report', child: Text('PDF relatório')),
        const PopupMenuDivider(),
        for (final size in _exportSizes)
          CheckedPopupMenuItem(
            value: size,
            checked: size == _exportSize,
            child: Text('Tamanho ${size.toLowerCase()}'),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.download_outlined),
            const SizedBox(width: 4),
            Text(label),
          ],
        ),
      ),
    );
  }

  static const _exportSizes = ['Pequeno', 'Médio', 'Grande'];

  Widget _categoryFilter(List<String> categories) {
    final selected = categories.contains(_category) ? _category : 'all';
    return DropdownButtonFormField<String>(
      key: const ValueKey('qr-library-category-filter'),
      initialValue: selected,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Categoria',
        border: OutlineInputBorder(),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem(
          value: 'all',
          child: Text('Todas as categorias'),
        ),
        for (final category in categories)
          DropdownMenuItem(
            value: category,
            child: Text(category, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) => setState(() => _category = value ?? 'all'),
    );
  }

  String _date(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.height < 700 || screen.width < 600;
    final showFilters = _filtersOpen ?? screen.width >= 600;
    final activeFilters = [
      _favoritesOnly,
      _category != 'all',
    ].where((active) => active).length;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Biblioteca de QR Codes',
                        style: compact
                            ? Theme.of(context).textTheme.titleLarge
                            : Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('qr-library-toggle-view'),
                      tooltip: _asList ? 'Ver em galeria' : 'Ver em lista',
                      onPressed: _toggleView,
                      icon: Icon(
                        _asList
                            ? Icons.grid_view_rounded
                            : Icons.view_list_rounded,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Atualizar biblioteca',
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
                if (!compact)
                  const Text(
                    'QR Codes criados e salvos neste dispositivo. Leituras ficam no Histórico.',
                  ),
                SizedBox(height: compact ? 6 : 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('qr-library-search'),
                        decoration: InputDecoration(
                          labelText: 'Buscar nome, conteúdo ou tipo',
                          prefixIcon: const Icon(Icons.search),
                          border: const OutlineInputBorder(),
                          isDense: compact,
                        ),
                        onChanged: (value) =>
                            setState(() => _query = value.trim().toLowerCase()),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Badge.count(
                      count: activeFilters,
                      isLabelVisible: activeFilters > 0,
                      child: IconButton(
                        key: const ValueKey('qr-library-toggle-filters'),
                        tooltip: showFilters
                            ? 'Ocultar filtros'
                            : 'Mostrar filtros',
                        isSelected: showFilters,
                        onPressed: () =>
                            setState(() => _filtersOpen = !showFilters),
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ),
                  ],
                ),
                if (showFilters) ...[
                  SizedBox(height: 8),
                  Row(
                    children: [
                      FilterChip(
                        key: const ValueKey('qr-library-favorites-filter'),
                        avatar: const Icon(Icons.star_rounded, size: 18),
                        label: const Text('Somente favoritos'),
                        selected: _favoritesOnly,
                        onSelected: (value) =>
                            setState(() => _favoritesOnly = value),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: _oldestFirst
                            ? 'Mais recentes primeiro'
                            : 'Mais antigos primeiro',
                        onPressed: () =>
                            setState(() => _oldestFirst = !_oldestFirst),
                        icon: Icon(
                          _oldestFirst
                              ? Icons.arrow_upward
                              : Icons.arrow_downward,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(height: compact ? 4 : 12),
                Expanded(
                  child: FutureBuilder<List<QrRecord>>(
                    future: _records,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: Text('Carregando biblioteca...'),
                        );
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Não foi possível carregar a biblioteca.',
                              ),
                              TextButton(
                                onPressed: _reload,
                                child: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        );
                      }
                      final all = snapshot.data ?? const <QrRecord>[];
                      final categories =
                          all
                              .map((record) => record.category.trim())
                              .where((category) => category.isNotEmpty)
                              .toSet()
                              .toList()
                            ..sort();
                      final selectedCategory = categories.contains(_category)
                          ? _category
                          : 'all';
                      final types = {
                        for (final record in all) record.contentType,
                      };
                      final type = types.contains(_type) ? _type : 'all';
                      final filtered = all.where((record) {
                        final matchesQuery =
                            _query.isEmpty ||
                            record.content.toLowerCase().contains(_query) ||
                            record.name.toLowerCase().contains(_query) ||
                            record.description.toLowerCase().contains(_query) ||
                            record.category.toLowerCase().contains(_query) ||
                            record.contentType.toLowerCase().contains(_query) ||
                            record.id.toLowerCase().contains(_query);
                        return matchesQuery &&
                            (type == 'all' || record.contentType == type) &&
                            (!_favoritesOnly || record.isFavorite) &&
                            (selectedCategory == 'all' ||
                                record.category == selectedCategory);
                      }).toList();
                      if (filtered.isEmpty) {
                        return Column(
                          children: [
                            if (showFilters) _categoryFilter(categories),
                            if (types.length > 1) ...[
                              const SizedBox(height: 8),
                              _typeChips(types, type),
                            ],
                            const SizedBox(height: 12),
                            Expanded(
                              child: Center(
                                child: SingleChildScrollView(
                                  child: Column(
                                    children: [
                                      if (all.isEmpty) ...[
                                        Transform.rotate(
                                          angle: -.06,
                                          child: QrStyleThumbnail(
                                            style: QrVisualLibrary.model(
                                              'home-photo',
                                            ).style,
                                            size: 150,
                                            radius: 20,
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                      ],
                                      Text(
                                        all.isEmpty
                                            ? 'Sua biblioteca está vazia. Crie e salve um QR Code.'
                                            : 'Nenhum QR Code corresponde aos filtros.',
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      }
                      if (_oldestFirst) {
                        filtered.sort(
                          (a, b) => a.createdAt.compareTo(b.createdAt),
                        );
                      }
                      final selectedCount = filtered
                          .where((record) => _selectedIds.contains(record.id))
                          .length;
                      return Column(
                        children: [
                          if (showFilters) _categoryFilter(categories),
                          const SizedBox(height: 4),
                          if (types.length > 1)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _typeChips(types, type),
                            ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 0,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                selectedCount == 0
                                    ? (filtered.length == 1
                                          ? '1 item'
                                          : '${filtered.length} itens')
                                    : '$selectedCount ${selectedCount == 1 ? 'selecionado' : 'selecionados'} de ${filtered.length}',
                              ),
                              TextButton(
                                key: const ValueKey(
                                  'qr-library-select-filtered',
                                ),
                                onPressed: () => setState(() {
                                  if (selectedCount == filtered.length) {
                                    _selectedIds.removeAll(
                                      filtered.map((record) => record.id),
                                    );
                                  } else {
                                    _selectedIds.addAll(
                                      filtered.map((record) => record.id),
                                    );
                                  }
                                }),
                                child: Text(
                                  selectedCount == filtered.length
                                      ? 'Desmarcar todos'
                                      : 'Selecionar todos',
                                ),
                              ),
                              _exportMenu(filtered, selectedOnly: false),
                              if (selectedCount > 0) ...[
                                TextButton.icon(
                                  onPressed: () => _copySelected(filtered),
                                  icon: const Icon(Icons.copy),
                                  label: const Text('Copiar conteúdos'),
                                ),
                                TextButton.icon(
                                  onPressed: () => _deleteSelected(filtered),
                                  icon: const Icon(Icons.delete_outline),
                                  label: const Text('Excluir selecionados'),
                                ),
                                _exportMenu(filtered, selectedOnly: true),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Expanded(
                            child: _asList
                                ? ListView.separated(
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 6),
                                    itemBuilder: (_, index) =>
                                        _listTile(filtered[index]),
                                  )
                                : _gallery(
                                    filtered,
                                    selecting: selectedCount > 0,
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
