import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/wheel_note.dart';

/// 5 local Topic Wheels (Animals, Birds, Fish, Plants, My Notes) + BM25 Steering Wheel.
/// Everything stays strictly on-device in SharedPreferences.
class TopicWheelsStore {
  static const String _prefsKey = 'village_custom_notes_v1';

  static final RegExp _tokRe = RegExp(r'[a-z0-9]+');
  static const Set<String> _stops = {
    'a', 'an', 'and', 'are', 'as', 'at', 'be', 'by', 'can', 'do', 'does',
    'for', 'from', 'get', 'how', 'i', 'in', 'is', 'it', 'like', 'me', 'of',
    'on', 'or', 'out', 'show', 'that', 'the', 'this', 'to', 'what', 'which',
    'why', 'with', 'would', 'you', 'your', 'my',
  };

  static const List<WheelNote> _seedNotes = [
    WheelNote(
      id: 'seed_ant',
      wheel: TopicWheel.animals,
      title: 'Ant',
      body: 'Ants are tiny six-legged land insects that live in colonies and lift many times their own body weight.',
      tags: 'land insect colony',
    ),
    WheelNote(
      id: 'seed_hippo',
      wheel: TopicWheel.animals,
      title: 'Hippopotamus',
      body: 'Hippopotamuses are heavy semi-aquatic mammals that walk on land and stay submerged in rivers to stay cool.',
      tags: 'land river mammal water',
    ),
    WheelNote(
      id: 'seed_cheetah',
      wheel: TopicWheel.animals,
      title: 'Cheetah',
      body: 'Cheetahs are the fastest land mammals, reaching short sprints over 100 km/h.',
      tags: 'land mammal fast speed',
    ),
    WheelNote(
      id: 'seed_penguin',
      wheel: TopicWheel.birds,
      title: 'Penguin',
      body: 'Penguins are flightless birds with dense bones and flipper-like wings built for fast swimming and catching fish in cold water.',
      tags: 'bird flightless swim fish water',
    ),
    WheelNote(
      id: 'seed_ostrich',
      wheel: TopicWheel.birds,
      title: 'Ostrich',
      body: 'Ostriches are large flightless birds with strong legs that run fast on land instead of flying.',
      tags: 'bird flightless land run',
    ),
    WheelNote(
      id: 'seed_eagle',
      wheel: TopicWheel.birds,
      title: 'Eagle',
      body: 'Eagles are soaring birds of prey with broad wings and sharp eyesight for spotting movement from high above.',
      tags: 'bird fly sky',
    ),
    WheelNote(
      id: 'seed_salmon',
      wheel: TopicWheel.fish,
      title: 'Salmon',
      body: 'Salmon are fish with streamlined fins that swim from oceans upstream in rivers to lay eggs.',
      tags: 'fish swim river water',
    ),
    WheelNote(
      id: 'seed_shark',
      wheel: TopicWheel.fish,
      title: 'Shark',
      body: 'Sharks are cartilaginous fish with replaceable rows of teeth and sharp senses in ocean water.',
      tags: 'fish ocean swim',
    ),
    WheelNote(
      id: 'seed_flytrap',
      wheel: TopicWheel.plants,
      title: 'Venus flytrap',
      body: 'The Venus flytrap is a carnivorous plant whose hinged leaves snap shut to catch insects in poor soil.',
      tags: 'plant insect leaves',
    ),
    WheelNote(
      id: 'seed_oak',
      wheel: TopicWheel.plants,
      title: 'Oak tree',
      body: 'Oak trees are deep-rooted hardwood plants with broad leaves that produce acorns.',
      tags: 'plant tree roots acorns',
    ),
    WheelNote(
      id: 'seed_return',
      wheel: TopicWheel.notes,
      title: 'Example: Return policy',
      body: 'Unused items can be returned within 30 days of delivery with the receipt ID.',
      tags: 'return refund policy receipt',
    ),
  ];

  final List<WheelNote> _customNotes = [];

  List<WheelNote> get allNotes => [..._seedNotes, ..._customNotes];

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List<dynamic>;
      _customNotes
        ..clear()
        ..addAll(
          list
              .whereType<Map<String, dynamic>>()
              .map(WheelNote.fromJson)
              .where((n) => n.id.isNotEmpty),
        );
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(_customNotes.map((n) => n.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<WheelNote> addNote({
    required TopicWheel wheel,
    required String title,
    required String body,
    String tags = '',
  }) async {
    final note = WheelNote(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      wheel: wheel,
      title: title.trim(),
      body: body.trim(),
      tags: tags.trim(),
      isCustom: true,
    );
    _customNotes.insert(0, note);
    await _save();
    return note;
  }

  Future<bool> deleteNote(String id) async {
    final before = _customNotes.length;
    _customNotes.removeWhere((n) => n.id == id && n.isCustom);
    final changed = _customNotes.length != before;
    if (changed) await _save();
    return changed;
  }

  List<String> _tokenize(String text) {
    final raw = _tokRe.allMatches(text.toLowerCase()).map((m) => m.group(0)!);
    final filtered = raw.where((t) => !_stops.contains(t) && t.length > 1).toList();
    return filtered;
  }

  /// Strict Okapi BM25 Steering Wheel (zero stray noise on unrelated chats or puzzles).
  WheelSteerResult steer(String prompt, {int topK = 3}) {
    final qTokens = _tokenize(prompt);
    if (qTokens.isEmpty) return WheelSteerResult.empty;

    final docs = allNotes;
    final nDocs = docs.length;
    final docCounts = <Map<String, int>>[];
    final docLens = <int>[];
    final df = <String, int>{};

    for (final note in docs) {
      final toks = _tokenize('${note.title} ${note.body} ${note.tags}');
      final counts = <String, int>{};
      for (final t in toks) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
      docCounts.add(counts);
      docLens.add(toks.length);
      for (final t in counts.keys) {
        df[t] = (df[t] ?? 0) + 1;
      }
    }

    final avgLen = nDocs == 0 ? 1.0 : docLens.reduce((a, b) => a + b) / nDocs;
    final qSet = qTokens.toSet();
    final scored = <({double score, WheelNote note})>[];
    const k1 = 1.2;
    const b = 0.75;

    for (var i = 0; i < nDocs; i++) {
      final rec = docs[i];
      final counts = docCounts[i];
      final dlen = docLens[i];
      var s = 0.0;
      for (final tok in qTokens) {
        final tf = counts[tok] ?? 0;
        if (tf == 0) continue;
        final docFreq = df[tok] ?? 1;
        final idf = math.log((nDocs - docFreq + 0.5) / (docFreq + 0.5) + 1.0);
        final denom = tf + k1 * (1.0 - b + b * (dlen / math.max(avgLen, 1e-6)));
        s += idf * ((tf * (k1 + 1.0)) / math.max(denom, 1e-6));
      }
      final titleToks = _tokenize(rec.title);
      if (titleToks.any(qSet.contains)) {
        s += 0.8;
      }
      if (s > 0) scored.add((score: s, note: rec));
    }

    if (scored.isEmpty) return WheelSteerResult.empty;
    scored.sort((a, b) => b.score.compareTo(a.score));

    final topScore = scored.first.score;
    final minScore = math.max(1.85, topScore * 0.55);
    final strong = scored.where((e) => e.score >= minScore).take(topK).toList();
    if (strong.isEmpty) return WheelSteerResult.empty;

    final perWheel = <TopicWheel, double>{
      for (final w in TopicWheel.values) w: 0.0,
    };
    for (final hit in strong) {
      perWheel[hit.note.wheel] = math.max(perWheel[hit.note.wheel]!, hit.score);
    }
    final maxW = perWheel.values.reduce(math.max);
    final scores = TopicWheel.values
        .map(
          (w) => WheelScore(
            wheel: w,
            score: perWheel[w]!,
            pct: maxW > 0 ? ((perWheel[w]! / maxW) * 100).round() : 0,
          ),
        )
        .toList();
    return WheelSteerResult(
      hit: true,
      notes: strong.map((e) => e.note).toList(),
      scores: scores,
    );
  }
}
