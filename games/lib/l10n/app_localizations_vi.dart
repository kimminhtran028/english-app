// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get my_profile => 'Hồ Sơ Cá Nhân';

  @override
  String get your_liked_videos => 'Video bạn đã thích';

  @override
  String get no_video => 'Không có video';

  @override
  String get privacy_policy => 'Chính Sách Bảo Mật';

  @override
  String get log_out => 'Đăng xuất';

  @override
  String get loading => 'Đang tải...';

  @override
  String get setting => 'Cài Đặt';

  @override
  String get change_password => 'Đổi Mật Khẩu';

  @override
  String get good_to_see_you => 'Rất vui được gặp bạn';

  @override
  String get point => 'Điểm';

  @override
  String get word_scramble => 'Sắp Xếp Từ';

  @override
  String get spot_the_difference => 'Tìm Điểm Khác Biệt';

  @override
  String get match_the_picture => 'Ghép Hình Ảnh';

  @override
  String get translate_and_listen => 'Dịch & Nghe';

  @override
  String get conversation => 'Hội Thoại';

  @override
  String get arrange_words => 'Sắp xếp từ';

  @override
  String get memory => 'Trí Nhớ';

  @override
  String get unscramble_letters_summary =>
      'Sắp xếp các chữ cái để khớp với hình ảnh bên dưới';

  @override
  String get choose_correct_picture_summary => 'Chọn hình ảnh gần đúng nhất';

  @override
  String get match_picture_word_summary => 'Ghép hình ảnh với từ đúng';

  @override
  String get translate_vietnamese_summary =>
      'Sắp xếp từ tiếng Việt để dịch câu tiếng Anh';

  @override
  String get network_error_title => 'Úi!';

  @override
  String get network_error_message =>
      'Chúng tôi không thể kết nối với hệ thống máy chủ. Vui lòng kiểm tra kết nối mạng của bạn và thử lại.';

  @override
  String get auth_error_generic => 'Có lỗi xảy ra, vui lòng thử lại sau.';

  @override
  String get ok => 'OK';

  @override
  String get word_scramble_title => 'SẮP XẾP TỪ';

  @override
  String get correct => 'Đúng rồi!';

  @override
  String get incorrect => 'Sai rồi';

  @override
  String get skip => 'Bỏ qua';

  @override
  String get check_it => 'Kiểm tra';

  @override
  String get try_again => 'Thử lại';

  @override
  String get next => 'Tiếp theo';

  @override
  String get translate => 'Dịch';

  @override
  String get translate_into_vietnamese => 'Dịch sang tiếng Việt';

  @override
  String get select_here => 'Chọn ở đây';

  @override
  String get match_the_picture_title => 'Ghép Hình Ảnh';

  @override
  String get choose_picture_for_word => 'Chọn hình ảnh cho từ đã cho';

  @override
  String get spot_the_difference_title => 'Tìm Điểm Khác Biệt';

  @override
  String get choose_almost_correct_picture => 'Chọn hình ảnh gần đúng nhất';

  @override
  String get find_my_name_title => 'Tên Của Tôi Là Gì?';

  @override
  String get choose_name_for_picture => 'Nhìn vào hình ảnh và tìm tên đúng';

  @override
  String get count_items_and_choose_number =>
      'Đếm các vật phẩm và chọn số đúng.';

  @override
  String get mix_mode_title => 'Chế độ Mix';

  @override
  String get mix_mode_description =>
      'Chơi liên tiếp nhiều mini game với chuyển cảnh mượt mà.';

  @override
  String get mix_mode_select_lesson => 'Chọn bài';

  @override
  String get mix_mode_play_button => 'Chơi bài học';

  @override
  String get mix_mode_loading => 'Đang chuẩn bị trò chơi...';

  @override
  String get mix_mode_error => 'Không thể tải bài học lúc này.';

  @override
  String get mix_mode_retry => 'Thử lại';

  @override
  String get mix_mode_completed => 'Tuyệt! Bạn đã hoàn thành bài mix này.';

  @override
  String get mix_mode_end_lesson_title => 'Tuyệt vời!!! Bạn làm được rồi!';

  @override
  String get mix_mode_end_lesson_subtitle =>
      'Tiếp tục nào! Bạn đang làm rất tốt! 🦩';

  @override
  String get mix_mode_end_lesson_button => 'Tiếp tục';

  @override
  String get mix_mode_placeholder_instruction =>
      'Bấm Next để mô phỏng hoàn thành lượt chơi.';

  @override
  String get error_loading_games => 'Không thể tải danh sách game lúc này.';

  @override
  String get retry => 'Thử lại';

  @override
  String get no_books => 'Hiện tại không có sách nào.';

  @override
  String get no_units => 'Không có unit nào cho cuốn sách này.';

  @override
  String get no_lessons => 'Không có bài học nào cho unit này.';

  @override
  String get no_find_and_circle_items => 'Không có câu đố tìm chữ nào.';

  @override
  String get no_listen_and_circle_items =>
      'Không có bài Listen and circle nào.';

  @override
  String mix_mode_lesson_label(int lesson) {
    return 'Bài $lesson';
  }
}
