import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'progress.dart';
import 'puzzles.dart';

enum GameMode { normal, daily, friend, timed }

void announce(BuildContext context, List<String> titles) {
  if (titles.isEmpty || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('🏆 إنجاز جديد: ${titles.join('، ')}')),
  );
}

class GameScreen extends StatefulWidget {
  final Progress progress;
  final GameMode mode;
  final int seed;
  final int level;

  const GameScreen({
    super.key,
    required this.progress,
    required this.mode,
    this.seed = 0,
    this.level = 1,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final _rnd = Random();
  final _watch = Stopwatch();
  final _eliminated = <int>{};
  late Puzzle _puzzle;
  late final bool _doneBefore =
      widget.mode == GameMode.daily && widget.progress.lastDaily == todayKey();
  int _level = 1;
  int _seed = 0;
  int _hintStage = 0;
  bool _solved = false;
  bool _finished = false;
  int _gain = 0;
  int _timeLeft = 60;
  int _timedCount = 0;
  Timer? _timer;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    _setupPuzzle();
    _watch.start();
    if (widget.mode == GameMode.timed) {
      _timer = Timer.periodic(const Duration(seconds: 1), _tick);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick(Timer t) {
    if (_timeLeft <= 1) {
      t.cancel();
      _endTimed();
    } else {
      setState(() => _timeLeft--);
    }
  }

  void _setupPuzzle() {
    switch (widget.mode) {
      case GameMode.normal:
        _level = widget.progress.level;
        _seed = _level;
      case GameMode.daily:
      case GameMode.friend:
        _level = widget.level;
        _seed = widget.seed;
      case GameMode.timed:
        _level = 1 + _rnd.nextInt(12);
        _seed = _rnd.nextInt(1 << 30);
    }
    _puzzle = PuzzleFactory.build(seed: _seed, level: _level);
    _hintStage = 0;
    _eliminated.clear();
    _solved = false;
    _gain = 0;
    _feedback = null;
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pick(int i) async {
    if (_solved || _finished || _eliminated.contains(i)) return;
    final p = widget.progress;
    if (i != _puzzle.answer) {
      await p.breakStreak();
      if (!mounted) return;
      setState(() {
        _eliminated.add(i);
        _feedback = 'إجابة خاطئة، جرّب خيارًا آخر';
      });
      return;
    }
    final res = await p.recordSolve(advanceLevel: widget.mode == GameMode.normal);
    var fresh = res.newAchievements;
    if (widget.mode == GameMode.daily) {
      fresh = [...fresh, ...await p.claimDaily(todayKey())];
    }
    if (widget.mode == GameMode.timed) _timedCount++;
    _watch.stop();
    if (!mounted) return;
    setState(() {
      _solved = true;
      _gain = res.gained;
      _feedback = null;
    });
    announce(context, fresh);
  }

  Future<void> _hint() async {
    if (_solved || _finished) return;
    if (_hintStage == 0) {
      final ok = await widget.progress.spend(5);
      if (!mounted) return;
      if (!ok) {
        _snack('نقاطك لا تكفي لهذا التلميح');
        return;
      }
      setState(() => _hintStage = 1);
    } else if (_hintStage == 1) {
      final ok = await widget.progress.spend(10);
      if (!mounted) return;
      if (!ok) {
        _snack('نقاطك لا تكفي لاستبعاد خيار');
        return;
      }
      final wrong = [
        for (var i = 0; i < _puzzle.options.length; i++)
          if (i != _puzzle.answer && !_eliminated.contains(i)) i
      ]..shuffle(_rnd);
      setState(() {
        _hintStage = 2;
        if (wrong.isNotEmpty) _eliminated.add(wrong.first);
      });
    }
  }

  void _next() {
    if (widget.mode == GameMode.friend || widget.mode == GameMode.daily || _finished) {
      Navigator.pop(context);
      return;
    }
    setState(_setupPuzzle);
  }

  void _copyResult() {
    Clipboard.setData(ClipboardData(text: 'حللت تحدي الألغاز في ${_watch.elapsed.inSeconds} ثانية 🧩'));
    _snack('تم نسخ النتيجة');
  }

  Future<void> _endTimed() async {
    final fresh = await widget.progress.recordChallenge(_timedCount);
    if (!mounted) return;
    setState(() {
      _finished = true;
      _timeLeft = 0;
    });
    announce(context, fresh);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('انتهى الوقت! ⏰'),
        content: Text('حللت $_timedCount لغزًا، أفضل نتيجة لك: ${widget.progress.bestChallenge}'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('العودة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.mode) {
      GameMode.normal => 'المستوى $_level',
      GameMode.daily => 'لغز اليوم',
      GameMode.friend => 'تحدي الأصدقاء',
      GameMode.timed => 'تحدي الوقت',
    };
    if (_doneBefore) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(child: Text('أنجزت لغز اليوم بالفعل، عد غدًا! 🌙')),
      );
    }
    final stage = stageNames[((_level - 1) ~/ 10) % stageNames.length];
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (widget.mode == GameMode.timed) ...[
                LinearProgressIndicator(value: _timeLeft / 60, minHeight: 8),
                const SizedBox(height: 6),
                Text('⏱ $_timeLeft ثانية · حللت $_timedCount'),
              ] else
                Text('المرحلة: $stage', style: TextStyle(color: cs.outline)),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _questionCard(),
                      if (_hintStage >= 1)
                        Card(
                          color: Colors.amber.shade100,
                          child: ListTile(
                            leading: const Text('💡', style: TextStyle(fontSize: 22)),
                            title: Text(_puzzle.hint),
                          ),
                        ),
                      if (_feedback != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(_feedback!, style: const TextStyle(color: Colors.red)),
                        ),
                      const SizedBox(height: 8),
                      ...List.generate(_puzzle.options.length, _optionButton),
                    ],
                  ),
                ),
              ),
              if (_solved) _resultCard() else _hintButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _questionCard() {
    final isIllusion = _puzzle.type == PuzzleType.illusion;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              _puzzle.question,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            for (final row in _puzzle.visual)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  row,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isIllusion ? 56 : 28,
                    fontWeight: FontWeight.bold,
                    color: isIllusion && _puzzle.inkColor != null ? Color(_puzzle.inkColor!) : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _optionButton(int i) {
    final eliminated = _eliminated.contains(i);
    final correct = _solved && i == _puzzle.answer;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 56),
          backgroundColor: correct ? Colors.green.shade100 : null,
        ),
        onPressed: (_solved || _finished || eliminated) ? null : () => _pick(i),
        child: Text(
          _puzzle.options[i],
          style: TextStyle(
            fontSize: 18,
            decoration: eliminated ? TextDecoration.lineThrough : null,
            color: eliminated ? Colors.grey : null,
          ),
        ),
      ),
    );
  }

  Widget _hintButton() {
    final label = switch (_hintStage) {
      0 => 'تلميح (5 نقاط)',
      1 => 'استبعاد خيار (10 نقاط)',
      _ => 'لا مزيد من التلميحات',
    };
    return OutlinedButton.icon(
      onPressed: (_hintStage >= 2 || _finished) ? null : _hint,
      icon: const Icon(Icons.lightbulb_outline),
      label: Text(label),
    );
  }

  Widget _resultCard() {
    final friend = widget.mode == GameMode.friend;
    final isFinal = friend || widget.mode == GameMode.daily;
    return Card(
      color: Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('أحسنت! +$_gain نقطة',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            if (friend) Text('حللته في ${_watch.elapsed.inSeconds} ثانية'),
            const SizedBox(height: 8),
            Row(
              children: [
                if (friend)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _copyResult,
                      icon: const Icon(Icons.copy),
                      label: const Text('انسخ النتيجة'),
                    ),
                  ),
                if (friend) const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _next,
                    child: Text(isFinal || _finished ? 'إنهاء' : 'التالي'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ChallengeScreen extends StatefulWidget {
  final Progress progress;
  const ChallengeScreen({super.key, required this.progress});

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  final _ctrl = TextEditingController();
  String? _code;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _create() {
    final seed = Random().nextInt(900000) + 100000;
    setState(() => _code = 'PW-$seed-${widget.progress.level}');
  }

  void _play(String input) {
    final m = RegExp(r'PW-(\d+)-(\d+)').firstMatch(input);
    if (m == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الكود غير صحيح، تأكد من نسخه كاملًا')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          progress: widget.progress,
          mode: GameMode.friend,
          seed: int.tryParse(m.group(1)!) ?? 1,
          level: int.tryParse(m.group(2)!) ?? 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تحدي الأصدقاء')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('أنشئ لغزًا وأرسله لصديقك',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('سيحصل صديقك على نفس اللغز ونفس المستوى، ثم قارنوا من حلّه أسرع.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add),
                    label: const Text('إنشاء تحدٍّ'),
                  ),
                  if (_code != null) ...[
                    const SizedBox(height: 12),
                    SelectableText(
                      _code!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 1),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(
                            text: 'تحدّاك تحل هذا اللغز في عالم الألغاز! الكود: $_code'));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم نسخ رسالة التحدي')),
                        );
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('انسخ رسالة التحدي'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => _play(_code!),
                      child: const Text('ابدأ اللغز بنفسك'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('لديك كود من صديق؟',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ctrl,
                    decoration: const InputDecoration(
                      labelText: 'الصق الكود هنا (مثال: PW-123456-7)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => _play(_ctrl.text),
                    child: const Text('ابدأ التحدي'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AchievementsScreen extends StatelessWidget {
  final Progress progress;
  const AchievementsScreen({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('الإنجازات')),
        body: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: achievements.length,
          itemBuilder: (context, i) {
            final a = achievements[i];
            final got = progress.unlocked.contains(a.title);
            return Card(
              child: ListTile(
                leading: Icon(
                  got ? Icons.emoji_events : Icons.lock_outline,
                  color: got ? Colors.amber.shade800 : null,
                ),
                title: Text(a.title,
                    style: TextStyle(fontWeight: got ? FontWeight.bold : FontWeight.normal)),
                subtitle: Text(a.description),
              ),
            );
          },
        ),
      ),
    );
  }
}
