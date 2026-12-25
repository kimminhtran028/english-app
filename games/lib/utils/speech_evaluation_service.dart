import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:http/http.dart' as http;
import 'package:mingo_games/web/host_bridge.dart';

class SpeechEvalPhoneme {
  final String phoneme;
  final double score;
  final String? color;

  SpeechEvalPhoneme({required this.phoneme, required this.score, this.color});
}

class SpeechEvalWord {
  final String word;
  final double score;
  final List<SpeechEvalPhoneme> phonemes;

  SpeechEvalWord({
    required this.word,
    required this.score,
    required this.phonemes,
  });
}

class SpeechEvalResult {
  final bool isCorrect;
  final double score;
  final double? overallScore;
  final double? pronunciationScore;
  final double? fluencyScore;
  final double? integrityScore;
  final double? rhythmScore;
  final String? audioUrl;
  final String? rawResponse;
  final List<SpeechEvalWord> detailedResult;

  SpeechEvalResult({
    required this.isCorrect,
    required this.score,
    this.overallScore,
    this.pronunciationScore,
    this.fluencyScore,
    this.integrityScore,
    this.rhythmScore,
    this.audioUrl,
    this.rawResponse,
    this.detailedResult = const [],
  });
}

/// Ghi âm bằng trình duyệt (web/recorder.js) và gửi cho trang chủ quản chấm.
class SpeechEvaluationService {
  final StreamController<double> _dbLevelController = StreamController<double>.broadcast();
  Stream<double> get dbLevelStream => _dbLevelController.stream;

  bool _isRecording = false;
  bool get isRecording => _isRecording;

  Future<void> startRecording() async {
    if (_isRecording) return;
    _isRecording = true;
    try {
      await recorderStart(
        ((JSNumber db) {
          if (!_dbLevelController.isClosed) _dbLevelController.add(db.toDartDouble);
        }).toJS,
      ).toDart;
    } catch (_) {
      _isRecording = false;
      rethrow;
    }
  }

  Future<SpeechEvalResult> stopRecordingAndEvaluate(
    String refText, {
    String coreType = 'word.eval.promax',
  }) async {
    if (!_isRecording) throw Exception('Not currently recording');
    _isRecording = false;
    final String audioBase64 = (await recorderStop().toDart).toDart;
    if (audioBase64.isEmpty) throw Exception('Recording is empty');

    final response = await http
        .post(
          Uri.base.resolve(HostBridge.speechUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'audioBase64': audioBase64, 'refText': refText, 'coreType': coreType}),
        )
        .timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) {
      throw Exception('Speech evaluation failed: HTTP ${response.statusCode}');
    }
    return _parseResponse(utf8.decode(response.bodyBytes));
  }

  double _extractScore(Map<String, dynamic> m) {
    for (final key in [
      'score',
      'pronScore',
      'quality',
      'overall',
      'totalScore',
      'wordScore',
    ]) {
      if (m.containsKey(key) && m[key] is num) {
        return (m[key] as num).toDouble();
      }
    }
    // Check nested scores object
    if (m.containsKey('scores') && m['scores'] is Map) {
      final scores = m['scores'] as Map<String, dynamic>;
      for (final key in ['overall', 'pronunciation', 'score', 'pronScore']) {
        if (scores.containsKey(key) && scores[key] is num) {
          return (scores[key] as num).toDouble();
        }
      }
    }
    return 0.0;
  }

  String? _extractColor(Map<String, dynamic> m) {
    for (final key in ['color', 'colour', 'hexColor', 'hex_color']) {
      if (m.containsKey(key) && m[key] != null) {
        return m[key].toString();
      }
    }
    return null;
  }

  SpeechEvalResult _parseResponse(String responseBody) {
    try {
      final json = jsonDecode(responseBody);
      double score = 0.0;
      double? overallScore;
      double? pronunciationScore;
      double? fluencyScore;
      double? integrityScore;
      double? rhythmScore;
      String? audioUrl;

      List<SpeechEvalWord> detailedResult = [];

      if (json is Map<String, dynamic>) {
        if (json.containsKey('data') && json['data'] is Map) {
          final data = json['data'] as Map<String, dynamic>;

          if (data.containsKey('audioUrl')) {
            audioUrl = data['audioUrl']?.toString();
          }

          // New structure support
          if (data.containsKey('analysisResult') &&
              data['analysisResult'] is Map) {
            final analysis = data['analysisResult'] as Map<String, dynamic>;

            if (analysis.containsKey('overallScore')) {
              overallScore = (analysis['overallScore'] as num).toDouble();
              score = overallScore;
            }
            if (analysis.containsKey('pronunciationScore')) {
              pronunciationScore =
                  (analysis['pronunciationScore'] as num).toDouble();
              if (overallScore == null) score = pronunciationScore;
            }
            if (analysis.containsKey('fluencyScore')) {
              fluencyScore = (analysis['fluencyScore'] as num).toDouble();
            }
            if (analysis.containsKey('integrityScore')) {
              integrityScore = (analysis['integrityScore'] as num).toDouble();
            }
            if (analysis.containsKey('rhythmScore')) {
              rhythmScore = (analysis['rhythmScore'] as num).toDouble();
            }

            // Parse detailed words/phonemes
            if (analysis.containsKey('words') && analysis['words'] is List) {
              final wordsList = analysis['words'] as List<dynamic>;
              for (var w in wordsList) {
                if (w is Map<String, dynamic>) {
                  final wordStr = w['word']?.toString() ?? '';
                  final wordScore = _extractScore(w);
                  final phonemesList = w['phonemes'] as List<dynamic>? ?? [];

                  final phonemes =
                      phonemesList.map((p) {
                        if (p is Map<String, dynamic>) {
                          return SpeechEvalPhoneme(
                            phoneme: p['phoneme']?.toString() ?? '',
                            score: _extractScore(p),
                            color: _extractColor(p),
                          );
                        }
                        return SpeechEvalPhoneme(phoneme: '', score: 0);
                      }).toList();

                  detailedResult.add(
                    SpeechEvalWord(
                      word: wordStr,
                      score: wordScore,
                      phonemes: phonemes,
                    ),
                  );
                }
              }
            }
          }
          // Previous fallbacks
          else if (data.containsKey('overall')) {
            score = (data['overall'] as num).toDouble();
          } else if (data.containsKey('score')) {
            score = (data['score'] as num).toDouble();
          } else if (data.containsKey('pronScore')) {
            score = (data['pronScore'] as num).toDouble();
          } else if (data.containsKey('totalScore')) {
            score = (data['totalScore'] as num).toDouble();
          }
        } else if (json.containsKey('overall')) {
          score = (json['overall'] as num).toDouble();
        } else if (json.containsKey('score')) {
          score = (json['score'] as num).toDouble();
        } else if (json.containsKey('result') && json['result'] is Map) {
          final result = json['result'] as Map<String, dynamic>;
          if (result.containsKey('overall')) {
            score = (result['overall'] as num).toDouble();
          } else if (result.containsKey('score')) {
            score = (result['score'] as num).toDouble();
          }
        }
      }

      final isCorrect = score >= 60;

      return SpeechEvalResult(
        isCorrect: isCorrect,
        score: score,
        overallScore: overallScore,
        pronunciationScore: pronunciationScore,
        fluencyScore: fluencyScore,
        integrityScore: integrityScore,
        rhythmScore: rhythmScore,
        audioUrl: audioUrl,
        rawResponse: responseBody,
        detailedResult: detailedResult,
      );
    } catch (e) {
      return SpeechEvalResult(
        isCorrect: false,
        score: 0.0,
        rawResponse: responseBody,
        detailedResult: [],
      );
    }
  }

  Future<void> dispose() async {
    if (_isRecording) {
      _isRecording = false;
      await recorderStop().toDart;
    }
    await _dbLevelController.close();
  }
}
