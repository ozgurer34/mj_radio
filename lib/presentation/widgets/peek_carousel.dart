import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// fan_carousel_image_slider paketinin "Type 1" görünümüne benzer bir efekt:
/// ortadaki görsel büyük/net, yanlardakiler küçük/soluk şekilde kısmen
/// görünür. Yeni bir pakete gerek kalmadan sade bir PageView + ölçekleme
/// (Transform.scale) ile elde ediliyor - böylece dark tema/accent renklerle
/// tam uyumlu kalıyor.
class PeekCarousel extends StatefulWidget {
  final List<String> imageUrls;
  final void Function(int index) onTapImage;
  final double height;

  const PeekCarousel({
    super.key,
    required this.imageUrls,
    required this.onTapImage,
    this.height = 180,
  });

  @override
  State<PeekCarousel> createState() => _PeekCarouselState();
}

class _PeekCarouselState extends State<PeekCarousel> {
  late final PageController _controller;
  double _page = 0;

  @override
  void initState() {
    super.initState();
    // Tek görselde tam genişlik, birden fazlaysa yanlardan "peek" görünsün.
    final viewportFraction = widget.imageUrls.length > 1 ? 0.72 : 1.0;
    _controller = PageController(viewportFraction: viewportFraction);
    _controller.addListener(() {
      setState(() => _page = _controller.page ?? 0);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrls.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: widget.height,
      child: PageView.builder(
        controller: _controller,
        itemCount: widget.imageUrls.length,
        itemBuilder: (context, index) {
          final diff = (index - _page).abs().clamp(0.0, 1.0);
          final scale = 1 - (diff * 0.22); // merkezden uzaklaştıkça küçülür
          final opacity = 1 - (diff * 0.55); // ve soluklaşır

          return Center(
            child: GestureDetector(
              onTap: () => widget.onTapImage(index),
              child: Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity.clamp(0.35, 1.0),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: CachedNetworkImage(
                        imageUrl: widget.imageUrls[index],
                        fit: BoxFit.cover,
                        width: double.infinity,
                        placeholder: (_, _) => Container(
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                        errorWidget: (_, _, _) => Container(
                          color: Colors.white.withValues(alpha: 0.05),
                          child: const Center(
                            child: Icon(
                              Icons.broken_image_rounded,
                              color: Colors.white38,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
