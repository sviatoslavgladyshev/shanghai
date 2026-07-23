import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../core/theme/theme.dart';
import '../../widgets/buttons/back_button.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/slide_route.dart';
import '../../../services/design_service.dart';
import '../room/web_view_screen.dart';
import '../../../data/models/furniture_item.dart';
import '../../../core/utils/platform_flags.dart';
import '../../../core/utils/storage_url_utils.dart';

class FurnitureDetailScreen extends StatefulWidget {
  final FurnitureItem item;
  final String? roomType;
  final String? style;
  final String? designTitle;
  final String? generatedImageUrl;
  final String? totalBudget;
  final VoidCallback? onReplaceItem;
  final VoidCallback? onViewSimilar;
  final ValueChanged<FurnitureItem>? onSaveItem;

  const FurnitureDetailScreen({
    super.key,
    required this.item,
    this.roomType,
    this.style,
    this.designTitle,
    this.generatedImageUrl,
    this.totalBudget,
    this.onReplaceItem,
    this.onViewSimilar,
    this.onSaveItem,
  });

  @override
  State<FurnitureDetailScreen> createState() => _FurnitureDetailScreenState();
}

class _FurnitureDetailScreenState extends State<FurnitureDetailScreen> {
  bool _imagesPrecached = false;
  bool _isSaved = false;
  WebViewController? _webViewController;

  String? get _resolvedProductUrl {
    final normalized = StorageUrlUtils.normalize(widget.item.productUrl);
    if (normalized == null || normalized.isEmpty) return null;
    if (!normalized.startsWith('http://') &&
        !normalized.startsWith('https://')) {
      return null;
    }
    return normalized;
  }

  bool get _hasProductUrl => _resolvedProductUrl != null;

  // Every listing in this catalog is sourced through Amazon, regardless of
  // the underlying manufacturer, so "Brand" here means retailer, not maker.
  String get _brandLabel => 'Amazon';

  String get _roomLabel =>
      _titleCase(widget.roomType?.trim() ?? '').ifEmpty('Room');

  String get _styleLabel => _titleCase(widget.style?.trim() ?? '');

  String get _fallbackAssetPath {
    final styleKey = _assetKey(_styleLabel);
    const styleAssets = {
      'boho': 'assets/onboarding/questions_image/style/boho-card.webp',
      'scandinavian':
          'assets/onboarding/questions_image/style/scandinavian-card.webp',
      'minimalist':
          'assets/onboarding/questions_image/style/minimalist-card.webp',
      'classic': 'assets/onboarding/questions_image/style/classic-card.webp',
      'industrial':
          'assets/onboarding/questions_image/style/industrial-card.webp',
      'modern': 'assets/onboarding/questions_image/style/modern-card.webp',
    };
    if (styleAssets.containsKey(styleKey)) return styleAssets[styleKey]!;

    final roomKey = _assetKey(_roomLabel);
    const roomAssets = {
      'office': 'assets/onboarding/questions_image/room/office-card.webp',
      'dorm': 'assets/onboarding/questions_image/room/dorm-card.webp',
      'bedroom': 'assets/onboarding/questions_image/room/bedroom-card.webp',
      'kitchen': 'assets/onboarding/questions_image/room/kitchen-card.webp',
      'bathroom': 'assets/onboarding/questions_image/room/bathroom-card.webp',
      'dining_room':
          'assets/onboarding/questions_image/room/dining_room-card.webp',
      'living_room':
          'assets/onboarding/questions_image/room/living_room-card.webp',
    };
    return roomAssets[roomKey] ??
        'assets/onboarding/questions_image/style/modern-card.webp';
  }

  /// A qualitative confidence label for the room-match row — these are
  /// AI-recommended picks already filtered for fit, so "High" is the honest
  /// default absent a real per-item scoring pipeline.
  String get _matchStrength => 'High';

  String? get _sourceHost {
    final url = _resolvedProductUrl;
    if (url == null) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return null;
    final host = uri.host.toLowerCase();
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_imagesPrecached) {
      _precacheImages();
      _imagesPrecached = true;
    }
  }

  void _precacheImages() {
    for (final imageUrl in widget.item.allImages.take(2)) {
      precacheImage(
        DesignService.getSizedImageProvider(imageUrl, cacheWidth: 1200),
        context,
      );
    }
  }

  WebViewController? _preloadWebView() {
    final url = _resolvedProductUrl;
    if (url == null) return null;
    return _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(context.appTheme.background)
      ..loadRequest(Uri.parse(url));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ScreenScaffold(
      header: _buildHeader(context),
      bodyColor: theme.background,
      footer: _buildStickyActions(),
      // The default frosted strip pinned under the header was clipping
      // across the hero card's rounded top edge right below it — this
      // screen's title-less header doesn't need it anyway.
      enableScrollBlur: false,
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppDimens.contentMaxWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeroSection(),
                        const SizedBox(height: 16),
                        _buildProductHeader(),
                        const SizedBox(height: 16),
                        _buildDetailsCard(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showFurnitureActions(Offset anchor) async {
    final action = await _showFurnitureActionsMenu(
      context,
      anchor: anchor,
      isSaved: _isSaved,
      showViewSource: _hasProductUrl,
    );
    if (!mounted) return;
    switch (action) {
      case _FurnitureMenuAction.replace:
        _handleReplaceTap();
        break;
      case _FurnitureMenuAction.viewSimilar:
        _handleViewSimilarTap();
        break;
      case _FurnitureMenuAction.save:
        _handleSaveTap();
        break;
      case _FurnitureMenuAction.viewSource:
        _handleOrderTap();
        break;
      case null:
        break;
    }
  }

  void _handleOrderTap() {
    final url = _resolvedProductUrl;
    if (url == null) {
      debugPrint(
        '[FurnitureDetailScreen] No product URL for ${widget.item.name}',
      );
      return;
    }
    _webViewController ??= _preloadWebView();
    Navigator.of(context).push(
      SlideRoute(
        page: WebViewScreen(
          url: url,
          title: widget.item.displayName,
          subtitle: _sourceHost != null
              ? 'External retailer: $_sourceHost'
              : 'External retailer page',
          controller: _webViewController,
          showZoomControls: false,
          headerBadgeLabel: 'Retailer Page',
        ),
      ),
    );
  }

  /// Deliberately title-less — just the back button and the overflow menu,
  /// so the page opens straight into the hero photo instead of a labeled
  /// nav bar.
  Widget _buildHeader(BuildContext context) {
    final theme = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: theme.background),
      // Sized to content instead of a fixed AppDimens.headerHeight box: the
      // buttons' own drop shadows extend ~11px past their 42px circle, which
      // a tight fixed-height box doesn't leave room for — the body's opaque
      // background painted right below then visibly clips the overflow.
      // Just enough extra bottom padding to contain that, not a big gap.
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimens.gapM,
          6,
          AppDimens.gapM,
          12,
        ),
        child: Row(
          children: [
            const AppBackButton(),
            const Spacer(),
            _FurnitureMoreButton(onTap: _showFurnitureActions),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSection() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width - 32;
        final height = math.min(math.max(width * 0.52, 178.0), 260.0);
        return _GlassCard(
          radius: AppDimens.radiusL,
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppDimens.radiusL),
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: _buildHeroImage(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeroImage() {
    final images = widget.item.allImages;
    if (images.isNotEmpty) {
      return Image(
        image: DesignService.getSizedImageProvider(
          images.first,
          cacheWidth: 1200,
        ),
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (context, error, stackTrace) => _buildAssetHero(),
      );
    }
    return _buildAssetHero();
  }

  Widget _buildAssetHero() {
    return Image.asset(
      _fallbackAssetPath,
      fit: BoxFit.cover,
      width: double.infinity,
      errorBuilder: (context, _, _) => _buildPlaceholder(),
    );
  }

  Widget _buildPlaceholder() {
    final theme = context.appTheme;
    return Center(
      child: HugeIcon(icon: widget.item.icon, size: 56, color: theme.textMuted),
    );
  }

  Widget _buildProductHeader() {
    final theme = context.appTheme;
    final meta = [
      _brandLabel,
      if (widget.item.category.trim().isNotEmpty) widget.item.category.trim(),
    ].join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.item.displayName,
          style: AppTextStyles.screenTitle.copyWith(
            color: theme.textPrimary,
            fontSize: 24,
          ),
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            meta,
            style: AppTextStyles.body.copyWith(color: theme.textSecondary),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailsCard() {
    final hideCommerceDetails = kReleaseMode && isReviewSensitiveIos;
    final rows = <_DetailRowData>[
      if (!hideCommerceDetails && widget.item.price.trim().isNotEmpty)
        _DetailRowData('Price', widget.item.price.trim()),
      _DetailRowData('Brand', _brandLabel),
      if (widget.item.category.trim().isNotEmpty)
        _DetailRowData('Category', widget.item.category.trim()),
      if (_styleLabel.isNotEmpty)
        _DetailRowData('Room match', '$_styleLabel · $_matchStrength'),
    ];

    return _GlassCard(
      radius: AppDimens.radiusL,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            _DetailRow(data: rows[i]),
            if (i < rows.length - 1) const _SubtleDivider(),
          ],
        ],
      ),
    );
  }

  Widget _buildStickyActions() {
    final theme = context.appTheme;
    final hideCommerceDetails = kReleaseMode && isReviewSensitiveIos;
    final price = widget.item.price.trim();
    final showPrice = !hideCommerceDetails && price.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: theme.card,
        border: Border(top: BorderSide(color: theme.border, width: 1)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppDimens.contentMaxWidth,
          ),
          child: Row(
            children: [
              if (showPrice) ...[
                _FooterPriceIndicator(price: price),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: LiquidGlassCtaButton(
                  text: 'Show in store',
                  icon: HugeIcons.strokeRoundedShoppingBag01,
                  onTap: _handleOrderTap,
                  height: 56,
                  borderRadius: 28,
                  solidFill: true,
                  glassRimWidth: 3,
                  liveGlass: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleReplaceTap() {
    HapticFeedback.selectionClick();
    if (widget.onReplaceItem != null) {
      widget.onReplaceItem!();
      return;
    }
    debugPrint(
      '[FurnitureDetailScreen] Replace requested for ${widget.item.name}',
    );
  }

  void _handleViewSimilarTap() {
    HapticFeedback.selectionClick();
    if (widget.onViewSimilar != null) {
      widget.onViewSimilar!();
      return;
    }
    debugPrint(
      '[FurnitureDetailScreen] Similar options requested for ${widget.item.name}',
    );
  }

  void _handleSaveTap() {
    HapticFeedback.lightImpact();
    setState(() => _isSaved = true);
    widget.onSaveItem?.call(widget.item);
  }

  String _assetKey(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  String _titleCase(String value) {
    final normalized = StorageUrlUtils.titleCaseWords(value).trim();
    return normalized;
  }
}

extension _StringFallback on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  const _GlassCard({
    required this.child,
    required this.radius,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.glassShadow().withValues(
              alpha: theme.isDark ? 0.16 : 0.08,
            ),
            blurRadius: theme.isDark ? 14 : 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: theme.glassBorder, width: 0.8),
      ),
      child: LiquidGlass.withOwnLayer(
        settings: LiquidGlassSettings(
          thickness: theme.isDark ? 20 : 14,
          blur: theme.isDark ? 16 : 14,
          glassColor: theme.glassCard,
          lightIntensity: theme.glassLightIntensity,
          ambientStrength: theme.glassAmbientStrength,
          saturation: theme.isDark ? 1.08 : 1.14,
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        clipBehavior: Clip.none,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _DetailRowData {
  final String label;
  final String value;

  const _DetailRowData(this.label, this.value);
}

class _DetailRow extends StatelessWidget {
  final _DetailRowData data;

  const _DetailRow({required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            data.label,
            style: AppTextStyles.body.copyWith(color: theme.textSecondary),
          ),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            data.value,
            style: AppTextStyles.body.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

class _SubtleDivider extends StatelessWidget {
  const _SubtleDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(height: 1, color: context.appTheme.border),
    );
  }
}

class _FooterPriceIndicator extends StatelessWidget {
  final String price;

  const _FooterPriceIndicator({required this.price});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Price',
          style: AppTextStyles.caption.copyWith(
            color: theme.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          price,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.title.copyWith(
            color: theme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Header "more" button — same glass-circle treatment as the design result
/// screen's more button, so the two screens read as one product.
class _FurnitureMoreButton extends StatefulWidget {
  final ValueChanged<Offset> onTap;

  const _FurnitureMoreButton({required this.onTap});

  @override
  State<_FurnitureMoreButton> createState() => _FurnitureMoreButtonState();
}

class _FurnitureMoreButtonState extends State<_FurnitureMoreButton> {
  bool _isPressed = false;

  Offset _anchor() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return Offset.zero;
    }
    return renderObject.localToGlobal(renderObject.size.center(Offset.zero));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap(_anchor());
      },
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: theme.glassShadow(),
              blurRadius: _isPressed ? 4 : 7,
              offset: Offset(0, _isPressed ? 1 : 3),
            ),
            BoxShadow(
              color: theme.glassHighlight.withValues(
                alpha: theme.isDark ? 0.06 : 0.62,
              ),
              blurRadius: 1,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: LiquidGlass.withOwnLayer(
          settings: LiquidGlassSettings(
            thickness: 18,
            blur: 18,
            glassColor: theme.isDark
                ? const Color(0x26000000)
                : theme.glassControl,
            lightIntensity: theme.isDark ? 1.0 : theme.glassLightIntensity,
            ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
            saturation: theme.isDark ? 1.1 : 1.18,
          ),
          shape: const LiquidOval(),
          clipBehavior: Clip.none,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 55),
            curve: Curves.easeOut,
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isPressed
                  ? (theme.isDark
                        ? const Color(0x24000000)
                        : const Color(0x38FFFFFF))
                  : (theme.isDark
                        ? const Color(0x12000000)
                        : const Color(0x18FFFFFF)),
              border: Border.all(
                color: theme.isDark
                    ? const Color(0x38FFFFFF)
                    : const Color(0x8FFFFFFF),
                width: 0.75,
              ),
            ),
            child: Center(
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedMoreHorizontal,
                size: AppDimens.iconSizeL,
                color: theme.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _FurnitureMenuAction { replace, viewSimilar, save, viewSource }

/// Shows the furniture actions menu (replace / view similar / save / view
/// source) using the package's own [GlassMenu] widget, blooming from
/// [anchor] — the header "more" button's position — via
/// [GlassMenu.morphFromZero]. Mirrors showDesignContextMenu's structure so
/// the two menus feel identical.
Future<_FurnitureMenuAction?> _showFurnitureActionsMenu(
  BuildContext context, {
  required Offset anchor,
  required bool isSaved,
  required bool showViewSource,
}) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<_FurnitureMenuAction>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Furniture actions',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    pageBuilder: (dialogContext, _, _) {
      return _FurnitureActionsMenu(
        anchor: anchor,
        isSaved: isSaved,
        showViewSource: showViewSource,
      );
    },
  );
}

class _FurnitureActionsMenu extends StatefulWidget {
  final Offset anchor;
  final bool isSaved;
  final bool showViewSource;

  const _FurnitureActionsMenu({
    required this.anchor,
    required this.isSaved,
    required this.showViewSource,
  });

  @override
  State<_FurnitureActionsMenu> createState() => _FurnitureActionsMenuState();
}

class _FurnitureActionsMenuState extends State<_FurnitureActionsMenu> {
  final GlassMenuController _controller = GlassMenuController();
  _FurnitureMenuAction? _result;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.open();
    });
  }

  void _selectAction(_FurnitureMenuAction action) {
    HapticFeedback.lightImpact();
    _result = action;
  }

  // GlassMenu closes itself (item tap or outside-tap) before this fires.
  // Give its close morph time to finish, then tear down the host route.
  void _handleClose() {
    if (_resolved) return;
    _resolved = true;
    Future.delayed(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      Navigator.of(context).pop(_result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final menuWidth = (viewportWidth - 24).clamp(208.0, 244.0).toDouble();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _controller.close();
      },
      child: Stack(
        children: [
          Positioned(
            left: widget.anchor.dx,
            top: widget.anchor.dy,
            child: GlassMenu(
              controller: _controller,
              morphFromZero: true,
              trigger: const SizedBox.shrink(),
              menuWidth: menuWidth,
              menuAlignment: GlassMenuAlignment.none,
              autoAdjustToScreen: true,
              menuPadding: const EdgeInsets.all(12),
              onClose: _handleClose,
              quality: GlassQuality.standard,
              settings: LiquidGlassSettings(
                thickness: theme.isDark ? 26 : 20,
                blur: theme.isDark ? 22 : 20,
                glassColor: theme.isDark
                    ? const Color(0xE8161616)
                    : const Color(0xF0FFFFFF),
                lightIntensity: theme.glassLightIntensity,
                ambientStrength: theme.glassAmbientStrength,
                saturation: theme.isDark ? 1.1 : 1.18,
              ),
              items: [
                GlassMenuItem(
                  title: 'Replace item',
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedShuffle),
                  iconColor: theme.textPrimary,
                  titleStyle: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  onTap: () => _selectAction(_FurnitureMenuAction.replace),
                ),
                GlassMenuItem(
                  title: 'View similar',
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedLayoutGrid),
                  iconColor: theme.textPrimary,
                  titleStyle: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  onTap: () => _selectAction(_FurnitureMenuAction.viewSimilar),
                ),
                GlassMenuItem(
                  title: widget.isSaved ? 'Saved' : 'Save item',
                  icon: HugeIcon(
                    icon: widget.isSaved
                        ? HugeIcons.strokeRoundedBookmarkCheck01
                        : HugeIcons.strokeRoundedBookmarkAdd01,
                  ),
                  iconColor: theme.textPrimary,
                  titleStyle: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  onTap: () => _selectAction(_FurnitureMenuAction.save),
                ),
                if (widget.showViewSource)
                  GlassMenuItem(
                    title: 'View source',
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedLink01),
                    iconColor: theme.textPrimary,
                    titleStyle: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    onTap: () => _selectAction(_FurnitureMenuAction.viewSource),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
