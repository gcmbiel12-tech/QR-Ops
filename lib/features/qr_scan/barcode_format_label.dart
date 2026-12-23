import 'package:mobile_scanner/mobile_scanner.dart';

String barcodeFormatLabel(BarcodeFormat format) => switch (format) {
  BarcodeFormat.qrCode => 'QR Code',
  BarcodeFormat.dataMatrix => 'Data Matrix',
  BarcodeFormat.aztec => 'Aztec',
  BarcodeFormat.pdf417 => 'PDF417',
  BarcodeFormat.ean8 => 'EAN-8',
  BarcodeFormat.ean13 => 'EAN-13',
  BarcodeFormat.upcA => 'UPC-A',
  BarcodeFormat.upcE => 'UPC-E',
  BarcodeFormat.code128 => 'Code 128',
  BarcodeFormat.code39 => 'Code 39',
  BarcodeFormat.code93 => 'Code 93',
  BarcodeFormat.codabar => 'Codabar',
  BarcodeFormat.dataBar => 'DataBar',
  BarcodeFormat.dataBarExpanded => 'DataBar expandido',
  BarcodeFormat.maxiCode => 'MaxiCode',
  // ignore: deprecated_member_use
  BarcodeFormat.itf => 'ITF',
  _ => 'Código de barras',
};

/// Storage form of a label, for example 'EAN-13' becomes 'ean-13'.
String symbologyFromLabel(String label) =>
    label.toLowerCase().replaceAll(' ', '_');
