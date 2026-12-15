export 'platform_updater_stub.dart'
    if (dart.library.io) 'platform_updater_io.dart'
    if (dart.library.js_interop) 'platform_updater_web.dart';
