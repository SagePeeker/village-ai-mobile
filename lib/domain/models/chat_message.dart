import 'wheel_note.dart';

enum LaneKind { cache, tool, fast, smart }

extension LaneKindLabel on LaneKind {
  String get shortLabel => switch (this) {
        LaneKind.cache => 'Saved Memory',
        LaneKind.tool => 'Free Helper',
        LaneKind.fast => 'Fast Brain',
        LaneKind.smart => 'Smart Brain',
      };
}

class XRayTrace {
  const XRayTrace({
    required this.prompt,
    required this.lane,
    required this.modelName,
    required this.reason,
    required this.complexityScore,
    required this.swappedMidChat,
    required this.cacheNote,
    required this.toolNote,
    required this.steer,
    required this.firstWordMs,
    required this.totalMs,
    this.tokensPerSecond,
    this.ramSnapshotMb,
  });

  final String prompt;
  final LaneKind lane;
  final String modelName;
  final String reason;
  final double complexityScore;
  final bool swappedMidChat;
  final String cacheNote;
  final String toolNote;
  final WheelSteerResult steer;
  final int firstWordMs;
  final int totalMs;
  final double? tokensPerSecond;
  final int? ramSnapshotMb;

  Map<String, dynamic> toJson() => {
        'prompt': prompt,
        'lane': lane.name,
        'modelName': modelName,
        'reason': reason,
        'complexityScore': complexityScore,
        'swappedMidChat': swappedMidChat,
        'cacheNote': cacheNote,
        'toolNote': toolNote,
        'steer': steer.toJson(),
        'firstWordMs': firstWordMs,
        'totalMs': totalMs,
        'tokensPerSecond': tokensPerSecond,
        'ramSnapshotMb': ramSnapshotMb,
      };

  factory XRayTrace.fromJson(Map<String, dynamic> json) {
    final laneName = (json['lane'] as String?) ?? 'fast';
    final lane = LaneKind.values.firstWhere(
      (e) => e.name == laneName,
      orElse: () => LaneKind.fast,
    );
    final rawSteer = json['steer'];
    return XRayTrace(
      prompt: (json['prompt'] as String?) ?? '',
      lane: lane,
      modelName: (json['modelName'] as String?) ?? '',
      reason: (json['reason'] as String?) ?? '',
      complexityScore: ((json['complexityScore'] as num?) ?? 0).toDouble(),
      swappedMidChat: (json['swappedMidChat'] as bool?) ?? false,
      cacheNote: (json['cacheNote'] as String?) ?? '',
      toolNote: (json['toolNote'] as String?) ?? '',
      steer: rawSteer is Map
          ? WheelSteerResult.fromJson(Map<String, dynamic>.from(rawSteer))
          : WheelSteerResult.empty,
      firstWordMs: ((json['firstWordMs'] as num?) ?? 0).toInt(),
      totalMs: ((json['totalMs'] as num?) ?? 0).toInt(),
      tokensPerSecond: (json['tokensPerSecond'] as num?)?.toDouble(),
      ramSnapshotMb: (json['ramSnapshotMb'] as num?)?.toInt(),
    );
  }
}

class ChatItem {
  const ChatItem({
    required this.id,
    required this.isUser,
    required this.text,
    this.thinking = '',
    this.xray,
    this.isStreaming = false,
    this.feedbackGiven,
    this.createdAtMs = 0,
  });

  final String id;
  final bool isUser;
  final String text;
  final String thinking;
  final XRayTrace? xray;
  final bool isStreaming;
  final String? feedbackGiven;
  final int createdAtMs;

  ChatItem copyWith({
    String? text,
    String? thinking,
    XRayTrace? xray,
    bool? isStreaming,
    String? feedbackGiven,
  }) =>
      ChatItem(
        id: id,
        isUser: isUser,
        text: text ?? this.text,
        thinking: thinking ?? this.thinking,
        xray: xray ?? this.xray,
        isStreaming: isStreaming ?? this.isStreaming,
        feedbackGiven: feedbackGiven ?? this.feedbackGiven,
        createdAtMs: createdAtMs,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'thinking': thinking,
        'xray': xray?.toJson(),
        'feedbackGiven': feedbackGiven,
        'createdAtMs': createdAtMs,
      };

  factory ChatItem.fromJson(Map<String, dynamic> json) {
    final rawXray = json['xray'];
    return ChatItem(
      id: (json['id'] as String?) ?? 'm_${DateTime.now().microsecondsSinceEpoch}',
      isUser: (json['isUser'] as bool?) ?? false,
      text: (json['text'] as String?) ?? '',
      thinking: (json['thinking'] as String?) ?? '',
      xray: rawXray is Map
          ? XRayTrace.fromJson(Map<String, dynamic>.from(rawXray))
          : null,
      isStreaming: false,
      feedbackGiven: json['feedbackGiven'] as String?,
      createdAtMs: ((json['createdAtMs'] as num?) ?? 0).toInt(),
    );
  }
}
