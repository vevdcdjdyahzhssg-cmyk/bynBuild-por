import 'package:flutter/material.dart';

import 'progress.dart';
import 'puzzles.dart';
import 'screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final progress = Progress();
  await progress.load();
  runApp(PuzzleWorldApp(progress: progress));
}

class PuzzleWorldApp extends StatelessWidget {
  final Progress progress;
  const PuzzleWorldApp({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'عالم الألغاز',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF6A1B9A), useMaterial3: true),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
      home: HomeScreen(progress: progress),
    );
  }
}

void _open(BuildContext context, Widget page) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

class HomeScreen extends StatelessWidget {
  final Progress progress;
  const HomeScreen({super.key, required this.progress});

  Widget _stat(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(color: Colors.white)),
        ],
      );

  Widget _tile(IconData icon, String title, String sub, VoidCallback onTap) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(sub),
          trailing: const Icon(Icons.arrow_back_ios_new, size: 16),
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final color = Color(stageColors[progress.stage % stageColors.length]);
        final stage = stageNames[progress.stage % stageNames.length];
        final dailyDone = progress.lastDaily == todayKey();
        return Scaffold(
          appBar: AppBar(title: const Text('عالم الألغاز'), centerTitle: true),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('المرحلة: $stage', style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 4),
                    Text('المستوى ${progress.level}',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        _stat(Icons.star, '${progress.points} نقطة'),
                        _stat(Icons.check_circle, '${progress.solved} لغز محلول'),
                        _stat(Icons.local_fire_department, 'سلسلة ${progress.streak}/5'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _tile(Icons.play_arrow, 'العب', 'تابع من المستوى ${progress.level}',
                  () => _open(context, GameScreen(progress: progress, mode: GameMode.normal))),
              _tile(
                Icons.wb_sunny,
                'لغز اليوم',
                dailyDone ? 'تم حله اليوم ✔' : 'لغز جديد كل يوم بمكافأة 50 نقطة',
                () => _open(
                  context,
                  GameScreen(
                    progress: progress,
                    mode: GameMode.daily,
                    seed: int.parse(todayKey()),
                    level: 12,
                  ),
                ),
              ),
              _tile(Icons.timer, 'تحدي الوقت', 'حل أكبر عدد من الألغاز خلال 60 ثانية',
                  () => _open(context, GameScreen(progress: progress, mode: GameMode.timed))),
              _tile(Icons.group, 'تحدي الأصدقاء', 'أرسل لغزًا لصديقك وقارنوا النتائج',
                  () => _open(context, ChallengeScreen(progress: progress))),
              _tile(
                Icons.emoji_events,
                'الإنجازات',
                '${progress.unlocked.length} من ${achievements.length} ألقاب',
                () => _open(context, AchievementsScreen(progress: progress)),
              ),
            ],
          ),
        );
      },
    );
  }
}
