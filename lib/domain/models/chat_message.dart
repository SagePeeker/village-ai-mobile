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
}
