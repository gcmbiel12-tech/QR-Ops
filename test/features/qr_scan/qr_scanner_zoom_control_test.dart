import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_ops/features/qr_scan/qr_scanner_zoom_control.dart';

void main() {
  testWidgets('shows the normalized zoom range and reports slider changes', (
    tester,
  ) async {
    final scannerState = ValueNotifier(
      MobileScannerState.uninitialized().copyWith(zoomScale: 0.4),
    );
    final changedValues = <double>[];
    addTearDown(scannerState.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QrScannerZoomControl(
            valueListenable: scannerState,
            onChanged: changedValues.add,
          ),
        ),
      ),
    );

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('qr-scanner-zoom-slider')),
    );
    expect(slider.min, 0);
    expect(slider.max, 1);
    expect(slider.divisions, 10);
    expect(slider.value, 0.4);

    await tester.drag(
      find.byKey(const ValueKey('qr-scanner-zoom-slider')),
      const Offset(80, 0),
    );
    await tester.pump();

    expect(changedValues, isNotEmpty);
    expect(changedValues.last, greaterThan(0.4));
  });

  testWidgets('keeps zoom value inside the supported normalized range', (
    tester,
  ) async {
    final scannerState = ValueNotifier(
      MobileScannerState.uninitialized().copyWith(zoomScale: 1.5),
    );
    addTearDown(scannerState.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QrScannerZoomControl(
            valueListenable: scannerState,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(
      tester
          .widget<Slider>(find.byKey(const ValueKey('qr-scanner-zoom-slider')))
          .value,
      1,
    );
  });
}
