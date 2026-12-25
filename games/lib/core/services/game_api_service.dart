/// Trên web, trang chủ quản luôn đưa sẵn nội dung bài học nên game không tự
/// gọi máy chủ. Game nào gọi tới đây nghĩa là thiếu nội dung.
class GameApiService {
  Future<Map<String, dynamic>> fetchGameData({
    required int gameId,
    int startRecord = 0,
    int pageSize = 20,
  }) async => throw StateError('Game $gameId không có nội dung bài học');
}
