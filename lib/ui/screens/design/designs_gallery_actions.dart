part of 'designs_gallery_screen.dart';

extension _AllDesignsScreenActions on _AllDesignsScreenState {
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

  Design _copyWithCustomName(Design source, String? customName) {
    final trimmed = customName?.trim();
    return Design(
      id: source.id,
      roomType: source.roomType,
      style: source.style,
      budget: source.budget,
      modelUrl: source.modelUrl,
      threeDStatus: source.threeDStatus,
      threeDSourceImage: source.threeDSourceImage,
      threeDAttempts: source.threeDAttempts,
      threeDLastError: source.threeDLastError,
      threeDRequestedAt: source.threeDRequestedAt,
      threeDStartedAt: source.threeDStartedAt,
      threeDCompletedAt: source.threeDCompletedAt,
      customName: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      createdAt: source.createdAt,
      furniture: source.furniture,
      generatedConceptsData: source.generatedConceptsData,
      thumbnailUrl: source.thumbnailUrl,
      summary: source.summary,
      scaleOfChange: source.scaleOfChange,
      aspectRatio: source.aspectRatio,
      resolution: source.resolution,
      analysisResult: source.analysisResult,
      isFavorite: source.isFavorite,
    );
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

  Future<void> _toggleFavorite(Design design) async {
    final nextValue = !design.isFavorite;
    final ok = await DesignService.setFavorite(design.id, nextValue);
    if (!mounted || !ok) return;

    _allDesigns = _allDesigns
        .map(
          (item) => item.id == design.id
              ? item.copyWith(isFavorite: nextValue)
              : item,
        )
        .toList();
    _applyFilters();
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
      return;
    }

    _allDesigns = _allDesigns
        .map(
          (item) => item.id == design.id
              ? _copyWithCustomName(item, controller.text)
              : item,
        )
        .toList();
    _applyFilters();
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
      return;
    }

    _allDesigns = _allDesigns.where((item) => item.id != design.id).toList();
    _applyFilters();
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
}
