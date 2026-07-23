import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../services/design_service.dart';
import '../misc/screen_scaffold.dart';
import '../misc/header_app.dart';
import '../misc/slide_route.dart';

class ImageCarousel extends StatefulWidget {
  final List<String> images;
  final double height;
  final Widget? placeholder;

  const ImageCarousel({
    super.key,
    required this.images,
    this.height = 280,
    this.placeholder,
  });

  @override
  State<ImageCarousel> createState() => _ImageCarouselState();
}

class _ImageCarouselState extends State<ImageCarousel> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    if (widget.images.isEmpty) {
      return Container(
        width: double.infinity,
        height: widget.height,
        decoration: BoxDecoration(
          color: theme.muted,
          border: Border(bottom: BorderSide(color: theme.border, width: 1)),
        ),
        child: widget.placeholder ?? const SizedBox.shrink(),
      );
    }

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: widget.height,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() => _currentPage = index);
            },
            itemCount: widget.images.length,
            itemBuilder: (context, index) {
              final imageUrl = widget.images[index];
              return Container(
                decoration: BoxDecoration(
                  color: theme.muted,
                  border: Border(
                    bottom: BorderSide(color: theme.border, width: 1),
                  ),
                ),
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      SlideRoute(
                        page: _FullscreenZoomImage(imageUrl: imageUrl),
                      ),
                    );
                  },
                  child: Center(
                    child: Image(
                      image: DesignService.getSizedImageProvider(
                        imageUrl,
                        cacheWidth: 1200,
                      ),
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (context, error, stackTrace) =>
                          widget.placeholder ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.images.length > 1) _buildPageIndicators(context),
      ],
    );
  }

  Widget _buildPageIndicators(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(widget.images.length, (index) {
          final isActive = index == _currentPage;
          return GestureDetector(
            onTap: () {
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: isActive ? 8 : 6,
              height: isActive ? 8 : 6,
              decoration: BoxDecoration(
                color: isActive ? theme.primary : theme.border,
                shape: BoxShape.circle,
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _FullscreenZoomImage extends StatelessWidget {
  final String imageUrl;

  const _FullscreenZoomImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      bodyColor: const Color(0xFF000000),
      statusBarColor: const Color(0xFF000000),
      header: AppHeader(
        showBackButton: true,
        title: 'Image',
        backgroundColor: const Color(0xFF000000),
        showBorder: false,
        titleStyle: AppTextStyles.subheading.copyWith(
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w600,
        ),
        onBack: () => Navigator.of(context).pop(),
      ),
      children: [
        Expanded(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Center(
              child: Image(
                image: DesignService.getSizedImageProvider(
                  imageUrl,
                  cacheWidth: 1400,
                ),
                fit: BoxFit.contain,
                // Image defaults to FilterQuality.low; this view lets users
                // pinch-zoom up to 5x, where low-quality bilinear sampling
                // is especially visible.
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
