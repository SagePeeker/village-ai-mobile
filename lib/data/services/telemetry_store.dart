import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/chat_message.dart';
import '../../domain/models/telemetry_sample.dart';

/// Persists up to 60 real turn telemetry samples locally on the device.
class TelemetryStore {
  TelemetryStore({this.maxSamples = 60});

  static const _prefsKey = 'village_telemetry_v1';
  final int maxSamples;
  final List<TelemetrySample> _samples = [];

  List<TelemetrySample> get samples => List.unmodifiable(_samples);
  List<TelemetrySample> get aiSamples =>
      _samples.where((s) => s.isAiTurn && (s.tokensPerSecond ?? 0) > 0).toList();

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        _samples
          ..clear()
          ..addAll(
            list
                .whereType<Map>()
                .map((m) => TelemetrySample.fromJson(Map<String, dynamic>.from(m))),
          );
        if (_samples.length > maxSamples) {
          _samples.removeRange(0, _samples.length - maxSamples);
        }
      }
    } catch (_) {
      _samples.clear();
    }
  }

  Future<void> record(TelemetrySample sample) async {
    _samples.add(sample);
    if (_samples.length > maxSamples) {
      _samples.removeRange(0, _samples.length - maxSamples);
    }
    await _save();
  }

  Future<void> clear() async {
    _samples.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(_samples.map((s) => s.toJson()).toList()),
    );
  }

  double? get avgTokPerSec {
    final list = aiSamples;
    if (list.isEmpty) return null;
    final sum = list.fold<double>(0, (acc, s) => acc + (s.tokensPerSecond ?? 0));
    return sum / list.length;
  }

  double? get peakTokPerSec {
    final list = aiSamples;
    if (list.isEmpty) return null;
    return list
        .map((s) => s.tokensPerSecond ?? 0)
        .reduce((a, b) => a > b ? a : b);
  }

  int? get medianFirstWordMs {
    if (_samples.isEmpty) return null;
    final vals = _samples.map((s) => s.firstWordMs).toList()..sort();
    final mid = vals.length ~/ 2;
    if (vals.length.isOdd) return vals[mid];
    return ((vals[mid - 1] + vals[mid]) / 2).round();
  }

  int get totalSwaps => _samples.where((s) => s.swappedMidChat).length;

  int get freeHits => _samples
      .where((s) => s.lane == LaneKind.cache || s.lane == LaneKind.tool)
      .length;

  int get fastTurns => _samples.where((s) => s.lane == LaneKind.fast).length;

  int get smartTurns => _samples.where((s) => s.lane == LaneKind.smart).length;

  List<ModelSpeedSummary> get modelSummaries {
    final grouped = <String, List<TelemetrySample>>{};
    for (final s in aiSamples) {
      grouped.putIfAbsent(s.modelShortName, () => []).add(s);
    }
    final out = <ModelSpeedSummary>[];
    grouped.forEach((label, list) {
      final avgTps = list.fold<double>(0, (a, s) => a + (s.tokensPerSecond ?? 0)) / list.length;
      final avgFw = (list.fold<int>(0, (a, s) => a + s.firstWordMs) / list.length).round();
      out.add(
        ModelSpeedSummary(
          label: label,
          avgTokPerSec: double.parse(avgTps.toStringAsFixed(1)),
          avgFirstWordMs: avgFw,
          turns: list.length,
        ),
      );
    });
    out.sort((a, b) => b.avgTokPerSec.compareTo(a.avgTokPerSec));
    return out;
  }
}
