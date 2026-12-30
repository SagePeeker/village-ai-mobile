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

  static const empty = WheelSteerResult(hit: false, notes: [], scores: []);
}
