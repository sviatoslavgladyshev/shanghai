import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import '../../widgets/misc/app_state_widgets.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/header_app.dart';

class WebViewScreen extends StatefulWidget {
  final String url;
  final String? title;
  final String? subtitle;
  final WebViewController? controller;
  final bool showZoomControls;
  final String? headerBadgeLabel;
  final bool useLiquidGlassFrame;

  const WebViewScreen({
    super.key,
    required this.url,
    this.title,
    this.subtitle,
    this.controller,
    this.showZoomControls = true,
    this.headerBadgeLabel,
    this.useLiquidGlassFrame = false,
  });

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  double _zoomFactor = 1.0;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _isLoading = false;
      _enablePageZoom();
    } else {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              _enablePageZoom();
              if (mounted) setState(() => _isLoading = false);
            },
            onWebResourceError: (_) {
              if (mounted) setState(() => _isLoading = false);
            },
          ),
        )
        ..loadRequest(Uri.parse(widget.url));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.setBackgroundColor(context.appTheme.background);
  }

  Future<void> _enablePageZoom() async {
    await _controller.runJavaScript('''
      (function() {
        var existing = document.querySelector('meta[name="viewport"]');
        var content = 'width=device-width, initial-scale=1.0, maximum-scale=5.0, user-scalable=yes';
        if (existing) {
          existing.setAttribute('content', content);
        } else {
          var meta = document.createElement('meta');
          meta.name = 'viewport';
          meta.content = content;
          document.head.appendChild(meta);
        }
      })();
    ''');
  }

  Future<void> _zoomBy(double delta) async {
    _zoomFactor = (_zoomFactor + delta).clamp(0.5, 3.0);
    await _controller.runJavaScript(
      'document.body.style.zoom = "$_zoomFactor";',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final webContent = Stack(
      children: [
        Positioned.fill(child: WebViewWidget(controller: _controller)),
        if (_isLoading)
          AppLoadingState(
            title: widget.headerBadgeLabel == null
                ? 'Loading page'
                : 'Opening retailer page',
            subtitle: widget.subtitle ?? widget.title ?? 'Preparing content',
          ),
      ],
    );

    return ScreenScaffold(
      header: AppHeader(
        showBackButton: true,
        showZoomControls:
            widget.showZoomControls && widget.headerBadgeLabel == null,
        title: widget.title ?? 'Page',
        subtitle: widget.subtitle,
        onZoomIn: () => _zoomBy(0.2),
        onZoomOut: () => _zoomBy(-0.2),
        actions: widget.headerBadgeLabel == null
            ? null
            : [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.card,
                    borderRadius: BorderRadius.circular(AppDimens.radiusFull),
                    border: Border.all(color: theme.border, width: 1),
                  ),
                  child: Text(
                    widget.headerBadgeLabel!,
                    style: AppTextStyles.caption.copyWith(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
      ),
      bodyColor: theme.background,
      includeBottomSafeArea: false,
      children: [
        Expanded(
          child: widget.useLiquidGlassFrame
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: theme.shadow.withValues(
                            alpha: theme.isDark ? 0.3 : 0.1,
                          ),
                          blurRadius: 22,
                          offset: const Offset(0, 9),
                        ),
                      ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: theme.isDark
                            ? const Color(0x42FFFFFF)
                            : theme.glassBorder,
                        width: 0.9,
                      ),
                    ),
                    child: LiquidGlass.withOwnLayer(
                      settings: LiquidGlassSettings(
                        thickness: 24,
                        blur: 20,
                        glassColor: theme.isDark
                            ? const Color(0x24000000)
                            : theme.glassCard,
                        lightIntensity: theme.glassLightIntensity,
                        ambientStrength: theme.glassAmbientStrength,
                        saturation: theme.isDark ? 1.1 : 1.18,
                      ),
                      shape: const LiquidRoundedSuperellipse(borderRadius: 24),
                      clipBehavior: Clip.none,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: webContent,
                      ),
                    ),
                  ),
                )
              : webContent,
        ),
      ],
    );
  }
}
