import 'package:flutter/foundation.dart';

/// Báo tiến độ preload: đã xong [completed] trên tổng [total] việc.
///
/// [total] bằng 0 nghĩa là chưa biết khối lượng — đang fetch mạng, hoặc game
/// này không có việc nào để đếm. Danh sách [tasks] rỗng cũng phát `(0, 0)`: hai
/// ca này trùng tín hiệu, nhưng phía nhận đối xử giống nhau (bò theo sàn thời
/// lượng) nên không cần tách ra.
typedef PreloadProgressCallback = void Function(int completed, int total);

/// Await toàn bộ [tasks], gọi [onProgress] mỗi lần một task settle.
///
/// Task lỗi vẫn tính là đã settle: một ảnh 404 không được phép làm kẹt thanh
/// tiến độ. Phát [onProgress] một lần với `(0, tasks.length)` ngay đầu để phía
/// nhận biết tổng khối lượng trước khi task đầu tiên xong.
Future<void> waitWithProgress(
  List<Future<void>> tasks, {
  PreloadProgressCallback? onProgress,
}) async {
  final int total = tasks.length;
  onProgress?.call(0, total);
  if (total == 0) {
    return;
  }

  int completed = 0;
  await Future.wait(
    tasks.map((Future<void> task) async {
      try {
        await task;
      } catch (error) {
        // Nuốt lỗi từng task — phần còn lại vẫn phải chạy tiếp. Nhưng vẫn phải
        // log: trước đây Future.wait để lỗi nổi lên cho caller debugPrint, bỏ
        // hẳn thì một asset hỏng sẽ mất dấu hoàn toàn.
        debugPrint('waitWithProgress: task failed: $error');
      } finally {
        completed++;
        onProgress?.call(completed, total);
      }
    }),
  );
}
