enum TopicWheel { animals, birds, fish, plants, notes }

extension TopicWheelInfo on TopicWheel {
  String get label => switch (this) {
        TopicWheel.animals => 'Animals',
        TopicWheel.birds => 'Birds',
        TopicWheel.fish => 'Fish',
        TopicWheel.plants => 'Plants',
        TopicWheel.notes => 'My Notes',
      };
}

class WheelNote {
  const WheelNote({
    required this.id,
    required this.wheel,
    required this.title,
    required this.body,
    this.tags = '',
    this.isCustom = false,
  });

  final String id;
  final TopicWheel wheel;
  final String title;
  final String body;
  final String tags;
  final bool isCustom;

  Map<String, dynamic> toJson() => {
        'id': id,
        'wheel': wheel.name,
        'title': title,
        'body': body,
        'tags': tags,
        'isCustom': isCustom,
      };

  factory WheelNote.fromJson(Map<String, dynamic> json) {
    final wName = (json['wheel'] as String?) ?? 'notes';
    final wheel = TopicWheel.values.firstWhere(
      (e) => e.name == wName,
      orElse: () => TopicWheel.notes,
    );
    return WheelNote(
      id: (json['id'] as String?) ?? '',
      wheel: wheel,
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      tags: (json['tags'] as String?) ?? '',
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }
}

class WheelScore {
  const WheelScore({
    required this.wheel,
    required this.score,
    required this.pct,
  });

  final TopicWheel wheel;
  final double score;
  final int pct;

  Map<String, dynamic> toJson() => {
        'wheel': wheel.name,
        'score': score,
        'pct': pct,
      };

  factory WheelScore.fromJson(Map<String, dynamic> json) {
    final wName = (json['wheel'] as String?) ?? 'notes';
    final wheel = TopicWheel.values.firstWhere(
      (e) => e.name == wName,
      orElse: () => TopicWheel.notes,
    );
    return WheelScore(
      wheel: wheel,
      score: ((json['score'] as num?) ?? 0).toDouble(),
      pct: ((json['pct'] as num?) ?? 0).toInt(),
    );
  }
}

class WheelSteerResult {
  const WheelSteerResult({
    required this.hit,
    required this.notes,
    required this.scores,
  });

  final bool hit;
  final List<WheelNote> notes;
  final List<WheelScore> scores;

  List<String> get chosenLabels =>
      scores.where((s) => s.score > 0).map((s) => s.wheel.label).toList();

  Map<String, dynamic> toJson() => {
        'hit': hit,
        'notes': notes.map((n) => n.toJson()).toList(),
        'scores': scores.map((s) => s.toJson()).toList(),
      };

  factory WheelSteerResult.fromJson(Map<String, dynamic> json) {
    final rawNotes = (json['notes'] as List?) ?? const [];
    final rawScores = (json['scores'] as List?) ?? const [];
    return WheelSteerResult(
      hit: (json['hit'] as bool?) ?? false,
      notes: rawNotes
          .whereType<Map>()
          .map((m) => WheelNote.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      scores: rawScores
          .whereType<Map>()
          .map((m) => WheelScore.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
    );
  }

  static const empty = WheelSteerResult(hit: false, notes: [], scores: []);
}
