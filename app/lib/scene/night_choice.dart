import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'palette.dart';

/// Which night it is. Each time the app opens, one at random, never the
/// one it was left on; coming back after [awhile] away counts as opening
/// it. Tapping the moon moves on to the next one.
class NightChoice {
  NightChoice._(this._prefs, this._random, this._clock, this._tonight);

  /// Kept only while the app is open (tests): [first], until the moon is
  /// tapped. With a [random], a new one after [awhile] away.
  NightChoice.memory({Night? first, Random? random, DateTime Function()? clock})
    : this._(null, random, clock ?? DateTime.now, first ?? nights.first);

  /// Opens on a night at random, not the one the app was left on last time.
  static Future<NightChoice> open({
    Random? random,
    DateTime Function()? clock,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final c = NightChoice._(
      prefs,
      random ?? Random(),
      clock ?? DateTime.now,
      nights.first,
    );
    c._fresh(prefs.getString(_key));
    return c;
  }

  static const _key = 'night';

  /// Away this long, coming back is opening the app again.
  static const awhile = Duration(minutes: 30);

  final SharedPreferences? _prefs;
  final Random? _random;
  final DateTime Function() _clock;
  Night _tonight;
  DateTime? _leftAt;

  Night get tonight => _tonight;

  /// The next night after tonight's.
  Night next() {
    final i = nights.indexWhere((n) => n.id == _tonight.id);
    _keep(nights[(i + 1) % nights.length]);
    return _tonight;
  }

  /// The app went into the background.
  void left() => _leftAt ??= _clock();

  /// The app came back: after [awhile] away, a new night.
  Night back() {
    final at = _leftAt;
    _leftAt = null;
    if (at != null && _clock().difference(at) >= awhile) _fresh(_tonight.id);
    return _tonight;
  }

  /// Any night but [lastId]'s, at random.
  void _fresh(String? lastId) {
    final r = _random;
    if (r == null) return;
    final others = [
      for (final n in nights)
        if (n.id != lastId) n,
    ];
    _keep(others[r.nextInt(others.length)]);
  }

  void _keep(Night n) {
    _tonight = n;
    _prefs?.setString(_key, n.id);
  }
}
