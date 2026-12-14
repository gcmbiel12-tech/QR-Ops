import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrScannerZoomControl extends StatelessWidget {
  const QrScannerZoomControl({
    super.key,
    required this.valueListenable,
    required this.onChanged,
  });

  final ValueListenable<MobileScannerState> valueListenable;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<MobileScannerState>(
        valueListenable: valueListenable,
        builder: (context, state, _) => DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(10),
          ),
          child: SizedBox(
            width: 170,
            child: Row(
              children: [
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(Icons.zoom_out, color: Colors.white, size: 18),
                ),
                Expanded(
                  child: Slider(
                    key: const ValueKey('qr-scanner-zoom-slider'),
                    min: 0,
                    max: 1,
                    divisions: 10,
                    value: state.zoomScale.clamp(0.0, 1.0).toDouble(),
                    onChanged: onChanged,
                    semanticFormatterCallback: (value) =>
                        'Zoom ${(value * 100).round()} por cento',
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.zoom_in, color: Colors.white, size: 18),
                ),
              ],
            ),
          ),
        ),
      );
}
