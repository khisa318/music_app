import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _layoutDirectionChannel = MethodChannel(
  'com.khisa318.musiX/layout_direction',
);

Future<bool> isSystemRtlForced() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await _layoutDirectionChannel.invokeMethod<bool>('isRtlForced') ??
        false;
  } catch (_) {
    return false;
  }
}
