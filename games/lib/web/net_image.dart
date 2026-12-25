import 'package:cached_network_image/cached_network_image.dart' as cni;
import 'package:cached_network_image_platform_interface/cached_network_image_platform_interface.dart';

// Mặc định của thư viện trên web (HtmlImage) đôi khi tạo texture rỗng, hình ra
// ô đen (thấy rõ ở game Let's count). HttpGet giải mã từ byte nên không bị.
class CachedNetworkImage extends cni.CachedNetworkImage {
  CachedNetworkImage({
    super.key,
    required super.imageUrl,
    super.imageBuilder,
    super.placeholder,
    super.progressIndicatorBuilder,
    super.errorWidget,
    super.fadeOutDuration,
    super.fadeOutCurve,
    super.fadeInDuration,
    super.fadeInCurve,
    super.width,
    super.height,
    super.fit,
    super.alignment,
    super.repeat,
    super.color,
    super.filterQuality,
    super.colorBlendMode,
    super.placeholderFadeInDuration,
    super.memCacheWidth,
    super.memCacheHeight,
    super.cacheKey,
    super.useOldImageOnUrlChange,
    super.errorListener,
  }) : super(imageRenderMethodForWeb: ImageRenderMethodForWeb.HttpGet);
}

class CachedNetworkImageProvider extends cni.CachedNetworkImageProvider {
  const CachedNetworkImageProvider(super.url, {super.scale, super.errorListener, super.cacheKey})
    : super(imageRenderMethodForWeb: ImageRenderMethodForWeb.HttpGet);
}
