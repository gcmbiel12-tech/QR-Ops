import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../../domain/qr_ops_plan.dart';
import 'qr_art_painter.dart';
import 'qr_visual_config.dart';

/// Short code used to show styles before the user has content.
final QrImage sampleQrImage = QrImage(
  QrCode(
    payload: QrPayload.fromString('QR Ops'),
    errorCorrectLevel: QrErrorCorrectLevel.medium,
  ),
);

/// Side-scrolling row that a mouse can also drag, as a finger does.
class QrSideScroller extends StatelessWidget {
  const QrSideScroller({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(context)
        .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: child,
    ),
  );
}

/// Small picture of a style, without the behavior of the main preview.
class QrStyleThumbnail extends StatelessWidget {
  const QrStyleThumbnail({
    super.key,
    required this.style,
    this.image,
    this.size = 104,
    this.radius = 14,
  });

  final QrVisualStyle style;
  final QrImage? image;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: QrArtPainter(image: image ?? sampleQrImage, style: style),
        ),
      ),
    ),
  );
}

/// A tappable picture with a name, used for models and frames.
class QrStyleCard extends StatelessWidget {
  const QrStyleCard({
    super.key,
    required this.style,
    required this.label,
    required this.onTap,
    this.image,
    this.selected = false,
    this.size = 104,
  });

  final QrVisualStyle style;
  final String label;
  final VoidCallback onTap;
  final QrImage? image;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: SizedBox(
          width: size + 10,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected ? colors.primary : colors.outlineVariant,
                    width: 2,
                  ),
                ),
                child: QrStyleThumbnail(style: style, image: image, size: size),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? colors.primary : null,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ready-made styles drawn with the user's own code.
class QrModelPicker extends StatefulWidget {
  const QrModelPicker({
    super.key,
    required this.image,
    required this.style,
    required this.capabilities,
    required this.onSelected,
  });

  final QrImage image;
  final QrVisualStyle style;
  final QrOpsPlanCapabilities capabilities;
  final ValueChanged<QrVisualModel> onSelected;

  @override
  State<QrModelPicker> createState() => _QrModelPickerState();
}

class _QrModelPickerState extends State<QrModelPicker> {
  QrVisualCategory? _category;

  bool _isSelected(QrVisualModel model) =>
      model.style.copyWith(callToAction: widget.style.callToAction) ==
      widget.style;

  @override
  Widget build(BuildContext context) {
    final available = [
      for (final model in QrVisualLibrary.models)
        if (widget.capabilities.visualModelIds.contains(model.id)) model,
    ];
    final categories = [
      for (final category in QrVisualCategory.values)
        if (available.any((model) => model.category == category)) category,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        QrSideScroller(
          child: Row(
            children: [
              for (final category in <QrVisualCategory?>[null, ...categories])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(category?.label ?? 'Todos'),
                    showCheckmark: false,
                    selected: _category == category,
                    onSelected: (_) => setState(() => _category = category),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        QrSideScroller(
          key: ValueKey(_category),

          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final model in available)
                if (_category == null || model.category == _category)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: QrStyleCard(
                      key: ValueKey('qr-model-${model.id}'),
                      style: model.style,
                      image: widget.image,
                      label: model.name,
                      selected: _isSelected(model),
                      onTap: () => widget.onSelected(model),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Fine adjustments: dots, corners, frame and ready-made colors.
class QrStyleDetails extends StatelessWidget {
  const QrStyleDetails({
    super.key,
    required this.style,
    required this.capabilities,
    required this.onChanged,
  });

  final QrVisualStyle style;
  final QrOpsPlanCapabilities capabilities;
  final ValueChanged<QrVisualStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    final plain = style.copyWith(frame: QrFrameStyle.none);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Cores'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final palette in QrVisualLibrary.palettes)
              if (capabilities.visualPaletteIds.contains(palette.id))
                _PaletteButton(
                  palette: palette,
                  selected:
                      palette.foreground == style.foreground &&
                      palette.background == style.background &&
                      palette.accent == style.accent,
                  onTap: () => onChanged(
                    style.copyWith(
                      foreground: palette.foreground,
                      background: palette.background,
                      accent: () => palette.accent,
                    ),
                  ),
                ),
          ],
        ),
        SwitchListTile(
          key: const ValueKey('qr-gradient'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Degradê entre as duas cores'),
          subtitle: style.accent == null
              ? const Text('Escolha acima uma combinação com duas cores fortes')
              : null,
          value: style.accent != null && style.gradient,
          onChanged: style.accent == null
              ? null
              : (value) => onChanged(style.copyWith(gradient: value)),
        ),
        const _SectionTitle('Formato dos pontos'),
        _Options(
          children: [
            for (final shape in QrModuleShape.values)
              QrStyleCard(
                key: ValueKey('qr-modules-${shape.name}'),
                size: 72,
                label: shape.label,
                style: plain.copyWith(modules: shape),
                selected: style.modules == shape,
                onTap: () => onChanged(style.copyWith(modules: shape)),
              ),
          ],
        ),
        const _SectionTitle('Cantos'),
        _Options(
          children: [
            for (final shape in QrEyeShape.values)
              QrStyleCard(
                key: ValueKey('qr-eyes-${shape.name}'),
                size: 72,
                label: shape.label,
                style: plain.copyWith(eyes: shape),
                selected: style.eyes == shape,
                onTap: () => onChanged(style.copyWith(eyes: shape)),
              ),
          ],
        ),
        const _SectionTitle('Moldura'),
        _Options(
          children: [
            for (final frame in QrFrameStyle.values)
              if (capabilities.visualFrames.contains(frame.name))
                QrStyleCard(
                  key: ValueKey('qr-frame-${frame.name}'),
                  size: 84,
                  label: frame.label,
                  style: style.copyWith(frame: frame),
                  selected: style.frame == frame,
                  onTap: () => onChanged(style.copyWith(frame: frame)),
                ),
          ],
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 10),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

class _Options extends StatelessWidget {
  const _Options({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => QrSideScroller(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final child in children)
          Padding(padding: const EdgeInsets.only(right: 8), child: child),
      ],
    ),
  );
}

class _PaletteButton extends StatelessWidget {
  const _PaletteButton({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final QrVisualPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final second = palette.accent ?? palette.background;
    return Tooltip(
      message: palette.name,
      child: Semantics(
        button: true,
        selected: selected,
        label: palette.name,
        child: InkWell(
          key: ValueKey('qr-palette-${palette.id}'),
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? colors.primary : colors.outlineVariant,
                width: selected ? 3 : 1,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    palette.foreground,
                    palette.foreground,
                    second,
                    second,
                  ],
                  stops: const [0, .5, .5, 1],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
