import 'package:speech_to_text/speech_to_text.dart' as stt;

class SpeechService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isInitialized = false;
  bool _userWantsListening = false;
  String _currentText = '';
  String _accumulatedText = '';

  Function(String)? onResult;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      final available = await _speech.initialize(
        onError: (error) {
          if (error.errorMsg == 'error_speech_timeout') {
            // Keep _currentText so it can be sent on release
          }
        },
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') &&
              _userWantsListening) {
            _scheduleRestartListen();
          }
        },
      );

      if (available) {
        _isInitialized = true;
      }
    } catch (_) {}
  }

  void _scheduleRestartListen() {
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!_userWantsListening) return;
      _accumulatedText = _currentText.trim();
      if (_accumulatedText.isNotEmpty) _accumulatedText += ' ';
      _doListen();
    });
  }

  Future<void> _doListen() async {
    if (!_userWantsListening || !_isInitialized) return;
    try {
      await _speech.listen(
        onResult: (result) {
          final newPart = result.recognizedWords.trim();
          _currentText =
              _accumulatedText.isEmpty
                  ? newPart
                  : (_accumulatedText + (newPart.isEmpty ? '' : ' $newPart'))
                      .trim();
          if (onResult != null && _currentText.isNotEmpty) {
            onResult!(_currentText);
          }
        },
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 10),
        localeId: 'en_US',
        cancelOnError: false,
        partialResults: true,
        listenMode: stt.ListenMode.dictation,
      );
    } catch (_) {}
  }

  Future<void> startListening() async {
    if (!_isInitialized) {
      await initialize();
    }

    if (!_isInitialized || _userWantsListening) return;

    try {
      _userWantsListening = true;
      _currentText = '';
      _accumulatedText = '';
      await _doListen();
    } catch (e) {
      _userWantsListening = false;
    }
  }

  Future<void> stopListening() async {
    if (!_userWantsListening) return;

    try {
      final String finalText = _currentText.trim();
      _userWantsListening = false;
      _currentText = '';
      _accumulatedText = '';
      await _speech.stop();
      if (finalText.isNotEmpty && onResult != null) {
        onResult!(finalText);
      }
    } catch (e) {
      _userWantsListening = false;
      _currentText = '';
      _accumulatedText = '';
    }
  }

  void dispose() {
    _speech.stop();
    _speech.cancel();
  }

  bool get isListening => _userWantsListening;
  bool get isAvailable => _isInitialized;
}
