class SimilarCacheHit {
  const SimilarCacheHit({
    required this.answer,
    required this.modelName,
    required this.matchedPrompt,
    required this.similarity,
    required this.isExact,
  });

  final String answer;
  final String modelName;
  final String matchedPrompt;
  final double similarity;
  final bool isExact;
}

class _CacheEntry {
  _CacheEntry({
    required this.prompt,
    required this.normExact,
    required this.tokens,
    required this.nums,
    required this.negs,
    required this.answer,
    required this.modelName,
    required this.roleKey,
  });

  final String prompt;
  final String normExact;
  final Set<String> tokens;
  final String nums;
  final Set<String> negs;
  final String answer;
  final String modelName;
  final String roleKey;
}

/// On-device repeat cache: exact match + safe near-match (guards numbers & negations).
class SafeSimilarCache {
  SafeSimilarCache({this.maxEntries = 128, this.threshold = 0.78});

  final int maxEntries;
  final double threshold;
  final List<_CacheEntry> _entries = [];

  static final RegExp _tokRe = RegExp(r'[a-z0-9]+');
  static final RegExp _numRe = RegExp(r'\d+(?:\.\d+)?');
  static const Set<String> _stops = {
    'a', 'an', 'and', 'are', 'as', 'at', 'be', 'by', 'can', 'do', 'does',
    'for', 'from', 'get', 'how', 'i', 'in', 'is', 'it', 'like', 'me', 'of',
    'on', 'or', 'out', 'show', 'that', 'the', 'this', 'to', 'what', 'which',
    'why', 'with', 'would',
  };
  static const Set<String> _negs = {
    'no', 'not', 'never', 'without', 'except', 'unless', 'dont', 'cant', 'wont', 'isnt',
  };

  String _exactNorm(String s) => s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

  Set<String> _contentTokens(String s) {
    final raw = _tokRe.allMatches(s.toLowerCase().replaceAll("'", '')).map((m) => m.group(0)!);
    final out = <String>{};
    for (var t in raw) {
      if (_stops.contains(t) || t.length <= 1) continue;
      if (t.length > 4 && t.endsWith('s') && !t.endsWith('ss') && !t.endsWith('is') && !t.endsWith('us')) {
        t = t.substring(0, t.length - 1);
      }
      out.add(t);
    }
    return out;
  }

  String _numSig(String s) => _numRe.allMatches(s).map((m) => m.group(0)!).join('|');

  Set<String> _negSig(String s) => _tokRe
      .allMatches(s.toLowerCase().replaceAll("'", ''))
      .map((m) => m.group(0)!)
      .where(_negs.contains)
      .toSet();

  SimilarCacheHit? get(String prompt, {required String roleKey}) {
    final exact = _exactNorm(prompt);
    for (final e in _entries.reversed) {
      if (e.roleKey == roleKey && e.normExact == exact) {
        return SimilarCacheHit(
          answer: e.answer,
          modelName: e.modelName,
          matchedPrompt: e.prompt,
          similarity: 1.0,
          isExact: true,
        );
      }
    }

    final qToks = _contentTokens(prompt);
    if (qToks.length < 3) return null;
    final qNums = _numSig(prompt);
    final qNegs = _negSig(prompt);

    SimilarCacheHit? best;
    for (final e in _entries.reversed) {
      if (e.roleKey != roleKey) continue;
      if (e.nums != qNums) continue;
      if (e.negs.length != qNegs.length || !e.negs.containsAll(qNegs)) continue;
      final inter = qToks.intersection(e.tokens).length;
      final union = qToks.union(e.tokens).length;
      if (union == 0) continue;
      final sim = inter / union;
      if (sim >= threshold && (best == null || sim > best.similarity)) {
        best = SimilarCacheHit(
          answer: e.answer,
          modelName: e.modelName,
          matchedPrompt: e.prompt,
          similarity: double.parse(sim.toStringAsFixed(2)),
          isExact: false,
        );
      }
    }
    return best;
  }

  void put({
    required String prompt,
    required String answer,
    required String modelName,
    required String roleKey,
  }) {
    if (answer.trim().isEmpty) return;
    _entries.add(
      _CacheEntry(
        prompt: prompt,
        normExact: _exactNorm(prompt),
        tokens: _contentTokens(prompt),
        nums: _numSig(prompt),
        negs: _negSig(prompt),
        answer: answer,
        modelName: modelName,
        roleKey: roleKey,
      ),
    );
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
  }

  void clear() => _entries.clear();
}
