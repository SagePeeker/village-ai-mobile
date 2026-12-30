import 'dart:math' as math;

class FreeHelperHit {
  const FreeHelperHit({required this.toolName, required this.answer});
  final String toolName;
  final String answer;
}

/// Pure-Dart zero-RAM, zero-hallucination deterministic helpers:
/// 1. Safe recursive-descent math & percentage solver (NO eval!)
/// 2. Classic exact multi-step apple checklist filter demo
class FreeHelperTool {
  static final RegExp _pctRe = RegExp(
    r'^\s*(?:calculate|compute|what\s+is|find)?\s*(\d+(?:\.\d+)?)\s*%\s+of\s+[\$₹€£]?([\d,]+(?:\.\d+)?)\s*\??\s*$',
    caseSensitive: false,
  );

  static final RegExp _calcPrefixRe = RegExp(
    r'^\s*(?:calculate|compute|eval|what\s+is|solve)?\s*[:=]?\s*([0-9\s.+\-*/()%^,×÷a-zA-Z_]+?)\s*\??\s*$',
    caseSensitive: false,
  );

  static final RegExp _strictExprRe = RegExp(
    r'^(?:[0-9\s.+\-*/(),×÷^]|\b(?:abs|round|min|max|sqrt|ceil|floor)\b)+$',
    caseSensitive: false,
  );

  static final RegExp _safeFuncNameRe = RegExp(
    r'\b(?:abs|round|min|max|sqrt|ceil|floor)\s*\(',
    caseSensitive: false,
  );

  static final List<Map<String, dynamic>> _apples = [
    {'id': 'A01', 'color': 'red', 'origin': 'Afghan', 'weight_g': 182},
    {'id': 'A02', 'color': 'red', 'origin': 'Kashmiri', 'weight_g': 175},
    {'id': 'A03', 'color': 'red', 'origin': 'Washington', 'weight_g': 190},
    {'id': 'A04', 'color': 'green', 'origin': 'Afghan', 'weight_g': 168},
    {'id': 'A05', 'color': 'green', 'origin': 'Shimla', 'weight_g': 160},
    {'id': 'A06', 'color': 'yellow', 'origin': 'Kashmiri', 'weight_g': 170},
    {'id': 'A07', 'color': 'green', 'origin': 'Washington', 'weight_g': 185},
    {'id': 'A08', 'color': 'yellow', 'origin': 'Afghan', 'weight_g': 164},
    {'id': 'A09', 'color': 'green', 'origin': 'Shimla', 'weight_g': 158},
    {'id': 'A10', 'color': 'yellow', 'origin': 'Washington', 'weight_g': 179},
  ];

  static FreeHelperHit? match(String prompt) {
    final pct = _pctRe.firstMatch(prompt);
    if (pct != null) {
      final rate = double.tryParse(pct.group(1)!);
      final base = double.tryParse(pct.group(2)!.replaceAll(',', ''));
      if (rate != null && base != null) {
        final res = (rate / 100.0) * base;
        return FreeHelperHit(
          toolName: 'Safe Math',
          answer: '${_fmt(rate)}% of ${_fmt(base)} = **${_fmt(res)}**',
        );
      }
    }

    final checklistHit = _tryAppleChecklist(prompt);
    if (checklistHit != null) return checklistHit;

    final cm = _calcPrefixRe.firstMatch(prompt);
    if (cm != null) {
      final expr = cm.group(1)!.trim();
      if (_strictExprRe.hasMatch(expr) &&
          RegExp(r'[+\-*/×÷^(]').hasMatch(expr) &&
          (!RegExp(r'[a-zA-Z]').hasMatch(expr) || _safeFuncNameRe.hasMatch(expr))) {
        final val = evalSafe(expr);
        if (val != null && val.isFinite) {
          return FreeHelperHit(
            toolName: 'Safe Math',
            answer: '$expr = **${_fmt(val)}**',
          );
        }
      }
    }
    return null;
  }

  static FreeHelperHit? _tryAppleChecklist(String prompt) {
    final low = prompt.toLowerCase();
    if (!low.contains('apple')) return null;
    if (!RegExp(r'\b(find|count|show|list|pick|how\s+many)\b').hasMatch(low)) {
      return null;
    }
    String? color;
    for (final c in ['red', 'green', 'yellow']) {
      if (RegExp('\\b$c\\b').hasMatch(low)) {
        color = c;
        break;
      }
    }
    String? origin;
    for (final o in ['afghan', 'kashmiri', 'washington', 'shimla']) {
      if (RegExp('\\b$o\\b').hasMatch(low)) {
        origin = o;
        break;
      }
    }
    if (color == null && origin == null) return null;

    var cur = List<Map<String, dynamic>>.from(_apples);
    final steps = <String>['Start: ${cur.length} apples'];
    if (color != null) {
      cur = cur.where((a) => a['color'] == color).toList();
      steps.add('$color: ${cur.length}');
    }
    if (origin != null) {
      cur = cur
          .where((a) => (a['origin'] as String).toLowerCase() == origin)
          .toList();
      steps.add('${origin[0].toUpperCase()}${origin.substring(1)}: ${cur.length}');
    }
    final picked = cur.map((a) => '${a['id']} (${a['color']} ${a['origin']}, ${a['weight_g']}g)').join(', ');
    return FreeHelperHit(
      toolName: 'Exact Checklist',
      answer:
          'Checked step by step:\n${steps.join(' → ')}\n${cur.isEmpty ? 'No matching apples.' : 'Found: **$picked**'}',
    );
  }

  static double? evalSafe(String raw) {
    var cleaned = raw.trim().replaceAll('×', '*').replaceAll('÷', '/');
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'(?<=\d),(?=\d{3}\b)'),
      (_) => '',
    );
    if (cleaned.isEmpty || cleaned.length > 160) return null;
    try {
      final p = _MathParser(cleaned);
      final v = p.parseExpression();
      p.skipWhitespace();
      if (!p.isAtEnd) return null;
      return v.isFinite ? v : null;
    } catch (_) {
      return null;
    }
  }

  static String _fmt(double v) {
    if ((v - v.roundToDouble()).abs() < 1e-9) {
      final s = v.round().toString();
      return _addCommas(s);
    }
    final fixed = v.toStringAsFixed(6).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    final parts = fixed.split('.');
    return parts.length == 2 ? '${_addCommas(parts[0])}.${parts[1]}' : _addCommas(parts[0]);
  }

  static String _addCommas(String digits) {
    final neg = digits.startsWith('-');
    final body = neg ? digits.substring(1) : digits;
    final out = StringBuffer();
    for (var i = 0; i < body.length; i++) {
      if (i > 0 && (body.length - i) % 3 == 0) out.write(',');
      out.write(body[i]);
    }
    return neg ? '-$out' : out.toString();
  }
}

class _MathParser {
  _MathParser(this.src);
  final String src;
  int pos = 0;

  bool get isAtEnd => pos >= src.length;

  void skipWhitespace() {
    while (pos < src.length && src[pos].trim().isEmpty) {
      pos++;
    }
  }

  double parseExpression() {
    var left = parseTerm();
    while (true) {
      skipWhitespace();
      if (pos < src.length && src[pos] == '+') {
        pos++;
        left += parseTerm();
      } else if (pos < src.length && src[pos] == '-') {
        pos++;
        left -= parseTerm();
      } else {
        break;
      }
    }
    return left;
  }

  double parseTerm() {
    var left = parsePower();
    while (true) {
      skipWhitespace();
      if (pos < src.length && src[pos] == '*') {
        pos++;
        left *= parsePower();
      } else if (pos < src.length && src[pos] == '/') {
        pos++;
        final right = parsePower();
        if (right == 0) throw const FormatException('Division by zero');
        left /= right;
      } else if (pos < src.length && src[pos] == '%') {
        pos++;
        final right = parsePower();
        if (right == 0) throw const FormatException('Modulo by zero');
        left %= right;
      } else {
        break;
      }
    }
    return left;
  }

  double parsePower() {
    var base = parseUnary();
    skipWhitespace();
    if (pos < src.length && src[pos] == '^') {
      pos++;
      final exp = parsePower();
      if (exp.abs() > 100) throw const FormatException('Exponent too large');
      return math.pow(base, exp).toDouble();
    }
    return base;
  }

  double parseUnary() {
    skipWhitespace();
    if (pos < src.length && src[pos] == '+') {
      pos++;
      return parseUnary();
    }
    if (pos < src.length && src[pos] == '-') {
      pos++;
      return -parseUnary();
    }
    return parsePrimary();
  }

  double parsePrimary() {
    skipWhitespace();
    if (isAtEnd) throw const FormatException('Unexpected end');
    if (src[pos] == '(') {
      pos++;
      final val = parseExpression();
      skipWhitespace();
      if (isAtEnd || src[pos] != ')') {
        throw const FormatException('Missing )');
      }
      pos++;
      return val;
    }

    if (RegExp(r'[a-zA-Z_]').hasMatch(src[pos])) {
      final start = pos;
      while (pos < src.length && RegExp(r'[a-zA-Z0-9_]').hasMatch(src[pos])) {
        pos++;
      }
      final name = src.substring(start, pos).toLowerCase();
      skipWhitespace();
      if (isAtEnd || src[pos] != '(') {
        throw const FormatException('Unknown identifier');
      }
      pos++;
      final args = <double>[];
      skipWhitespace();
      if (pos < src.length && src[pos] != ')') {
        args.add(parseExpression());
        while (true) {
          skipWhitespace();
          if (pos < src.length && src[pos] == ',') {
            pos++;
            args.add(parseExpression());
          } else {
            break;
          }
        }
      }
      skipWhitespace();
      if (isAtEnd || src[pos] != ')') {
        throw const FormatException('Missing )');
      }
      pos++;
      return switch (name) {
        'abs' when args.length == 1 => args[0].abs(),
        'sqrt' when args.length == 1 && args[0] >= 0 => math.sqrt(args[0]),
        'round' when args.length == 1 => args[0].roundToDouble(),
        'ceil' when args.length == 1 => args[0].ceilToDouble(),
        'floor' when args.length == 1 => args[0].floorToDouble(),
        'min' when args.isNotEmpty => args.reduce(math.min),
        'max' when args.isNotEmpty => args.reduce(math.max),
        _ => throw const FormatException('Unsupported function'),
      };
    }

    final start = pos;
    while (pos < src.length && RegExp(r'[0-9.]').hasMatch(src[pos])) {
      pos++;
    }
    if (start == pos) throw const FormatException('Expected number');
    return double.parse(src.substring(start, pos));
  }
}
