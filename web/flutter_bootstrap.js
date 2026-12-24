{{flutter_js}}
{{flutter_build_config}}

// Flutter's own service worker only removes others, so it is not registered.
// qr_ops_sw.js takes care of opening without a connection.
_flutter.loader.load();
