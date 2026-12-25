{{flutter_js}}
{{flutter_build_config}}
// Dùng CanvasKit đi kèm thay vì tải từ gstatic; không đăng ký service worker
// để bản game mới có hiệu lực ngay.
_flutter.loader.load({ config: { canvasKitBaseUrl: 'canvaskit/' } });
