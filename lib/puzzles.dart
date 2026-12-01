import 'dart:math';

enum PuzzleType { logic, math, word, visual, illusion }

const stageNames = ['غابة الأفكار', 'مدينة الأرقام', 'كهف الكلمات', 'قلعة الخداع', 'سماء الحكماء'];
const stageColors = [0xFF2E7D32, 0xFF1565C0, 0xFF6A1B9A, 0xFFEF6C00, 0xFF00838F];
const inkColors = <String, int>{
  'أحمر': 0xFFE53935,
  'أزرق': 0xFF1E88E5,
  'أخضر': 0xFF43A047,
  'أصفر': 0xFFF9A825,
};

const _words = ['كتاب', 'مدرسة', 'نجمة', 'بحر', 'شمس', 'قمر', 'مفتاح', 'حديقة', 'صديق', 'مكتبة', 'زهرة', 'جبل'];
const _symbols = ['🔵', '🟢', '🟣', '⭐', '🌙', '🍎', '🔺', '🔶'];

class Puzzle {
  final PuzzleType type;
  final String question;
  final List<String> visual;
  final int? inkColor;
  final List<String> options;
  final int answer;
  final String hint;

  const Puzzle({
    required this.type,
    required this.question,
    required this.visual,
    required this.inkColor,
    required this.options,
    required this.answer,
    required this.hint,
  });
}

class PuzzleFactory {
  static Puzzle build({required int seed, required int level}) {
    final r = Random(seed * 31 + level);
    final type = PuzzleType.values[r.nextInt(PuzzleType.values.length)];
    switch (type) {
      case PuzzleType.logic:
        return _logic(r, level);
      case PuzzleType.math:
        return _math(r, level);
      case PuzzleType.word:
        return _word(r);
      case PuzzleType.visual:
        return _visual(r);
      case PuzzleType.illusion:
        return _illusion(r);
    }
  }

  static Puzzle _logic(Random r, int level) {
    final d = 2 + r.nextInt(3 + level ~/ 5);
    final a = 1 + r.nextInt(10 + level);
    final seq = List.generate(5, (i) => a + i * d);
    final next = a + 5 * d;
    return _mc(
      r,
      type: PuzzleType.logic,
      question: 'ما العدد التالي في النمط؟\n${seq.join('، ')} ، ؟',
      correct: '$next',
      wrongs: ['${next + 1}', '${next - 1}', '${next + 3}'],
      hint: 'الفرق بين كل عددين متتاليين هو $d',
    );
  }

  static Puzzle _math(Random r, int level) {
    final max = 10 + level * 3;
    final op = r.nextInt(3);
    late int a, b, res;
    late String sym;
    if (op == 0) {
      a = 2 + r.nextInt(max);
      b = 2 + r.nextInt(max);
      sym = '+';
      res = a + b;
    } else if (op == 1) {
      a = 2 + r.nextInt(max);
      b = 1 + r.nextInt(a);
      sym = '−';
      res = a - b;
    } else {
      a = 2 + r.nextInt(9 + level ~/ 3);
      b = 2 + r.nextInt(9);
      sym = '×';
      res = a * b;
    }
    final cands = <int>{res + 1, res - 1, res + 2, res - 2, res + 10, res * 2}
        .where((c) => c >= 0 && c != res)
        .toList()
      ..shuffle(r);
    return _mc(
      r,
      type: PuzzleType.math,
      question: 'ما ناتج $a $sym $b ؟',
      correct: '$res',
      wrongs: cands.map((c) => '$c').toList(),
      hint: 'قرّب الأرقام أولًا ثم أكمل الحساب خطوة بخطوة',
    );
  }

  static Puzzle _word(Random r) {
    final w = _words[r.nextInt(_words.length)];
    final letters = w.split('')..shuffle(r);
    var scrambled = letters.join();
    while (scrambled == w) {
      letters.shuffle(r);
      scrambled = letters.join();
    }
    final wrongs = _words.where((x) => x != w).toList()..shuffle(r);
    return _mc(
      r,
      type: PuzzleType.word,
      question: 'رتّب الحروف لتكوّن كلمة:\n$scrambled',
      correct: w,
      wrongs: wrongs,
      hint: 'تبدأ بالحرف «${w[0]}» وعدد حروفها ${w.length}',
    );
  }

  static Puzzle _visual(Random r) {
    final base = _symbols[r.nextInt(_symbols.length)];
    var odd = base;
    while (odd == base) {
      odd = _symbols[r.nextInt(_symbols.length)];
    }
    const size = 4;
    final oddRow = r.nextInt(size);
    final rows = <String>[];
    for (var i = 0; i < size; i++) {
      final cells = List<String>.filled(size, base);
      if (i == oddRow) cells[r.nextInt(size)] = odd;
      rows.add(cells.join(' '));
    }
    final labels = List.generate(size, (i) => 'الصف ${i + 1}');
    return _mc(
      r,
      type: PuzzleType.visual,
      question: 'في أي صف يوجد الرمز المختلف؟',
      correct: labels[oddRow],
      wrongs: labels,
      visual: rows,
      hint: 'ابحث عن الرمز الذي لا يشبه بقية الرموز',
    );
  }

  static Puzzle _illusion(Random r) {
    final names = inkColors.keys.toList();
    final word = names[r.nextInt(names.length)];
    var ink = word;
    while (ink == word) {
      ink = names[r.nextInt(names.length)];
    }
    return _mc(
      r,
      type: PuzzleType.illusion,
      question: 'ما لون الحبر الذي كُتبت به الكلمة؟\nتجاهل معنى الكلمة',
      correct: ink,
      wrongs: names,
      visual: [word],
      ink: inkColors[ink],
      hint: 'انظر إلى لون الحروف فقط وتجاهل ما تقرؤه',
    );
  }

  static Puzzle _mc(
    Random r, {
    required PuzzleType type,
    required String question,
    required String correct,
    required List<String> wrongs,
    required String hint,
    List<String> visual = const [],
    int? ink,
  }) {
    final others = wrongs.where((w) => w != correct).toSet().take(3).toList();
    final opts = [correct, ...others]..shuffle(r);
    return Puzzle(
      type: type,
      question: question,
      visual: visual,
      inkColor: ink,
      options: opts,
      answer: opts.indexOf(correct),
      hint: hint,
    );
  }
}
