import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:http/http.dart' as http;
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/constants/design_constants.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/platform_flags.dart';
import '../../../core/utils/storage_url_utils.dart';
import '../../../data/design_taxonomy.dart';
import '../../../data/models/design.dart';
import '../../../data/models/furniture_item.dart';
import '../../../services/authoritative_generation_models.dart';
import '../../../services/design_share_service.dart';
import '../../../services/design_service.dart';
import '../../../services/design_status_poll_hub.dart';
import '../../../services/model_cache_service.dart';
import '../../../services/room_generation_orchestrator.dart';
import '../../../services/room_service.dart';
import '../../../services/scan_activity_service.dart';
import '../../../services/three_d_generation_recovery_service.dart';
import '../../widgets/buttons/back_button.dart';
import '../../widgets/loaders/custom_loader.dart';
import '../../widgets/loaders/timeline_progress.dart';
import '../../widgets/misc/design_reaction_count_row.dart';
import '../../widgets/media/ply_viewer.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/misc/animated_list_item.dart';
import '../../widgets/misc/app_state_widgets.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/slide_route.dart';
import '../../widgets/modals/confirm_dialog.dart';
import '../../widgets/modals/design_context_menu.dart';
import 'furniture_detail_screen.dart';

part 'design_result_sections.dart';
part 'design_result_viewer.dart';

class DesignResultScreen extends StatefulWidget {
  final String? designId;
  final Design? initialDesign;
  final String roomType;
  final String budget;
  final String style;
  final String? scaleOfChange;
  final List<FurnitureItem> furniture;
  final String? modelUrl;
  final String? thumbnailUrl;
  final List<GeneratedRoomConcept> generatedConcepts;
  final String? threeDStatus;
  final String? threeDError;
  final String? threeDSourceImage;
  final bool isNewDesign;
  final VoidCallback? onDone;

  /// Dev-preview only: forces the footer to show the generating 3D state.
  final bool previewShow3DGenerating;

  const DesignResultScreen({
    super.key,
    this.designId,
    this.initialDesign,
    required this.roomType,
    required this.budget,
    required this.style,
    this.scaleOfChange,
    required this.furniture,
    this.modelUrl,
    this.thumbnailUrl,
    this.generatedConcepts = const [],
    this.threeDStatus,
    this.threeDError,
    this.threeDSourceImage,
    this.isNewDesign = false,
    this.onDone,
    this.previewShow3DGenerating = false,
  });

  @override
  State<DesignResultScreen> createState() => _DesignResultScreenState();
}

class _DesignResultScreenState extends State<DesignResultScreen> {
  late _ThreeDViewController _threeDController;
  int _selectedConceptIndex = 0;
  bool _didScheduleAutomatic3D = false;
  bool _isHydratingDesign = false;
  bool _isRegenerating = false;
  bool _isSharing = false;
  String? _regenerateError;
  bool? _favoriteOverride;
  Design? _hydratedDesign;

  String _ts() => DateTime.now().toIso8601String();

  void _trace(String event, {Map<String, Object?> fields = const {}}) {
    final payload = fields.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join(' ');
    debugPrint('[ResultTrace] ${_ts()} event=$event $payload');
  }

  @override
  void initState() {
    super.initState();
    _trace(
      'init',
      fields: {
        'designId': widget.designId,
        'isNewDesign': widget.isNewDesign,
        'hasOnDone': widget.onDone != null,
      },
    );
    _threeDController = _createThreeDController();
    unawaited(_hydrateDesignIfNeeded());
    _scheduleAutomatic3DIfNeeded();
    // Defer to post-frame: calling dismissCompleted synchronously from
    // initState triggers a ValueNotifier write while the widget tree is still
    // being built, which crashes with "setState() called during build".
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _dismissCompletedActivityIfMatching();
    });
  }

  // Opening the finished design — whether by tapping the completion
  // notification/Live Activity or by navigating here organically — is what
  // should end a completed Live Activity, per the room-design generation
  // lifecycle contract. No-op if this isn't the design it's tracking.
  void _dismissCompletedActivityIfMatching() {
    final designId = widget.designId?.trim();
    if (designId == null || designId.isEmpty) return;
    unawaited(ScanActivityService.dismissCompleted(designId: designId));
  }

  @override
  void didUpdateWidget(covariant DesignResultScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.generatedConcepts != widget.generatedConcepts) {
      _selectedConceptIndex = 0;
      _didScheduleAutomatic3D = false;
    }
    if (oldWidget.designId != widget.designId) {
      _favoriteOverride = null;
      _dismissCompletedActivityIfMatching();
      final nextDesignId = widget.designId?.trim() ?? '';
      final nextInitialDesign = widget.initialDesign;
      _hydratedDesign = nextDesignId.isEmpty
          ? null
          : (nextInitialDesign?.id == nextDesignId
                ? nextInitialDesign
                : DesignService.cachedHydratedDesign(nextDesignId));
      _isHydratingDesign = false;
      if (_hydratedDesign == null) {
        unawaited(_hydrateDesignIfNeeded());
      } else {
        _clampSelectedConceptIndex();
      }
    }
    if (oldWidget.designId == widget.designId &&
        oldWidget.modelUrl == widget.modelUrl &&
        oldWidget.threeDStatus == widget.threeDStatus &&
        oldWidget.threeDError == widget.threeDError &&
        oldWidget.threeDSourceImage == widget.threeDSourceImage) {
      _scheduleAutomatic3DIfNeeded();
      return;
    }

    _threeDController.dispose();
    _threeDController = _createThreeDController();
    _didScheduleAutomatic3D = false;
    _scheduleAutomatic3DIfNeeded();
  }

  @override
  void dispose() {
    _trace('dispose', fields: {'designId': widget.designId});
    _threeDController.dispose();
    super.dispose();
  }

  _ThreeDViewController _createThreeDController() {
    return _ThreeDViewController(
      designId: widget.designId,
      initialModelUrl: widget.modelUrl,
      initialThreeDStatus: widget.isNewDesign && (widget.modelUrl ?? '').isEmpty
          ? null
          : widget.threeDStatus,
      initialThreeDError: widget.threeDError,
      initialThreeDSourceImage: widget.threeDSourceImage,
    );
  }

  Future<void> _hydrateDesignIfNeeded() async {
    final designId = widget.designId?.trim() ?? '';
    if (designId.isEmpty) return;
    if (_isHydratingDesign) return;

    final initialDesign = widget.initialDesign;
    if (_hydratedDesign == null &&
        initialDesign != null &&
        initialDesign.id == designId) {
      if (!mounted || (widget.designId?.trim() ?? '') != designId) return;
      setState(() {
        _hydratedDesign = initialDesign;
        _clampSelectedConceptIndex();
      });
    }

    final cached = DesignService.cachedHydratedDesign(designId);
    if (cached != null) {
      if (!mounted || (widget.designId?.trim() ?? '') != designId) return;
      setState(() {
        _hydratedDesign = cached;
        _isHydratingDesign = false;
        _clampSelectedConceptIndex();
      });
      return;
    }

    // A freshly generated design already carries everything this screen
    // needs via widget.furniture/generatedConcepts/thumbnailUrl — every
    // _effective*/_concepts getter falls back to those when _hydratedDesign
    // is null. Re-fetching here serves no purpose (the in-memory data *is*
    // the authoritative data, generated seconds ago) and was producing a
    // silent second render shortly after the result screen first painted,
    // once the redundant fetch resolved and every getter swapped its source.
    final hasInlineData =
        widget.isNewDesign &&
        (widget.furniture.isNotEmpty || widget.generatedConcepts.isNotEmpty);
    if (hasInlineData) return;

    setState(() => _isHydratingDesign = true);

    try {
      // Caching and concurrent-request dedup now live in DesignService
      // itself, shared app-wide — this resolves instantly if the design was
      // already prefetched (during app startup or the background warm-up).
      final design = await DesignService.getAuthoritativeDesign(designId);

      if (!mounted || (widget.designId?.trim() ?? '') != designId) return;

      setState(() {
        if (design != null) {
          _hydratedDesign = design;
        }
        _isHydratingDesign = false;
        _clampSelectedConceptIndex();
      });
    } catch (_) {
      if (!mounted || (widget.designId?.trim() ?? '') != designId) return;
      setState(() => _isHydratingDesign = false);
    }
  }

  void _clampSelectedConceptIndex() {
    final conceptCount = _concepts.length;
    if (conceptCount == 0) {
      _selectedConceptIndex = 0;
    } else if (_selectedConceptIndex >= conceptCount) {
      _selectedConceptIndex = conceptCount - 1;
    }
  }

  List<FurnitureItem> _furnitureFromDesign(Design design) {
    return design.furniture
        .map(_furnitureItemFromDesignItem)
        .toList(growable: false);
  }

  FurnitureItem _furnitureItemFromDesignItem(DesignFurnitureItem f) {
    return FurnitureItem(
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
    );
  }

  List<FurnitureItem> _furnitureItemsFromDesignItems(
    List<DesignFurnitureItem> items,
  ) {
    return items.map(_furnitureItemFromDesignItem).toList(growable: false);
  }

  List<GeneratedRoomConcept> _conceptsFromDesign(Design design) {
    final designFurniture = _furnitureFromDesign(design);
    final parsedConcepts = design.generatedConceptsData.isNotEmpty
        ? RoomService.parseGeneratedConcepts({
            'generatedConcepts': design.generatedConceptsData,
          })
        : const <GeneratedRoomConcept>[];
    final enrichedConcepts = _enrichConceptFurnitureWithDesignItems(
      parsedConcepts,
      design.furniture,
    );

    if (enrichedConcepts.isNotEmpty) {
      return enrichedConcepts;
    }

    if ((design.thumbnailUrl ?? '').trim().isEmpty && designFurniture.isEmpty) {
      return const [];
    }

    return [
      GeneratedRoomConcept(
        index: 1,
        generatedImage: design.thumbnailUrl,
        furniture: designFurniture,
      ),
    ];
  }

  List<GeneratedRoomConcept> _enrichConceptFurnitureWithDesignItems(
    List<GeneratedRoomConcept> concepts,
    List<DesignFurnitureItem> designFurniture,
  ) {
    if (concepts.isEmpty || designFurniture.isEmpty) return concepts;
    final fallbackFurniture = _furnitureItemsFromDesignItems(designFurniture);

    final byUrl = <String, DesignFurnitureItem>{};
    final byShortName = <String, DesignFurnitureItem>{};
    final byName = <String, DesignFurnitureItem>{};

    for (final item in designFurniture) {
      final urlKey = (item.url ?? item.originalUrl ?? '').trim().toLowerCase();
      if (urlKey.isNotEmpty) byUrl[urlKey] = item;

      final shortNameKey = (item.shortName ?? '').trim().toLowerCase();
      if (shortNameKey.isNotEmpty) byShortName[shortNameKey] = item;

      final nameKey = item.name.trim().toLowerCase();
      if (nameKey.isNotEmpty) byName[nameKey] = item;
    }

    DesignFurnitureItem? match(FurnitureItem item) {
      final urlKey = (item.productUrl ?? '').trim().toLowerCase();
      if (urlKey.isNotEmpty && byUrl.containsKey(urlKey)) return byUrl[urlKey];

      final shortNameKey = (item.shortName ?? '').trim().toLowerCase();
      if (shortNameKey.isNotEmpty && byShortName.containsKey(shortNameKey)) {
        return byShortName[shortNameKey];
      }

      final nameKey = item.name.trim().toLowerCase();
      if (nameKey.isNotEmpty && byName.containsKey(nameKey)) {
        return byName[nameKey];
      }

      return null;
    }

    return concepts
        .map((concept) {
          if (concept.furniture.isEmpty) {
            return GeneratedRoomConcept(
              index: concept.index,
              generatedImage: concept.generatedImage,
              furniture: fallbackFurniture,
            );
          }

          final patchedFurniture = concept.furniture
              .map((item) {
                final matched = match(item);
                if (matched == null) return item;
                final matchedImages = matched.imageUrls.isNotEmpty
                    ? matched.imageUrls
                    : null;

                return FurnitureItem(
                  name: item.name,
                  shortName: item.shortName,
                  brand: item.brand.isNotEmpty ? item.brand : matched.brand,
                  price: item.price.trim().isNotEmpty
                      ? item.price
                      : matched.price,
                  category: item.category,
                  icon: item.icon,
                  imageUrl: item.imageUrl ?? matched.imageUrl,
                  productUrl:
                      item.productUrl ?? matched.url ?? matched.originalUrl,
                  instructions: item.instructions ?? matched.instructions,
                  images: item.images ?? matchedImages,
                );
              })
              .toList(growable: false);

          return GeneratedRoomConcept(
            index: concept.index,
            generatedImage: concept.generatedImage,
            furniture: patchedFurniture,
          );
        })
        .toList(growable: false);
  }

  List<FurnitureItem> get _effectiveFurniture {
    final design = _hydratedDesign;
    if (design == null) return widget.furniture;
    final furniture = _furnitureFromDesign(design);
    return furniture.isNotEmpty ? furniture : widget.furniture;
  }

  String? get _effectiveThumbnailUrl {
    final hydrated = _hydratedDesign?.thumbnailUrl?.trim();
    if (hydrated != null && hydrated.isNotEmpty) return hydrated;
    return widget.thumbnailUrl;
  }

  DesignReactionCounts get _activeReactionCounts {
    final design = _hydratedDesign;
    if (design == null) return const DesignReactionCounts();
    final isReimagine =
        _scaleOfChangeFromText(_effectiveScaleOfChange) == ScaleOfChange.reimagine;
    if (isReimagine && design.conceptReactionCounts.isNotEmpty) {
      return design.conceptReactionCounts[_selectedConceptIndex] ??
          const DesignReactionCounts();
    }
    return design.overallReactionCounts;
  }

  String get _effectiveRoomType => _hydratedDesign?.roomType ?? widget.roomType;
  String get _effectiveStyle => _hydratedDesign?.style ?? widget.style;
  String? get _effectiveScaleOfChange =>
      _hydratedDesign?.scaleOfChange ?? widget.scaleOfChange;
  String get _effectiveBudget => _hydratedDesign?.budget ?? widget.budget;
  String get _effectiveTitle {
    final custom =
        _hydratedDesign?.customName?.trim() ??
        widget.initialDesign?.customName?.trim() ??
        '';
    if (custom.isNotEmpty) return custom;
    return '$_effectiveStyle $_effectiveRoomType';
  }

  bool get _effectiveIsFavorite =>
      _favoriteOverride ??
      _hydratedDesign?.isFavorite ??
      widget.initialDesign?.isFavorite ??
      false;

  DateTime? get _effectiveCreatedAt =>
      _hydratedDesign?.createdAt ?? widget.initialDesign?.createdAt;
  String? get _effectiveDateLabel {
    final createdAt = _effectiveCreatedAt;
    if (createdAt == null) return null;
    return DateFormatUtils.relative(createdAt);
  }

  String get _totalEstimate {
    double totalFor(List<FurnitureItem> items) {
      var total = 0.0;
      for (final item in items) {
        final cleaned = item.price.replaceAll(RegExp(r'[^\d.]'), '');
        total += double.tryParse(cleaned) ?? 0;
      }
      return total;
    }

    final total = [
      totalFor(_activeFurniture),
      totalFor(_effectiveFurniture),
    ].firstWhere((value) => value > 0, orElse: () => 0);

    if (total <= 0) {
      final fallback = _effectiveBudget.trim();
      if (fallback.isEmpty || fallback == r'$') {
        return 'N/A';
      }
      return BudgetUtils.displayLabel(fallback);
    }

    final rounded = total.toStringAsFixed(2);
    final parts = rounded.split('.');
    final wholeWithCommas = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
    final hasCents = parts.length > 1 && parts[1] != '00';
    return hasCents ? '\$$wholeWithCommas.${parts[1]}' : '\$$wholeWithCommas';
  }

  List<GeneratedRoomConcept> get _concepts {
    final hydrated = _hydratedDesign;
    if (hydrated != null) {
      final concepts = _conceptsFromDesign(hydrated);
      if (concepts.isNotEmpty) return concepts;
    }

    if (widget.generatedConcepts.isNotEmpty) {
      return widget.generatedConcepts;
    }

    final hasFallback =
        (_effectiveThumbnailUrl ?? '').trim().isNotEmpty ||
        _effectiveFurniture.isNotEmpty;
    if (!hasFallback) {
      return const [];
    }

    return [
      GeneratedRoomConcept(
        index: 1,
        generatedImage: _effectiveThumbnailUrl,
        furniture: _effectiveFurniture,
      ),
    ];
  }

  GeneratedRoomConcept? get _activeConcept {
    final concepts = _concepts;
    if (concepts.isEmpty) return null;
    final index = _selectedConceptIndex.clamp(0, concepts.length - 1).toInt();
    return concepts[index];
  }

  List<FurnitureItem> get _activeFurniture {
    final conceptFurniture = _activeConcept?.furniture ?? const [];
    if (conceptFurniture.isNotEmpty) {
      return conceptFurniture;
    }
    return _effectiveFurniture;
  }

  String? get _activeThumbnailUrl {
    final fallback = _effectiveThumbnailUrl?.trim();
    if (_selectedConceptIndex == 0 && fallback != null && fallback.isNotEmpty) {
      return fallback;
    }
    return _activeConcept?.generatedImage ?? _effectiveThumbnailUrl;
  }

  String? get _activeConceptImageSource {
    final value = _activeThumbnailUrl?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  bool get _hasReady3DForSelection {
    if (!_threeDController.hasModel) return false;
    if (_concepts.length <= 1) return true;
    return _threeDController.matchesRequestedImage(_activeConceptImageSource);
  }

  String get _threeDActionLabel {
    if (_activeConceptImageSource == null) {
      return 'Open 3D viewer';
    }
    return 'View in 3D';
  }

  void _selectConcept(int index) {
    final concepts = _concepts;
    if (concepts.isEmpty) return;
    final nextIndex = index.clamp(0, concepts.length - 1).toInt();
    if (_selectedConceptIndex == nextIndex) return;
    setState(() => _selectedConceptIndex = nextIndex);
  }

  void _open2DPreview() {
    final imageUrl = _activeThumbnailUrl;
    if (imageUrl == null || imageUrl.isEmpty) return;
    Navigator.of(
      context,
    ).push(SlideRoute(page: _ZoomableImageScreen(imageUrl: imageUrl)));
  }

  void _open3DViewer() {
    Navigator.of(context).push(
      SlideRoute(
        page: _Design3DViewerScreen(
          controller: _threeDController,
          forceGeneratingState: widget.previewShow3DGenerating,
        ),
      ),
    );
  }

  void _scheduleAutomatic3DIfNeeded() {
    if (_didScheduleAutomatic3D) return;
    if (!widget.isNewDesign || _concepts.length != 1) return;

    final imageSource = _activeConceptImageSource;
    if (!_threeDController.needsGenerationFor(imageSource)) return;

    _didScheduleAutomatic3D = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nextSource = _activeConceptImageSource;
      if (!_threeDController.needsGenerationFor(nextSource)) return;
      unawaited(_threeDController.generate3DForImage(nextSource!));
    });
  }

  void _handle3DAction() {
    final imageSource = _activeConceptImageSource;
    if (_hasReady3DForSelection) {
      _open3DViewer();
      return;
    }
    final shouldTriggerGeneration = _threeDController.needsGenerationFor(
      imageSource,
    );

    if (shouldTriggerGeneration && imageSource != null) {
      unawaited(_threeDController.generate3DForImage(imageSource));
      _open3DViewer();
      return;
    }

    _open3DViewer();
  }

  void _finishFlow() {
    _trace(
      'finish_flow',
      fields: {
        'designId': widget.designId,
        'hasOnDone': widget.onDone != null,
        'isNewDesign': widget.isNewDesign,
      },
    );
    if (widget.onDone != null) {
      _trace(
        'finish_flow_on_done_callback_start',
        fields: {'designId': widget.designId},
      );
      widget.onDone!();
      _trace(
        'finish_flow_pop_after_on_done',
        fields: {'designId': widget.designId},
      );
      Navigator.of(context).pop();
      return;
    }
    _trace('finish_flow_pop_until_root', fields: {'designId': widget.designId});
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _showDesignActions(Offset anchor) async {
    final designId = widget.designId?.trim() ?? '';
    if (designId.isEmpty) return;

    final action = await showDesignContextMenu(
      context,
      title: _effectiveTitle,
      anchor: anchor,
      isFavorite: _effectiveIsFavorite,
      showRedesign: true,
      showShare: true,
      showTitle: false,
    );
    if (!mounted) return;

    switch (action) {
      case DesignContextAction.toggleFavorite:
        await _toggleFavorite(designId);
        break;
      case DesignContextAction.redesign:
        await _regenerate();
        break;
      case DesignContextAction.rename:
        await _showRenameDialog(designId);
        break;
      case DesignContextAction.delete:
        await _confirmDeleteDesign(designId);
        break;
      case DesignContextAction.share:
        await _handleShareFromQuickAction();
        break;
      case DesignContextAction.cancel:
      case null:
        break;
    }
  }

  Future<void> _toggleFavorite(String designId) async {
    final nextValue = !_effectiveIsFavorite;
    final ok = await DesignService.setFavorite(designId, nextValue);
    if (!mounted || !ok) return;

    final current = _hydratedDesign ?? widget.initialDesign;
    setState(() {
      _favoriteOverride = nextValue;
      if (current != null) {
        _hydratedDesign = current.copyWith(isFavorite: nextValue);
      }
    });
  }

  Future<void> _showRenameDialog(String designId) async {
    final controller = TextEditingController(
      text:
          _hydratedDesign?.customName ?? widget.initialDesign?.customName ?? '',
    );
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

    final ok = await DesignService.renameDesign(designId, controller.text);
    if (!mounted) return;
    if (!ok) {
      await _showInfoDialog('Could not rename this design.');
      return;
    }

    setState(() {
      _hydratedDesign = null;
      _isHydratingDesign = false;
    });
    await _hydrateDesignIfNeeded();
  }

  Future<void> _confirmDeleteDesign(String designId) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete design?',
      body: 'This action cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true) return;

    final ok = await DesignService.deleteDesign(designId);
    if (!mounted) return;
    if (!ok) {
      await _showInfoDialog('Could not delete this design.');
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _showInfoDialog(String message) {
    return showCupertinoDialog<void>(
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

  Future<void> _handleShareFromQuickAction() async {
    if (_isSharing) return;

    final designId = widget.designId?.trim() ?? '';
    if (designId.isEmpty) {
      await _showInfoDialog('Share is available after this design is synced.');
      return;
    }

    setState(() => _isSharing = true);
    try {
      final result = await DesignShareService.shareDesign(
        designId: designId,
        subject: _effectiveTitle,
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
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  ScaleOfChange _scaleOfChangeFromText(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    return normalized.contains('reimagine')
        ? ScaleOfChange.reimagine
        : ScaleOfChange.refresh;
  }

  String _createPendingDesignId() {
    final random = Random.secure().nextInt(1 << 32);
    return 'regen_${DateTime.now().microsecondsSinceEpoch}_${random.toRadixString(16)}';
  }

  Future<void> _regenerate() async {
    if (_isRegenerating) return;

    final sourceImage = _activeThumbnailUrl?.trim();
    if (sourceImage == null || sourceImage.isEmpty) {
      setState(
        () =>
            _regenerateError = 'No design image available to regenerate from.',
      );
      return;
    }

    setState(() {
      _isRegenerating = true;
      _regenerateError = null;
    });

    try {
      final response = await http
          .get(Uri.parse(sourceImage))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        throw const ApiException('Could not load the current design image.');
      }
      final imageBase64 = base64Encode(response.bodyBytes);

      final pendingDesignId = _createPendingDesignId();
      final reservedDesignId =
          await DesignService.reserveDesignGeneration(
            designId: pendingDesignId,
            roomType: _effectiveRoomType,
            designStyle: _effectiveStyle,
            budget: _effectiveBudget,
            scaleOfChange: _effectiveScaleOfChange,
          ) ??
          pendingDesignId;

      final session = await RoomGenerationOrchestrator.startChainedGeneration(
        RoomGenerationRequest(
          designId: reservedDesignId,
          roomImageBase64: imageBase64,
          roomType: _effectiveRoomType,
          style: _effectiveStyle,
          budget: _effectiveBudget,
          scaleOfChange: _scaleOfChangeFromText(_effectiveScaleOfChange),
        ),
      );

      if (!mounted) return;
      setState(() => _isRegenerating = false);

      await DesignService.precacheDesignImages(
        context,
        thumbnailUrl: session.thumbnailUrl,
        furniture: session.furniture,
        maxFurnitureImages: 4,
        conceptImageUrls: session.generatedConcepts
            .map((concept) => concept.generatedImage)
            .toList(),
      );
      if (!mounted) return;

      Navigator.of(context).push(
        FadeRoute(
          builder: (_) => DesignResultScreen(
            designId: session.designId,
            roomType: _effectiveRoomType,
            budget: _effectiveBudget,
            style: _effectiveStyle,
            scaleOfChange: _effectiveScaleOfChange,
            furniture: session.furniture,
            modelUrl: session.modelUrl,
            thumbnailUrl: session.thumbnailUrl,
            generatedConcepts: session.generatedConcepts,
            isNewDesign: true,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isRegenerating = false;
        _regenerateError = e is ApiException
            ? e.message
            : 'Could not regenerate the design. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return AnimatedBuilder(
      animation: _threeDController,
      builder: (context, _) {
        final isPending =
            widget.previewShow3DGenerating || _threeDController.is3DPending;
        final showInitialLoader =
            _isHydratingDesign &&
            _hydratedDesign == null &&
            widget.generatedConcepts.isEmpty &&
            widget.furniture.isEmpty &&
            (widget.thumbnailUrl ?? '').trim().isEmpty;
        return ScreenScaffold(
          header: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AppHeader(
              showBackButton: !widget.isNewDesign || widget.onDone == null,
              showDoneButton: widget.onDone != null,
              showBorder: false,
              onBack: _finishFlow,
              onDone: _finishFlow,
              actions: [
                _ShareHeaderButton(
                  isLoading: _isSharing,
                  onTap: _handleShareFromQuickAction,
                ),
                if ((widget.designId?.trim() ?? '').isNotEmpty) ...[
                  const SizedBox(width: 8),
                  _DesignResultMoreButton(onTap: _showDesignActions),
                ],
              ],
            ),
          ),
          bodyColor: theme.background,
          bottomSafeAreaColor: theme.background,
          footer: _DesignResultFooter(
            isPending: isPending,
            hasReady3D: _hasReady3DForSelection,
            actionLabel: _threeDActionLabel,
            onAction: _handle3DAction,
            isCancelling: _threeDController.isCancelling3D,
            onCancel: _threeDController.is3DPending
                ? () => unawaited(_threeDController.cancelPending3DGeneration())
                : null,
            budgetLabel: _totalEstimate,
          ),
          children: [
            if (_regenerateError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _regenerateError!,
                          style: AppTextStyles.caption.copyWith(
                            color: theme.accent,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _regenerateError = null),
                        behavior: HitTestBehavior.opaque,
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedCancel01,
                          size: 16,
                          color: theme.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  showInitialLoader
                      ? const AppLoadingState(
                          title: 'Loading your design',
                          subtitle: 'Preparing the saved result',
                        )
                      : _DesignResultDetailsView(
                          concepts: _concepts,
                          selectedConceptIndex: _selectedConceptIndex,
                          thumbnailUrl: _activeThumbnailUrl,
                          roomType: _effectiveRoomType,
                          style: _effectiveStyle,
                          totalEstimate: _totalEstimate,
                          scaleOfChange: _effectiveScaleOfChange,
                          reactionCounts: _activeReactionCounts,
                          dateLabel: _effectiveDateLabel,
                          createdAt: _effectiveCreatedAt,
                          furniture: _activeFurniture,
                          isHydratingProducts:
                              _isHydratingDesign &&
                              _hydratedDesign == null &&
                              _activeFurniture.isEmpty,
                          showThreeDGenerationTimeline:
                              _threeDController.is3DPending,
                          onPreviewTap: _open2DPreview,
                          onConceptSelected: _selectConcept,
                        ),
                  if (_isRegenerating)
                    Positioned.fill(
                      child: ColoredBox(
                        color: theme.background.withValues(alpha: 0.78),
                        child: const AppLoadingState(
                          title: 'Regenerating your design',
                          subtitle: 'This can take up to a minute...',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ThreeDViewController extends ChangeNotifier {
  final String? designId;
  StreamSubscription<DesignStatusLookup>? _statusPollSubscription;
  bool _disposed = false;
  bool _isRequestInFlight = false;
  bool _isCancelling3D = false;
  bool _isRefreshingBackend = false;
  bool _isHydratingStatus = false;
  String? _resolved3DUrl;
  String? _threeDStatus;
  String? _threeDError;
  String? _lastRequestedImageSource;

  _ThreeDViewController({
    required this.designId,
    String? initialModelUrl,
    String? initialThreeDStatus,
    String? initialThreeDError,
    String? initialThreeDSourceImage,
  }) {
    _resolved3DUrl = initialModelUrl;
    _threeDStatus = initialThreeDStatus?.trim().toLowerCase();
    _threeDError = initialThreeDError;
    _lastRequestedImageSource = _normalizeImageSource(initialThreeDSourceImage);
    _hydratePendingPointer();
    _warmUp3DModel(_resolved3DUrl);
    if (_backendThreeDState == BackendThreeDState.queued ||
        _backendThreeDState == BackendThreeDState.processing ||
        _isHydratingStatus) {
      _startPolling(immediate: true);
    } else {
      unawaited(_refreshFromBackend());
    }
  }

  String? get resolved3DUrl => _resolved3DUrl;
  String? get threeDError => _threeDError;
  bool get hasModel => (_resolved3DUrl ?? '').isNotEmpty;
  bool get isCancelling3D => _isCancelling3D;

  BackendThreeDState get _backendThreeDState =>
      parseBackendThreeDState(_threeDStatus);

  bool get is3DPending {
    if (hasModel) return false;
    return _isRequestInFlight ||
        _isHydratingStatus ||
        _backendThreeDState == BackendThreeDState.queued ||
        _backendThreeDState == BackendThreeDState.processing;
  }

  bool matchesRequestedImage(String? imageSource) {
    final normalizedImageSource = _normalizeImageSource(imageSource);
    final normalizedRequestedSource = _normalizeImageSource(
      _lastRequestedImageSource,
    );
    if (!hasModel) return false;
    if (normalizedImageSource == null || normalizedRequestedSource == null) {
      return false;
    }
    return normalizedImageSource == normalizedRequestedSource;
  }

  bool needsGenerationFor(String? imageSource) {
    if (_disposed) return false;
    final normalizedImageSource = _normalizeImageSource(imageSource);
    if (normalizedImageSource == null) return false;
    final trimmedDesignId = designId?.trim() ?? '';
    if (trimmedDesignId.isEmpty) return false;
    if (_isRequestInFlight || _isHydratingStatus || is3DPending) {
      return false;
    }

    final normalizedRequestedSource = _normalizeImageSource(
      _lastRequestedImageSource,
    );
    if (hasModel && normalizedRequestedSource == normalizedImageSource) {
      return false;
    }
    return true;
  }

  Future<void> generate3DForImage(String imageSource) async {
    if (_disposed) return;
    final normalizedImageSource = _normalizeImageSource(imageSource);
    if (normalizedImageSource == null) return;
    final trimmedDesignId = designId?.trim() ?? '';
    if (trimmedDesignId.isEmpty) return;
    if (!needsGenerationFor(normalizedImageSource)) return;

    final shouldClearResolvedModel =
        _normalizeImageSource(_lastRequestedImageSource) !=
        normalizedImageSource;

    _lastRequestedImageSource = normalizedImageSource;
    _isRequestInFlight = true;
    _isHydratingStatus = true;
    _threeDError = null;
    if (shouldClearResolvedModel) {
      _resolved3DUrl = null;
    }
    notifyListeners();

    await ThreeDGenerationRecoveryService.startPendingGeneration(
      designId: trimmedDesignId,
      requestedImageSource: normalizedImageSource,
      message: 'Confirming 3D generation with the server...',
    );

    try {
      final result = await RoomService.generate3DFromImageSource(
        normalizedImageSource,
        designId: trimmedDesignId,
      );
      if (_disposed) return;
      final storageUrl = result.storageUrl;
      if (storageUrl != null && storageUrl.isNotEmpty) {
        _applyReadyModel(storageUrl);
        await ThreeDGenerationRecoveryService.completePendingGeneration(
          designId: trimmedDesignId,
          retainTerminalState: false,
        );
        return;
      }

      final status = result.threeDStatus?.trim().toLowerCase();
      if (status == 'failed') {
        _threeDStatus = 'failed';
        _threeDError =
            '3D generation failed. Your 2D design is still available.';
        _isHydratingStatus = false;
        _stopPolling();
        await ThreeDGenerationRecoveryService.failPendingGeneration(
          designId: trimmedDesignId,
          reason: _threeDError!,
          retainTerminalState: false,
        );
        return;
      }

      if (status != null && status.isNotEmpty) {
        _threeDStatus = status;
      }
      await ThreeDGenerationRecoveryService.updatePendingGeneration(
        designId: trimmedDesignId,
        jobId: result.jobId,
        requestedImageSource: normalizedImageSource,
        message: _messageForThreeDResult(result),
        backendAccepted:
            status == 'queued' || status == 'processing' || status == 'ready',
      );
      _startPolling(immediate: true);
    } catch (error) {
      if (_disposed) return;
      if (RoomService.isRetriable3DError(error)) {
        await _refreshFromBackend();
        if (!hasModel && !is3DPending) {
          _threeDStatus = 'failed';
          _threeDError = _formatThreeDError(error);
          await ThreeDGenerationRecoveryService.failPendingGeneration(
            designId: trimmedDesignId,
            reason: _threeDError!,
            retainTerminalState: false,
          );
        }
      } else {
        _threeDStatus = 'failed';
        _threeDError = _formatThreeDError(error);
        _isHydratingStatus = false;
        _stopPolling();
        await ThreeDGenerationRecoveryService.failPendingGeneration(
          designId: trimmedDesignId,
          reason: _threeDError!,
          retainTerminalState: false,
        );
      }
    } finally {
      if (!_disposed) {
        _isRequestInFlight = false;
        notifyListeners();
      }
    }
  }

  Future<void> cancelPending3DGeneration() async {
    if (_disposed) return;
    if (_isCancelling3D) return;
    final trimmedDesignId = designId?.trim() ?? '';
    if (trimmedDesignId.isEmpty) return;

    _isCancelling3D = true;
    notifyListeners();
    try {
      await ThreeDGenerationRecoveryService.cancelPendingGeneration(
        designId: trimmedDesignId,
      );
      if (_disposed) return;
      _isRequestInFlight = false;
      _isHydratingStatus = false;
      _threeDStatus = 'cancelled';
      _threeDError = '3D generation cancelled.';
      _stopPolling();
    } catch (_) {
      if (_disposed) return;
      _threeDError = 'Could not cancel 3D generation right now.';
    } finally {
      if (!_disposed) {
        _isCancelling3D = false;
        notifyListeners();
      }
    }
  }

  Future<void> _refreshFromBackend() async {
    final trimmedDesignId = designId?.trim() ?? '';
    if (_disposed || trimmedDesignId.isEmpty || _isRefreshingBackend) return;
    _isRefreshingBackend = true;
    try {
      final lookup = await DesignService.getDesignStatusLookup(trimmedDesignId);
      if (_disposed) return;
      final snapshot = lookup.snapshot;

      if (lookup.networkUnavailable || lookup.requestFailed) {
        // The shared poll hub applies its own offline backoff.
        if (is3DPending) {
          _startPolling(immediate: false);
        }
        return;
      }

      if (snapshot == null) {
        if (lookup.notFound) {
          debugPrint(
            '[DesignResultScreen] post_acceptance_404_error designId=$trimmedDesignId',
          );
          _threeDStatus = 'failed';
          _threeDError =
              'Your saved design status is missing. Please reopen the design and try again.';
          _isHydratingStatus = false;
          _stopPolling();
          await ThreeDGenerationRecoveryService.failPendingGeneration(
            designId: trimmedDesignId,
            reason: _threeDError!,
            retainTerminalState: false,
          );
          if (_disposed) return;
          notifyListeners();
          return;
        }
        _isHydratingStatus = false;
        _stopPolling();
        notifyListeners();
        return;
      }

      final authoritativeSource = _normalizeImageSource(
        snapshot.threeDSourceImage,
      );
      if (authoritativeSource != null) {
        _lastRequestedImageSource = authoritativeSource;
      }

      if (snapshot.isThreeDReady) {
        _applyReadyModel(snapshot.modelUrl);
        await ThreeDGenerationRecoveryService.completePendingGeneration(
          designId: trimmedDesignId,
          retainTerminalState: false,
        );
        return;
      }

      if (snapshot.isThreeDFailed) {
        _threeDStatus = snapshot.threeDStatus?.trim().toLowerCase() ?? 'failed';
        _threeDError =
            snapshot.threeDLastError ??
            '3D generation failed. Your 2D design is still available.';
        _isHydratingStatus = false;
        _stopPolling();
        if (_threeDStatus == 'cancelled') {
          await ThreeDGenerationRecoveryService.clearTerminalState(
            designId: trimmedDesignId,
          );
        } else {
          await ThreeDGenerationRecoveryService.failPendingGeneration(
            designId: trimmedDesignId,
            reason: _threeDError!,
            retainTerminalState: false,
          );
        }
        if (_disposed) return;
        notifyListeners();
        return;
      }

      if (snapshot.isThreeDPending || snapshot.threeDRequestRecorded) {
        _threeDStatus =
            snapshot.threeDStatus?.trim().toLowerCase() ?? _threeDStatus;
        _threeDError = null;
        _isHydratingStatus = !snapshot.isThreeDPending;
        await ThreeDGenerationRecoveryService.updatePendingGeneration(
          designId: trimmedDesignId,
          jobId: snapshot.threeDJobId,
          requestedImageSource:
              authoritativeSource ?? _lastRequestedImageSource,
          message: _pendingMessageFor(snapshot, accepted: true),
          backendAccepted: true,
        );
        if (_disposed) return;
        _startPolling(immediate: false);
        notifyListeners();
        return;
      }

      _isHydratingStatus = false;
      _stopPolling();
      notifyListeners();
    } finally {
      _isRefreshingBackend = false;
    }
  }

  void _startPolling({required bool immediate}) {
    if (_disposed) return;
    final trimmedDesignId = designId?.trim() ?? '';
    if (trimmedDesignId.isEmpty || !is3DPending) {
      _stopPolling();
      return;
    }
    // Subscribe to the shared per-design poll loop instead of running our
    // own timer. Each hub tick triggers a refresh whose status lookup is
    // served from the hub's just-fetched result (no second network call).
    _statusPollSubscription ??= DesignStatusPollHub.watch(
      trimmedDesignId,
    ).listen((_) => unawaited(_refreshFromBackend()));
    if (immediate) {
      unawaited(_refreshFromBackend());
    }
  }

  void _stopPolling() {
    _statusPollSubscription?.cancel();
    _statusPollSubscription = null;
  }

  void _applyReadyModel(String? url) {
    if (_disposed) return;
    if ((url ?? '').trim().isEmpty) return;
    _resolved3DUrl = url;
    _threeDStatus = 'ready';
    _threeDError = null;
    _isHydratingStatus = false;
    _stopPolling();
    _warmUp3DModel(url);
    notifyListeners();
  }

  void _hydratePendingPointer() {
    final trimmedDesignId = designId?.trim() ?? '';
    if (trimmedDesignId.isEmpty) return;
    final state = ThreeDGenerationRecoveryService.stateForDesign(
      trimmedDesignId,
    );
    if (state == null) return;
    if ((state.requestedImageSource ?? '').trim().isNotEmpty) {
      _lastRequestedImageSource = state.requestedImageSource!.trim();
    }
    if (state.isPending) {
      _isHydratingStatus = true;
    }
  }

  void _warmUp3DModel(String? url) {
    if (url == null || url.isEmpty) return;
    unawaited(ModelCacheService.warmUp(url));
  }

  String? _normalizeImageSource(String? value) {
    final normalized =
        StorageUrlUtils.normalize(value)?.trim() ?? value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    return normalized;
  }

  String _formatThreeDError(Object error) {
    if (error is ApiException) {
      return error.message;
    }
    final raw = error.toString().trim();
    if (raw.isEmpty) {
      return '3D generation failed. Your 2D design is still available.';
    }
    return raw.replaceFirst('Exception: ', '');
  }

  String _messageForThreeDResult(Room3DGenerationResult result) {
    final status = result.threeDStatus?.trim().toLowerCase();
    if (status == 'ready') {
      return '3D view is ready.';
    }
    if (status == 'queued') {
      return '3D generation is queued and will continue in the background...';
    }
    if (status == 'processing') {
      return '3D generation is already running in the background...';
    }
    if (status == 'failed') {
      return '3D generation failed. Your 2D design is still available.';
    }
    if (result.requestDisposition == 'already_ready' ||
        result.skipReason == 'already_ready') {
      return '3D view is ready.';
    }
    if (result.requestDisposition == 'already_processing' ||
        result.skipReason == 'already_processing') {
      return '3D generation is already running in the background...';
    }
    if (result.requestDisposition == 'already_queued' ||
        result.skipReason == 'already_queued') {
      return '3D generation is queued and will continue in the background...';
    }
    return 'Confirming 3D generation with the server...';
  }

  String _pendingMessageFor(
    DesignStatusSnapshot snapshot, {
    required bool accepted,
  }) {
    if (!accepted) {
      return 'Confirming 3D generation with the server...';
    }

    if (snapshot.backendThreeDState == BackendThreeDState.queued) {
      return '3D generation is queued and will continue in the background...';
    }
    return '3D generation is still running in the background...';
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopPolling();
    super.dispose();
  }
}

Widget _buildFadeSlideTransition(
  Widget child,
  Animation<double> animation, {
  double beginY = 0.08,
}) {
  final curved = CurvedAnimation(
    parent: animation,
    curve: AppMotion.emphasize,
    reverseCurve: AppMotion.exit,
  );
  final offset = Tween<Offset>(
    begin: Offset(0, beginY),
    end: Offset.zero,
  ).animate(curved);

  return FadeTransition(
    opacity: curved,
    child: SlideTransition(position: offset, child: child),
  );
}

class _ShareHeaderButton extends StatefulWidget {
  final bool isLoading;
  final VoidCallback onTap;

  const _ShareHeaderButton({required this.isLoading, required this.onTap});

  @override
  State<_ShareHeaderButton> createState() => _ShareHeaderButtonState();
}

class _ShareHeaderButtonState extends State<_ShareHeaderButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final enabled = !widget.isLoading;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled
          ? () {
              HapticFeedback.lightImpact();
              widget.onTap();
            }
          : null,
      onTapDown: enabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _isPressed = false) : null,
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
              child: widget.isLoading
                  ? CustomLoader(
                      size: AppDimens.iconSizeL * 0.78,
                      color: theme.textPrimary,
                      strokeWidth: 2,
                    )
                  : HugeIcon(
                      icon: HugeIcons.strokeRoundedShare08,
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

class _DesignResultMoreButton extends StatefulWidget {
  final ValueChanged<Offset> onTap;

  const _DesignResultMoreButton({required this.onTap});

  @override
  State<_DesignResultMoreButton> createState() =>
      _DesignResultMoreButtonState();
}

class _DesignResultMoreButtonState extends State<_DesignResultMoreButton> {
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
