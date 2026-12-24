/// Whether a browser reader failed because it was never downloaded and there
/// is no connection now. The code comes from web/qr_ops_ocr.js.
bool isOfflineError(Object error) => error.toString().contains('sem-internet');
