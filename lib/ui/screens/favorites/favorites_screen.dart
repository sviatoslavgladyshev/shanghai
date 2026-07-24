import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';
import '../../../data/models/design.dart';
import '../../../data/models/furniture_item.dart';
import '../../../services/auth_service.dart';
import '../../../services/design_share_service.dart';
import '../../../services/design_service.dart';
import '../../../services/model_cache_service.dart';
import '../../../services/room_service.dart';
import '../../widgets/cards/design_card.dart';
import '../../widgets/misc/slide_route.dart';
import '../../widgets/modals/confirm_dialog.dart';
import '../../widgets/modals/design_context_menu.dart';
import '../auth/auth_required_prompt.dart';
import '../design/design_result_screen.dart';
import '../shared/header_provider.dart';

class FavoritesScreen extends StatefulWidget implements HeaderProvider {
  final List<Design>? previewDesigns;

  const FavoritesScreen({super.key, this.previewDesigns});

  @override
  Widget? get header => null;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen>
    with AutomaticKeepAliveClientMixin<FavoritesScreen> {
  List<Design> _favorites = [];
  bool _isLoading = true;
  StreamSubscription<List<Design>>? _subscription;

  bool get _isPreview => widget.previewDesigns != null;
  bool get _isGuest => !_isPreview && AuthService.isGuestSession;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final previewDesigns = widget.previewDesigns;
    if (previewDesigns != null) {
      _favorites = previewDesigns
          .take(3)
          .map((design) => design.copyWith(isFavorite: true))
          .toList(growable: false);
      _isLoading = false;
      return;
    }

    if (!_isGuest) {
      _subscription = DesignService.watchFavoriteDesigns().listen((designs) {
        if (!mounted) return;
        setState(() {
          _favorites = designs;
          _isLoading = false;
        });
      });
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _promptForSignIn() {
    return showAuthRequiredPrompt(
      context,
      title: 'Create an account to save favorites',
      message:
          'Create an account to favorite designs and keep them available across devices.',
    );
  }

  Future<void> _openDesign(Design design) async {
    final generatedConcepts = design.generatedConceptsData.isNotEmpty
        ? RoomService.parseGeneratedConcepts({
            'generatedConcepts': design.generatedConceptsData,
          })
        : const <GeneratedRoomConcept>[];
    final furniture = design.furniture
        .map(
          (f) => FurnitureItem(
            name: f.name,
            shortName: f.shortName,
            brand: f.brand,
            price: f.price,
            category: f.category,
            icon: HugeIcons.strokeRoundedSofa01,
            imageUrl: f.imageUrl,
            productUrl: f.url ?? f.originalUrl,
            instructions: f.instructions,
            images: f.imageUrls.isNotEmpty ? f.imageUrls : null,
          ),
        )
        .toList();

    await DesignService.precacheDesignImages(
      context,
      thumbnailUrl: design.thumbnailUrl,
      furniture: furniture,
      maxFurnitureImages: 4,
      conceptImageUrls: generatedConcepts
          .map((concept) => concept.generatedImage)
          .toList(),
    );
    if (!mounted) return;
    unawaited(ModelCacheService.warmUp(design.modelUrl));

    Navigator.of(context).push(
      SlideRoute(
        page: DesignResultScreen(
          designId: design.id,
          initialDesign: design,
          roomType: design.roomType,
          budget: design.budget,
          style: design.style,
          scaleOfChange: design.scaleOfChange,
          furniture: furniture,
          modelUrl: design.modelUrl,
          thumbnailUrl: design.thumbnailUrl,
          generatedConcepts: generatedConcepts,
          threeDStatus: design.threeDStatus,
          threeDError: design.threeDLastError,
          threeDSourceImage: design.threeDSourceImage,
        ),
      ),
    );
  }

  String _designDisplayTitle(Design design) {
    final custom = design.customName?.trim() ?? '';
    if (custom.isNotEmpty) return custom;
    return '${design.style} ${design.roomType}';
  }

  Future<void> _showDesignActions(Design design, Offset anchor) async {
    final action = await showDesignContextMenu(
      context,
      title: _designDisplayTitle(design),
      anchor: anchor,
      isFavorite: design.isFavorite,
    );
    if (!mounted) return;

    switch (action) {
      case DesignContextAction.toggleFavorite:
        await _toggleFavorite(design);
        break;
      case DesignContextAction.rename:
        await _showRenameDialog(design);
        break;
      case DesignContextAction.redesign:
        await _openDesign(design);
        break;
      case DesignContextAction.share:
        await _shareDesign(design);
        break;
      case DesignContextAction.delete:
        await _confirmDeleteDesign(design);
        break;
      case DesignContextAction.cancel:
      case null:
        break;
    }
  }

  // The backend-backed favorite stream refreshes once the write lands, so no
  // local list patch is needed here outside the dev preview data.
  Future<void> _toggleFavorite(Design design) async {
    if (_isPreview) {
      setState(() {
        _favorites = _favorites
            .where((item) => item.id != design.id)
            .toList(growable: false);
      });
      return;
    }
    await DesignService.setFavorite(design.id, !design.isFavorite);
  }

  Future<void> _shareDesign(Design design) async {
    final result = await DesignShareService.shareDesign(
      designId: design.id,
      subject: _designDisplayTitle(design),
    );
    if (!mounted) return;

    switch (result.status) {
      case DesignShareStatus.shared:
        break;
      case DesignShareStatus.notSynced:
        await _showInfoDialog(
          'Share is available after this design is synced.',
        );
        break;
      case DesignShareStatus.unavailable:
        await _showInfoDialog(
          'Could not create a share link right now. Please try again.',
        );
        break;
    }
  }

  Future<void> _showRenameDialog(Design design) async {
    final controller = TextEditingController(text: design.customName ?? '');
    final renamed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Rename design'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            placeholder: 'Design name',
            maxLength: 40,
            autofocus: true,
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (renamed != true) return;

    final ok = await DesignService.renameDesign(design.id, controller.text);
    if (!mounted) return;
    if (!ok) {
      await _showInfoDialog('Could not rename this design.');
    }
    // The live stream re-syncs customName from the data source on its own.
  }

  Future<void> _confirmDeleteDesign(Design design) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete design?',
      body: 'This action cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true) return;

    final ok = await DesignService.deleteDesign(design.id);
    if (!mounted) return;
    if (!ok) {
      await _showInfoDialog('Could not delete this design.');
    }
  }

  Future<void> _showInfoDialog(String message) async {
    await showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = context.appTheme;
    final topPadding = MediaQuery.viewPaddingOf(context).top + AppDimens.gapM;

    return ColoredBox(
      color: theme.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final horizontalPadding = (width * 0.045)
              .clamp(AppDimens.gapM, 20.0)
              .toDouble();
          final itemGap = (width * 0.04).clamp(14.0, 20.0).toDouble();
          final bottomPadding =
              AppDimens.bottomNavHeight +
              MediaQuery.viewPaddingOf(context).bottom;

          Widget body;
          if (_isGuest) {
            body = _FavoritesGuestState(onSignIn: _promptForSignIn);
          } else if (_isLoading) {
            body = const Center(
              child: GlassProgressIndicator.circular(
                useOwnLayer: true,
                size: 28,
                strokeWidth: 2.2,
              ),
            );
          } else if (_favorites.isEmpty) {
            body = const _FavoritesEmptyState();
          } else {
            body = ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                4,
                horizontalPadding,
                bottomPadding,
              ),
              itemCount: _favorites.length,
              separatorBuilder: (context, index) => SizedBox(height: itemGap),
              itemBuilder: (context, index) {
                final design = _favorites[index];
                return DesignCard(
                  key: ValueKey(design.id),
                  design: design,
                  onTap: () => unawaited(_openDesign(design)),
                  onLongPressStartAt: (position) =>
                      unawaited(_showDesignActions(design, position)),
                );
              },
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  topPadding,
                  horizontalPadding,
                  AppDimens.gapS,
                ),
                child: Text(
                  'Favorites',
                  style: AppTextStyles.screenTitle.copyWith(
                    color: theme.textPrimary,
                  ),
                ),
              ),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }
}

class _FavoritesEmptyState extends StatelessWidget {
  const _FavoritesEmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Align(
      alignment: const Alignment(0, -0.32),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.primary.withValues(
                  alpha: theme.isDark ? 0.14 : 0.06,
                ),
              ),
              child: Center(
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedFavourite,
                  size: 38,
                  color: theme.primary,
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'No favorites yet',
              textAlign: TextAlign.center,
              style: AppTextStyles.sectionTitle.copyWith(
                color: theme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Long-press a design and add it to favorites to find it here.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: theme.textSecondary,
                height: 1.32,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoritesGuestState extends StatelessWidget {
  final VoidCallback onSignIn;

  const _FavoritesGuestState({required this.onSignIn});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Align(
      alignment: const Alignment(0, -0.32),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Guest mode is active',
              textAlign: TextAlign.center,
              style: AppTextStyles.sectionTitle.copyWith(
                color: theme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Create an account to favorite designs and keep them available across devices.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: theme.textSecondary,
                height: 1.32,
              ),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSignIn,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                decoration: BoxDecoration(
                  color: theme.primary,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: theme.shadowSoft,
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  'Create account',
                  style: AppTextStyles.button.copyWith(color: theme.background),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
