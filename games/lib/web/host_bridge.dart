import 'dart:convert';
import 'dart:js_interop';

@JS('mingoHost.emit')
external void _emit(JSString json);
@JS('mingoHost.subscribe')
external void _subscribe(JSFunction callback);
@JS('mingoRecorder.start')
external JSPromise<JSAny?> recorderStart(JSFunction onLevel);
@JS('mingoRecorder.stop')
external JSPromise<JSString> recorderStop();

/// Trao đổi với trang chủ quản. Trang gửi `mingo.init`, game gửi lại
/// ready / gameStart / gameComplete / lessonComplete.
class HostBridge {
  static String speechUrl = '/api/speech/evaluate';

  static void emit(String type, [Map<String, dynamic> data = const {}]) =>
      _emit(jsonEncode({'type': 'mingo.$type', ...data}).toJS);

  static void listen(void Function(Map<String, dynamic> message) onMessage) => _subscribe(
    ((JSString json) => onMessage(jsonDecode(json.toDart) as Map<String, dynamic>)).toJS,
  );
}
