import 'package:flutter/services.dart';

/// The phone's vibration (MainActivity.kt on Android). Not touch feedback:
/// that is a light tick, and gone when the user turned haptics off.
class Buzz {
  Buzz._();

  static const _channel = MethodChannel('skogsra/buzz');

  /// The clock reached zero: two long buzzes, as an alarm's.
  static Future<void> sessionEnd() =>
      _buzz(const [0, 450, 220, 450], fallback: 2);

  /// [timings]: off, on, off, on… in milliseconds. Where there is no
  /// vibration of our own (iOS for now, tests): the system's, [fallback]
  /// times.
  static Future<void> _buzz(List<int> timings, {required int fallback}) async {
    try {
      await _channel.invokeMethod('buzz', {'timings': timings});
    } on MissingPluginException {
      await _system(fallback);
    } on PlatformException {
      await _system(fallback);
    }
  }

  static Future<void> _system(int times) async {
    for (var i = 0; i < times; i++) {
      if (i > 0) await Future.delayed(const Duration(milliseconds: 220));
      await HapticFeedback.vibrate();
    }
  }
}
