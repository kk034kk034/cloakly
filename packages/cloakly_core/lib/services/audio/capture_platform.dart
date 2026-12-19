import 'dart:io';

import 'package:flutter/foundation.dart';

/// Where meeting audio is captured. Tests override the providers instead of
/// depending on the host OS.
class CapturePlatform {
  static bool get isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);
}
