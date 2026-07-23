part of 'home_screen.dart';

extension _HomeScreenActions on _HomeScreenState {
  Future<void> _openDesignById(BuildContext context, String designId) async {
    if (_isGuest) {
      await _promptForSignIn(
        title: 'Create an account to open saved designs',
        message:
            'Create an account to save your designs and sync them across your devices.',
      );
      return;
    }

    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;

    for (final item in _designs) {
      if (item.id == trimmedDesignId) {
        _openDesignFromModel(item);
        return;
      }
    }

    Design? design = await DesignService.getAuthoritativeDesign(
      trimmedDesignId,
    );
    if (design == null) {
      final refreshed = await DesignService.fetchUserDesigns(
        limit: DesignService.monthlyUsageLimit,
        forceRefresh: false,
      );
      for (final item in refreshed) {
        if (item.id == trimmedDesignId) {
          design = item;
          break;
        }
      }
    }

    if (!mounted) return;
    if (design == null) {
      await _showInfoDialog(
        'Could not open this design yet. Please try again in a moment.',
      );
      return;
    }

    _openDesignFromModel(design);
  }

  Future<void> _openDesignFromModel(Design design) async {
    if (_isGuest) {
      unawaited(
        _promptForSignIn(
          title: 'Create an account to open saved designs',
          message:
              'Create an account to save your designs and sync them across your devices.',
        ),
      );
      return;
    }

    final parsedConcepts = design.generatedConceptsData.isNotEmpty
        ? RoomService.parseGeneratedConcepts({
            'generatedConcepts': design.generatedConceptsData,
          })
        : const <GeneratedRoomConcept>[];
    final generatedConcepts = _enrichConceptFurnitureWithDesignItems(
      parsedConcepts,
      design.furniture,
    );
    await DesignService.precacheDesignImages(
      context,
      design: design,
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
          furniture: design.furniture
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
              .toList(),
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

  List<GeneratedRoomConcept> _enrichConceptFurnitureWithDesignItems(
    List<GeneratedRoomConcept> concepts,
    List<DesignFurnitureItem> designFurniture,
  ) {
    if (concepts.isEmpty || designFurniture.isEmpty) return concepts;
    final fallbackFurniture = designFurniture
        .map(
          (item) => FurnitureItem(
            name: item.name,
            shortName: item.shortName,
            brand: item.brand,
            price: item.price,
            category: item.category,
            icon: HugeIcons.strokeRoundedSofa01,
            imageUrl: item.imageUrl,
            productUrl: item.url ?? item.originalUrl,
            instructions: item.instructions,
            images: item.imageUrls.isNotEmpty ? item.imageUrls : null,
          ),
        )
        .toList(growable: false);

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
                if (item.price.trim().isNotEmpty) return item;

                final matched = match(item);
                if (matched == null || matched.price.trim().isEmpty) {
                  return item;
                }

                return FurnitureItem(
                  name: item.name,
                  shortName: item.shortName,
                  brand: item.brand,
                  price: matched.price,
                  category: item.category,
                  icon: item.icon,
                  imageUrl: item.imageUrl,
                  productUrl:
                      item.productUrl ?? matched.url ?? matched.originalUrl,
                  instructions: item.instructions ?? matched.instructions,
                  images: item.images,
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

  void _openAllDesigns(BuildContext context) {
    if (_isGuest) {
      unawaited(
        _promptForSignIn(
          title: 'Create an account to see your design history',
          message:
              'Create an account to save your designs and access them from any device.',
        ),
      );
      return;
    }

    Navigator.of(context).push(SlideRoute(page: const AllDesignsScreen()));
  }

  void _openUsageLimitDetails(BuildContext context) {
    if (_isGuest) {
      unawaited(
        _promptForSignIn(
          title: 'Create an account to view usage details',
          message:
              'Create an account to keep your scan history and usage details in sync.',
        ),
      );
      return;
    }

    Navigator.of(context).push(
      FadeRoute(
        builder: (_) => UsageLimitDetailScreen(
          used: _displayUsageUsed,
          total: _currentUsageLimit,
          stats: _usageStats,
        ),
      ),
    );
  }

  String _designDisplayTitle(Design design) {
    final custom = design.customName?.trim() ?? '';
    if (custom.isNotEmpty) return custom;
    return '${StorageUrlUtils.titleCaseWords(design.style)} ${StorageUrlUtils.titleCaseWords(design.roomType)}';
  }

  Future<void> _showDesignActions(Design design, Offset anchor) async {
    if (_isGuest) {
      await _promptForSignIn(
        title: 'Create an account to manage designs',
        message:
            'Create an account to rename, share, and manage your saved designs.',
      );
      return;
    }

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
        await _showRenameDialog(context, design);
        break;
      case DesignContextAction.redesign:
        await _openDesignFromModel(design);
        break;
      case DesignContextAction.share:
        await _shareDesign(design);
        break;
      case DesignContextAction.delete:
        await _confirmDeleteDesign(context, design);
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

    applyDesignsLocally(
      _designs
          .map(
            (item) => item.id == design.id
                ? item.copyWith(isFavorite: nextValue)
                : item,
          )
          .toList(),
    );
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

  Future<void> _showRenameDialog(BuildContext context, Design design) async {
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

    applyDesignsLocally(
      _designs
          .map(
            (item) => item.id == design.id
                ? _copyWithCustomName(item, controller.text)
                : item,
          )
          .toList(),
    );
  }

  Design _copyWithCustomName(Design source, String? customName) {
    final trimmed = customName?.trim();
    return source.copyWith(
      customName: trimmed,
      clearCustomName: trimmed == null || trimmed.isEmpty,
    );
  }

  Future<void> _confirmDeleteDesign(BuildContext context, Design design) async {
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

    applyDesignsLocally(
      _designs.where((item) => item.id != design.id).toList(),
    );
  }

  Future<void> _showInfoDialog(String message) async {
    if (!mounted) return;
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
