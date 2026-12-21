import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One recorded delay probe for a node, kept for the history curve.
@immutable
class LiliDelaySample {
  const LiliDelaySample({required this.timeMs, required this.delay});

  final int timeMs;
  final int delay;
}

/// Local-only node extras for the proxies page: favorite node names, the
/// last 24 hours of delay samples per node, and the auto-sample switch.
/// Everything is keyed by node name, so a subscription update that keeps a
/// name keeps its star and its curve.
class LiliNodeStore {
  LiliNodeStore._() {
    unawaited(ensureLoaded());
  }

  static final LiliNodeStore instance = LiliNodeStore._();

  static const _favoritesKey = 'lili.favoriteProxies';
  static const _historyKey = 'lili.delayHistory';
  static const _autoSampleKey = 'lili.delayAutoSample';
  static const _retentionMs = 24 * 60 * 60 * 1000;
  static const _maxSamplesPerNode = 300;

  final ValueNotifier<Set<String>> favorites = ValueNotifier(const {});
  final ValueNotifier<bool> autoSample = ValueNotifier(false);

  final Map<String, List<LiliDelaySample>> _history = {};
  Future<void>? _loading;
  Timer? _persistTimer;

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      favorites.value = Set.unmodifiable(
        prefs.getStringList(_favoritesKey) ?? const <String>[],
      );
      autoSample.value = prefs.getBool(_autoSampleKey) ?? false;
      final raw = prefs.getString(_historyKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final samples = <LiliDelaySample>[];
            if (entry.value is List) {
              for (final item in entry.value as List) {
                if (item is List && item.length >= 2) {
                  final timeMs = (item[0] as num?)?.toInt();
                  final delay = (item[1] as num?)?.toInt();
                  if (timeMs != null && delay != null && delay > 0) {
                    samples.add(LiliDelaySample(timeMs: timeMs, delay: delay));
                  }
                }
              }
            }
            if (samples.isNotEmpty) {
              final recorded = _history[entry.key];
              _history[entry.key] = recorded == null
                  ? samples
                  : ([...samples, ...recorded]
                      ..sort((a, b) => a.timeMs.compareTo(b.timeMs)));
            }
          }
        }
      }
      _prune(DateTime.now().millisecondsSinceEpoch);
    } catch (_) {
      // A corrupt local store must never block the proxies page.
    }
  }

  bool isFavorite(String proxyName) => favorites.value.contains(proxyName);

  Future<void> toggleFavorite(String proxyName) async {
    await ensureLoaded();
    final next = {...favorites.value};
    if (!next.remove(proxyName)) {
      next.add(proxyName);
    }
    favorites.value = Set.unmodifiable(next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_favoritesKey, next.toList()..sort());
    } catch (_) {}
  }

  Future<void> setAutoSample(bool value) async {
    await ensureLoaded();
    autoSample.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_autoSampleKey, value);
    } catch (_) {}
  }

  /// Records one successful probe. Failures (delay <= 0) are skipped: the
  /// curve plots latency, and a timeout has no honest height.
  void recordDelay(String proxyName, int delay) {
    if (proxyName.isEmpty || delay <= 0) {
      return;
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final samples = _history.putIfAbsent(proxyName, () => []);
    samples.add(LiliDelaySample(timeMs: nowMs, delay: delay));
    _pruneNode(samples, nowMs);
    _schedulePersist();
  }

  List<LiliDelaySample> historyOf(String proxyName) {
    final samples = _history[proxyName];
    if (samples == null) {
      return const [];
    }
    _pruneNode(samples, DateTime.now().millisecondsSinceEpoch);
    return List.unmodifiable(samples);
  }

  void _prune(int nowMs) {
    _history.removeWhere((_, samples) {
      _pruneNode(samples, nowMs);
      return samples.isEmpty;
    });
  }

  void _pruneNode(List<LiliDelaySample> samples, int nowMs) {
    samples.removeWhere((sample) => nowMs - sample.timeMs > _retentionMs);
    if (samples.length > _maxSamplesPerNode) {
      samples.removeRange(0, samples.length - _maxSamplesPerNode);
    }
  }

  /// A full-group test lands dozens of probes at once; write once after.
  void _schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(seconds: 2), () {
      unawaited(_persistHistory());
    });
  }

  Future<void> _persistHistory() async {
    try {
      _prune(DateTime.now().millisecondsSinceEpoch);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _historyKey,
        jsonEncode({
          for (final entry in _history.entries)
            entry.key: [
              for (final sample in entry.value) [sample.timeMs, sample.delay],
            ],
        }),
      );
    } catch (_) {}
  }
}
