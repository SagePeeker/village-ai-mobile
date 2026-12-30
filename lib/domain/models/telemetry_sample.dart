import 'chat_message.dart';

class TelemetrySample {
  const TelemetrySample({
    required this.timestampMs,
    required this.lane,
    required this.modelShortName,
    required this.firstWordMs,
    required this.totalMs,
    required this.swappedMidChat,
    this.tokensPerSecond,
    this.ramFreeMb,
  });

  final int timestampMs;
  final LaneKind lane;
  final String modelShortName;
  final int firstWordMs;
  final int totalMs;
  final bool swappedMidChat;
  final double? tokensPerSecond;
  final int? ramFreeMb;

  bool get isAiTurn => lane == LaneKind.fast || lane == LaneKind.smart;

  Map<String, dynamic> toJson() => {
        't': timestampMs,
        'lane': lane.name,
        'm': modelShortName,
        'fw': firstWordMs,
        'tot': totalMs,
        'sw': swappedMidChat,
        'tps': tokensPerSecond,
        'ram': ramFreeMb,
      };

  factory TelemetrySample.fromJson(Map<String, dynamic> json) {
    final laneName = (json['lane'] as String?) ?? 'fast';
    final lane = LaneKind.values.firstWhere(
      (e) => e.name == laneName,
      orElse: () => LaneKind.fast,
    );
    return TelemetrySample(
      timestampMs: ((json['t'] as num?) ?? 0).toInt(),
      lane: lane,
      modelShortName: (json['m'] as String?) ?? 'Model',
      firstWordMs: ((json['fw'] as num?) ?? 0).toInt(),
      totalMs: ((json['tot'] as num?) ?? 0).toInt(),
      swappedMidChat: (json['sw'] as bool?) ?? false,
      tokensPerSecond: (json['tps'] as num?)?.toDouble(),
      ramFreeMb: (json['ram'] as num?)?.toInt(),
    );
  }
}

class ModelSpeedSummary {
  const ModelSpeedSummary({
    required this.label,
    required this.avgTokPerSec,
    required this.avgFirstWordMs,
    required this.turns,
    this.ramHintMb,
    this.note,
  });

  final String label;
  final double avgTokPerSec;
  final int avgFirstWordMs;
  final int turns;
  final int? ramHintMb;
  final String? note;
}

/// Real measured Linux lab reference numbers (llama-server v1.2.0-dev build 13368,
/// -c 2048 -t 4 --jinja, thinking off) shown ONLY when user toggles Lab Reference.
const List<ModelSpeedSummary> kLabReferenceBenchmarks = [
  ModelSpeedSummary(
    label: 'LFM3 1.7B',
    avgTokPerSec: 18.2,
    avgFirstWordMs: 624,
    turns: 2,
    ramHintMb: 1867,
    note: 'Fastest start · 1.02 GB file',
  ),
  ModelSpeedSummary(
    label: 'Bonsai 2B',
    avgTokPerSec: 15.2,
    avgFirstWordMs: 900,
    turns: 2,
    ramHintMb: 811,
    note: 'Lowest RAM · 522 MB file',
  ),
  ModelSpeedSummary(
    label: 'Bonsai 4B',
    avgTokPerSec: 7.1,
    avgFirstWordMs: 1400,
    turns: 2,
    ramHintMb: 1722,
    note: 'Best puzzle accuracy · 1.13 GB file',
  ),
];
