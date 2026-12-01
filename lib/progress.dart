import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Achievement {
  final String title;
  final String description;
  final bool Function(Progress p) met;
  const Achievement(this.title, this.description, this.met);
}

final List<Achievement> achievements = [
  Achievement('مبتدئ الألغاز', 'حلّ أول لغز', (p) => p.solved >= 1),
  Achievement('عبقري الألغاز', 'حلّ 50 لغزًا', (p) => p.solved >= 50),
  Achievement('ملك الذكاء', 'صل إلى المستوى 30', (p) => p.level >= 30),
  Achievement('سريع البديهة', 'احصل على 15 في تحدي الوقت', (p) => p.bestChallenge >= 15),
  Achievement('صياد اللغز اليومي', 'أكمل لغز اليوم', (p) => p.lastDaily.isNotEmpty),
  Achievement('لا يتوقف', 'اكسب مكافأة 5 ألغاز متتالية', (p) => p.bonuses >= 1),
];

String todayKey() {
  final n = DateTime.now();
  return '${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}';
}

class Progress extends ChangeNotifier {
  late SharedPreferences _prefs;
  int level = 1;
  int points = 0;
  int solved = 0;
  int streak = 0;
  int bonuses = 0;
  int bestChallenge = 0;
  String lastDaily = '';
  Set<String> unlocked = {};

  int get stage => (level - 1) ~/ 10;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    level = _prefs.getInt('level') ?? 1;
    points = _prefs.getInt('points') ?? 0;
    solved = _prefs.getInt('solved') ?? 0;
    streak = _prefs.getInt('streak') ?? 0;
    bonuses = _prefs.getInt('bonuses') ?? 0;
    bestChallenge = _prefs.getInt('bestChallenge') ?? 0;
    lastDaily = _prefs.getString('lastDaily') ?? '';
    unlocked = (_prefs.getStringList('unlocked') ?? []).toSet();
  }

  Future<void> _save() async {
    await _prefs.setInt('level', level);
    await _prefs.setInt('points', points);
    await _prefs.setInt('solved', solved);
    await _prefs.setInt('streak', streak);
    await _prefs.setInt('bonuses', bonuses);
    await _prefs.setInt('bestChallenge', bestChallenge);
    await _prefs.setString('lastDaily', lastDaily);
    await _prefs.setStringList('unlocked', unlocked.toList());
    notifyListeners();
  }

  List<String> _checkAchievements() {
    final fresh = <String>[];
    for (final a in achievements) {
      if (!unlocked.contains(a.title) && a.met(this)) {
        unlocked.add(a.title);
        fresh.add(a.title);
      }
    }
    return fresh;
  }

  Future<({int gained, List<String> newAchievements})> recordSolve({bool advanceLevel = false}) async {
    solved++;
    streak++;
    points += 10;
    var gained = 10;
    if (streak >= 5) {
      streak = 0;
      bonuses++;
      points += 50;
      gained += 50;
    }
    if (advanceLevel) level++;
    final fresh = _checkAchievements();
    await _save();
    return (gained: gained, newAchievements: fresh);
  }

  Future<void> breakStreak() async {
    streak = 0;
    await _save();
  }

  Future<bool> spend(int n) async {
    if (points < n) return false;
    points -= n;
    await _save();
    return true;
  }

  Future<List<String>> claimDaily(String key) async {
    lastDaily = key;
    points += 50;
    final fresh = _checkAchievements();
    await _save();
    return fresh;
  }

  Future<List<String>> recordChallenge(int count) async {
    if (count > bestChallenge) bestChallenge = count;
    final fresh = _checkAchievements();
    await _save();
    return fresh;
  }
}
