import 'package:flutter/material.dart';
import 'package:mingo_games/features/mix_mode/mix_mode_setup.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_models.dart';
import 'package:mingo_games/features/mix_mode/models/mix_mode_score_result.dart';
import 'package:mingo_games/features/mix_mode/widgets/mix_mode_game_widget_factory.dart';
import 'package:mingo_games/l10n/app_localizations.dart';
import 'package:mingo_games/web/host_bridge.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MixModeSetup.initialize();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue, fontFamily: 'Outfit'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: const LessonPlayer(),
    ),
  );
}

/// Chạy lần lượt các game của một bài học do trang chủ quản đưa vào.
class LessonPlayer extends StatefulWidget {
  const LessonPlayer({super.key});

  @override
  State<LessonPlayer> createState() => _LessonPlayerState();
}

class _LessonPlayerState extends State<LessonPlayer> {
  List<MixModeGameSegment> _segments = const [];
  final List<Map<String, dynamic>> _results = [];
  final Stopwatch _spent = Stopwatch();
  int _index = 0;
  DateTime _startedAt = DateTime.now();
  MixModeScoreResult? _score;

  @override
  void initState() {
    super.initState();
    HostBridge.listen(_onMessage);
    HostBridge.emit('ready');
  }

  void _onMessage(Map<String, dynamic> message) {
    if (message['type'] != 'mingo.init') return;
    HostBridge.speechUrl = message['speechUrl'] as String? ?? HostBridge.speechUrl;
    final lesson = MixModeLesson.fromJson({'data': message['games']});
    setState(() {
      // Game chưa hỗ trợ thì bỏ qua để bài học vẫn chạy tiếp.
      _segments =
          lesson.segments
              .where((s) => MixModeGameWidgetFactory.isRegistered(s.metadata['gameId']))
              .toList();
      _index = 0;
      _score = null;
      _results.clear();
      _startedAt = DateTime.now();
      _spent
        ..reset()
        ..start();
    });
    _announce();
  }

  void _announce() {
    if (_index < _segments.length) {
      HostBridge.emit('gameStart', {
        'index': _index,
        'total': _segments.length,
        'gameItemId': _segments[_index].metadata['gameItemId'],
        'gameId': _segments[_index].metadata['gameId'],
      });
    } else {
      _spent.stop();
      HostBridge.emit('lessonComplete', {
        'startedAt': _startedAt.millisecondsSinceEpoch,
        'spentSeconds': _spent.elapsed.inSeconds,
        'results': _results,
      });
    }
  }

  void _onComplete(int index) {
    // Vài game gọi onComplete hai lần (vd bấm nhanh nút Next).
    if (index != _index) return;
    final meta = _segments[index].metadata;
    final result = {
      'gameItemId': meta['gameItemId'],
      'gameId': meta['gameId'],
      // Game không tự chấm điểm thì tính 10 khi chơi xong, giống app.
      'score': _score?.score ?? 10,
      'userAnswer': _score?.userAnswer,
      'speechData': _score?.speechData,
      'isCorrect': _score?.isCorrect ?? true,
    };
    _results.add(result);
    HostBridge.emit('gameComplete', {'index': index, ...result});
    setState(() {
      _index++;
      _score = null;
    });
    _announce();
  }

  @override
  Widget build(BuildContext context) {
    if (_index >= _segments.length) return const ColoredBox(color: Colors.white);
    final index = _index;
    return KeyedSubtree(
      key: ValueKey('$index-${_startedAt.microsecondsSinceEpoch}'),
      child: MixModeGameWidgetFactory.createGameWidget(
        _segments[index],
        () => _onComplete(index),
        onScoreResult: (r) {
          if (index == _index) _score ??= r;
        },
      )!,
    );
  }
}
