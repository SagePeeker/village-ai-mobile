import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';

/// On-device learned complexity router (de-biased against message length).
/// Decides Fast Brain vs Smart Brain in < 1 ms and learns permanently from user feedback.
class ComplexityRouter {
  ComplexityRouter({this.threshold = 0.50}) {
    _seedStarterCalibration();
  }

  static const int _nBuckets = 256;
  static const String _prefsKey = 'village_router_state_v1';

  final double threshold;
  double _bias = -0.35;
  final Map<String, double> _weights = {};
  int feedbackUpdates = 0;

  static final RegExp _tokenRe = RegExp(r"[a-z0-9']+");
  static final RegExp _logicRe = RegExp(
    r'\b(if|only|wrong|labeled|label|box|boxes|puzzle|riddle|prove|contradict|always|never|neither|both|twice|once|every|must|impossible|figure\s+out|which\s+one|both\s+at\s+once|race|deadlock|crash|fails|losing|losing|except|unless)\b',
    caseSensitive: false,
  );
  static final RegExp _stepRe = RegExp(
    r'\b(step\s+by\s+step|explain\s+why|compare|trade[- ]?offs?|plan|strategy|schedule|budget|analyze|design|architect|debug|refactor|fix\s+this|algorithm|equation|derive|proof|sql|regex|python|javascript|kotlin|dart|code|function|program)\b',
    caseSensitive: false,
  );
  static final RegExp _easyRe = RegExp(
    r'^\s*(hi|hello|hey|yo|sup|good\s+(morning|afternoon|evening|night)|thanks|thank\s+you|ok|okay|cool|nice|yes|no|bye|tell\s+me\s+a\s+joke|fun\s+fact)\b',
    caseSensitive: false,
  );

  void _seedStarterCalibration() {
    // Disjoint starter examples covering easy chats (incl. long polite ones) & tricky short/everyday ones.
    const easy = [
      'hi there',
      'hello how are you today',
      'thank you so much for your help earlier I really appreciate it',
      'good morning can you please say hello and wish me a great day',
      'tell me one short fun fact about ants',
      'what color is the sky on a clear sunny afternoon',
      'name three fruits that are yellow and sweet',
      'write a quick cheerful birthday wish for my friend sam',
      'which bird cannot fly and swims in cold ocean water',
      'could you please remind me what the capital of japan is',
      'give me a short hello message for my teammate',
      'translate good night into spanish please',
    ];
    const hard = [
      'debug why two threads overwrite the same counter',
      'write a python function to merge sorted intervals cleanly',
      'I have 3 boxes labeled apples oranges and mixed and every label is wrong which one box should I peek inside',
      'compare pros and cons of renting versus buying a car over five years',
      'plan a 3 day study schedule with tradeoffs for limited time',
      'my app works for one user yet breaks when two people save at once',
      'if A is older than B and C is younger than B who is oldest',
      'derive the formula and explain why it works step by step',
      'design a database schema for orders and refunds without duplicates',
      'optimize this slow loop and explain the memory tradeoff',
      'a bat and a ball cost 1.10 total and the bat costs 1 more than the ball how much is the ball',
      'why does ice float when solids are usually heavier than liquids',
    ];
    for (var epoch = 0; epoch < 6; epoch++) {
      for (final p in easy) {
        _trainStep(p, needsSmart: false, lr: 0.25);
      }
      for (final p in hard) {
        _trainStep(p, needsSmart: true, lr: 0.25);
      }
    }
    feedbackUpdates = 0;
  }

  double _sigmoid(double z) {
    final c = z.clamp(-18.0, 18.0);
    return 1.0 / (1.0 + math.exp(-c));
  }

  Map<String, double> _features(String prompt) {
    final f = <String, double>{};
    final low = prompt.toLowerCase();
    final tokens = _tokenRe.allMatches(low).map((m) => m.group(0)!).toList();

    for (final tok in tokens) {
      final b = 'u:${_hash(tok) % _nBuckets}';
      f[b] = (f[b] ?? 0.0) + 0.35;
    }
    for (var i = 0; i + 1 < tokens.length; i++) {
      final b = 'b:${_hash('${tokens[i]}_${tokens[i + 1]}') % _nBuckets}';
      f[b] = (f[b] ?? 0.0) + 0.45;
    }

    final logicHits = _logicRe.allMatches(low).length;
    final stepHits = _stepRe.allMatches(low).length;
    if (logicHits > 0) f['sig:logic'] = math.min(2.5, logicHits * 0.85);
    if (stepHits > 0) f['sig:step'] = math.min(2.5, stepHits * 1.15);
    if (prompt.contains('```') || prompt.contains('def ') || prompt.contains('class ')) {
      f['sig:code'] = 2.0;
    }
    if (RegExp(r'\?\s*\S').hasMatch(prompt) && '?'.allMatches(prompt).length >= 2) {
      f['sig:multi_q'] = 0.8;
    }
    if (RegExp(r'\b(yet|but|however|although|simultaneously|at once|even though)\b').hasMatch(low)) {
      f['sig:contrast'] = 0.9;
    }
    if (_easyRe.hasMatch(low) && logicHits == 0 && stepHits == 0) {
      f['sig:easy'] = 1.6;
    }
    return f;
  }

  int _hash(String s) {
    var h = 2166136261;
    for (var i = 0; i < s.length; i++) {
      h ^= s.codeUnitAt(i);
      h = (h * 16777619) & 0x7fffffff;
    }
    return h;
  }

  double score(String prompt) {
    final f = _features(prompt);
    var z = _bias;
    f.forEach((k, v) => z += (_weights[k] ?? 0.0) * v);
    return double.parse(_sigmoid(z).toStringAsFixed(3));
  }

  bool needsSmartBrain(String prompt) => score(prompt) >= threshold;

  void _trainStep(String prompt, {required bool needsSmart, double lr = 0.35}) {
    final f = _features(prompt);
    final y = needsSmart ? 1.0 : 0.0;
    var z = _bias;
    f.forEach((k, v) => z += (_weights[k] ?? 0.0) * v);
    final err = y - _sigmoid(z);
    _bias += lr * 0.4 * err;
    f.forEach((k, v) {
      _weights[k] = (_weights[k] ?? 0.0) * 0.998 + lr * err * v;
    });
  }

  /// Teach the router live from user feedback ("Needed Smart Brain" or "Fast was enough").
  Future<({double before, double after})> update(
    String prompt, {
    required bool needsSmart,
    int repeat = 3,
    bool persist = true,
  }) async {
    final before = score(prompt);
    for (var i = 0; i < repeat; i++) {
      _trainStep(prompt, needsSmart: needsSmart, lr: 0.42);
    }
    feedbackUpdates++;
    final after = score(prompt);
    if (persist) await save();
    return (before: before, after: after);
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _bias = (map['bias'] as num?)?.toDouble() ?? _bias;
      feedbackUpdates = (map['updates'] as num?)?.toInt() ?? 0;
      final w = map['weights'] as Map<String, dynamic>?;
      if (w != null) {
        _weights
          ..clear()
          ..addAll(w.map((k, v) => MapEntry(k, (v as num).toDouble())));
      }
    } catch (_) {
      // Keep starter calibration on corrupted prefs.
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'bias': _bias,
          'updates': feedbackUpdates,
          'weights': _weights,
        }),
      );
    } catch (_) {}
  }

  Future<void> reset() async {
    _bias = -0.35;
    _weights.clear();
    feedbackUpdates = 0;
    _seedStarterCalibration();
    await save();
  }
}
