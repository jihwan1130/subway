import 'dart:math' as math;

/// 역 이름 검색: 한글 / 초성(ㅅㄱ) / 영어(로마자, 철자 조금 틀려도) 모두 받는다.
///
/// 한글 입력기는 글자를 조합하는 중간 상태("강ㄴ", "가")도 그대로 보내므로,
/// 마지막 글자는 덜 완성된 글자로 보고 너그럽게 맞춘다.
class StationSearch {
  StationSearch._();

  static const int _base = 0xAC00;
  static const int _last = 0xD7A3;

  static const List<String> _initials = <String>[
    'ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ', //
    'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
  ];

  // 로마자 (국어의 로마자 표기법 기준, 단순화)
  static const List<String> _romanInitials = <String>[
    'g', 'kk', 'n', 'd', 'tt', 'r', 'm', 'b', 'pp', 's', //
    'ss', '', 'j', 'jj', 'ch', 'k', 't', 'p', 'h',
  ];
  static const List<String> _romanMedials = <String>[
    'a', 'ae', 'ya', 'yae', 'eo', 'e', 'yeo', 'ye', 'o', 'wa', //
    'wae', 'oe', 'yo', 'u', 'wo', 'we', 'wi', 'yu', 'eu', 'ui', 'i',
  ];
  // 받침: 끝소리 / 다음 글자가 모음(ㅇ)으로 시작할 때 넘어가는 소리
  static const List<String> _romanFinals = <String>[
    '', 'k', 'k', 'k', 'n', 'n', 'n', 't', 'l', 'k', 'm', 'l', 'l', 'l', //
    'p', 'l', 'm', 'p', 'p', 't', 't', 'ng', 't', 't', 'k', 't', 'p', 't',
  ];
  static const List<String> _romanFinalsLinked = <String>[
    '', 'g', 'kk', 'ks', 'n', 'nj', 'nh', 'd', 'r', 'lg', 'lm', 'lb', //
    'ls', 'lt', 'lp', 'lh', 'm', 'b', 'bs', 's', 'ss', 'ng', 'j', 'ch', //
    'k', 't', 'p', 'h',
  ];

  static bool _isSyllable(int c) => c >= _base && c <= _last;

  static bool _isConsonantJamo(String ch) => _initials.contains(ch);

  static int _initialOf(int c) => (c - _base) ~/ (21 * 28);
  static int _medialOf(int c) => ((c - _base) % (21 * 28)) ~/ 28;
  static int _finalOf(int c) => (c - _base) % 28;

  /// '신길' → 'ㅅㄱ'
  static String chosung(String text) => String.fromCharCodes(
    text.runes.map(
      (c) => _isSyllable(c) ? _initials[_initialOf(c)].codeUnitAt(0) : c,
    ),
  );

  /// '신길' → 'singil'
  static String romanize(String text) {
    final runes = text.runes.toList();
    final out = StringBuffer();
    for (var i = 0; i < runes.length; i++) {
      final c = runes[i];
      if (!_isSyllable(c)) {
        final ch = String.fromCharCode(c).toLowerCase();
        if (RegExp('[a-z0-9]').hasMatch(ch)) out.write(ch);
        continue;
      }
      final initial = _initialOf(c);
      final prevFinal = i > 0 && _isSyllable(runes[i - 1])
          ? _finalOf(runes[i - 1])
          : 0;
      // ㄹ받침 + ㄹ → ll
      out.write(prevFinal == 8 && initial == 5 ? 'l' : _romanInitials[initial]);
      out.write(_romanMedials[_medialOf(c)]);
      final fin = _finalOf(c);
      if (fin == 0) continue;
      final nextVowel =
          i + 1 < runes.length &&
          _isSyllable(runes[i + 1]) &&
          _initialOf(runes[i + 1]) == 11;
      out.write(nextVowel ? _romanFinalsLinked[fin] : _romanFinals[fin]);
    }
    return out.toString();
  }

  /// 비슷한 소리를 하나로 모은다 (eo/o, eu/u, ae/e …) — 영어 철자가 조금 달라도 맞게.
  static String _loose(String roman) => roman
      .replaceAll('eo', 'o')
      .replaceAll('eu', 'u')
      .replaceAll('ae', 'e')
      .replaceAll('oe', 'e')
      .replaceAll('ui', 'i')
      .replaceAll('yu', 'u')
      .replaceAll('kk', 'k')
      .replaceAll('tt', 't')
      .replaceAll('pp', 'p')
      .replaceAll('ss', 's')
      .replaceAll('jj', 'j')
      .replaceAll('ch', 'c')
      .replaceAll('sh', 's')
      .replaceAll('wh', 'w');

  static final Map<String, (String, String, String)> _cache =
      <String, (String, String, String)>{};

  static (String, String, String) _forms(String name) =>
      _cache.putIfAbsent(name, () {
        final roman = romanize(name);
        return (chosung(name), roman, _loose(roman));
      });

  /// [name] 이 [query] 에 맞는지.
  static bool matches(String name, String query) {
    final q = query.trim().replaceAll(' ', '');
    if (q.isEmpty) return true;
    if (name.contains(q)) return true;
    if (RegExp(r'^[a-zA-Z]+$').hasMatch(q)) return _matchesRoman(name, q);
    return _matchesHangul(name.replaceAll(' ', ''), q);
  }

  /// 결과가 하나도 없으면 마지막 (조합 중인) 글자를 빼고 한 번 더 찾는다.
  static List<T> filter<T>(
    Iterable<T> items,
    String query,
    String Function(T) nameOf,
  ) {
    final hits = items.where((item) => matches(nameOf(item), query)).toList();
    final q = query.trim();
    if (hits.isNotEmpty || q.runes.length < 2) return hits;
    final shorter = String.fromCharCodes(q.runes.toList()..removeLast());
    return items.where((item) => matches(nameOf(item), shorter)).toList();
  }

  static bool _matchesHangul(String name, String q) {
    final n = name.runes.toList();
    final qs = q.runes.toList();
    for (var start = 0; start + qs.length <= n.length; start++) {
      var ok = true;
      for (var j = 0; j < qs.length && ok; j++) {
        ok = _charMatches(qs[j], n[start + j], last: j == qs.length - 1);
      }
      if (ok) return true;
    }
    return false;
  }

  static bool _charMatches(int q, int n, {required bool last}) {
    if (q == n) return true;
    final qs = String.fromCharCode(q);
    if (_isConsonantJamo(qs)) {
      // 초성: ㅅ → 신, 사, 수 …
      return _isSyllable(n) && _initials[_initialOf(n)] == qs;
    }
    if (last && _isSyllable(q) && _isSyllable(n) && _finalOf(q) == 0) {
      // 조합 중: '시' → '신', '기' → '길'
      return _initialOf(q) == _initialOf(n) && _medialOf(q) == _medialOf(n);
    }
    return false;
  }

  static bool _matchesRoman(String name, String query) {
    final q = query.toLowerCase();
    final (_, roman, loose) = _forms(name);
    if (roman.contains(q)) return true;
    final lq = _loose(q);
    if (loose.contains(lq)) return true;
    // 철자가 조금 틀려도: 짧은 입력은 정확히, 길수록 1~2글자까지 봐준다.
    final allowed = lq.length <= 3 ? 0 : (lq.length <= 6 ? 1 : 2);
    if (allowed == 0) return false;
    return _substringDistance(lq, loose) <= allowed ||
        _substringDistance(q, roman) <= allowed;
  }

  /// [pattern] 과 [text] 의 어느 부분 사이의 최소 편집 거리.
  static int _substringDistance(String pattern, String text) {
    final m = pattern.length;
    var prev = List<int>.filled(text.length + 1, 0);
    for (var i = 1; i <= m; i++) {
      final cur = List<int>.filled(text.length + 1, i);
      for (var j = 1; j <= text.length; j++) {
        final cost = pattern[i - 1] == text[j - 1] ? 0 : 1;
        cur[j] = math.min(
          math.min(cur[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      prev = cur;
    }
    return prev.reduce(math.min);
  }
}
