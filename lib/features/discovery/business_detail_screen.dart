part of 'discovery_screens.dart';

class BusinessCard extends StatefulWidget {
  final Business business;
  const BusinessCard({super.key, required this.business});

  @override
  State<BusinessCard> createState() => _BusinessCardState();
}

class _BusinessCardState extends State<BusinessCard> {
  @override
  void initState() {
    super.initState();
    DiscoveryEventTracker.instance.trackImpression(
      widget.business.id,
      surface: 'list',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final business = widget.business;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        DiscoveryEventTracker.instance.trackClick(business.id, surface: 'list');
        Navigator.push(
          context,
          discoveryGlassPageRoute(BusinessDetailScreen(business: business)),
        );
      },
      child: DiscoveryGlassSurface(
        radius: discoveryGlassCardRadius,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: SizedBox(
                width: 92,
                height: 112,
                child: business.logoUrl != null && business.logoUrl!.isNotEmpty
                    ? Image.network(
                        business.logoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            _BusinessCardPlaceholder(
                          theme: theme,
                        ),
                      )
                    : _BusinessCardPlaceholder(theme: theme),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    business.name.resolve(),
                    style: theme.text.sectionTitle,
                    maxLines: 2,
                  ),
                  if (business.name.secondaryOriginal() != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      business.name.secondaryOriginal()!,
                      style: theme.text.caption.copyWith(
                        color: theme.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 7),
                  Text(
                    '★ ${business.rating} (${business.reviewCount})  ·  ♥ ${business.likeCount}  ·  ${business.priceRange}',
                    style: theme.text.caption,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    [
                      if (business.district.trim().isNotEmpty) business.district,
                      if (_formatDistanceKm(business.distanceKm).isNotEmpty)
                        _formatDistanceKm(business.distanceKm),
                      if (business.metro.trim().isNotEmpty)
                        business.metro.split('·').first.trim(),
                    ].join(' · '),
                    style: theme.text.caption,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: business.tags
                        .take(2)
                        .map((tag) => _Tag(tag))
                        .toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessReviewsSection extends StatefulWidget {
  final Business business;
  const _BusinessReviewsSection({required this.business});

  @override
  State<_BusinessReviewsSection> createState() =>
      _BusinessReviewsSectionState();
}

class _BusinessReviewsSectionState extends State<_BusinessReviewsSection> {
  static const _maxDraftPhotos = 6;
  static const _reviewPhotoMime = 'image/jpeg';

  final _api = PlatformApi();
  final _picker = ImagePicker();
  late Future<List<Map<String, dynamic>>> _future;
  int _draftRating = 0;
  final _bodyController = TextEditingController();
  final _focusNode = FocusNode();
  final List<Uint8List> _draftPhotos = [];
  bool _submitting = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _bodyController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _bodyController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final data = await _api.getPublic(
      '/businesses/${widget.business.id}/reviews',
    );
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  List<String> _photoUrlsOf(Map<String, dynamic> row) {
    final raw = row['photo_urls'] ?? row['photoUrls'];
    if (raw is! List) return const [];
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> _pickDraftPhoto() async {
    if (_draftPhotos.length >= _maxDraftPhotos || _submitting) return;
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 88,
    );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      if (_draftPhotos.length < _maxDraftPhotos) {
        _draftPhotos.add(Uint8List.fromList(bytes));
      }
    });
  }

  Future<void> _uploadReviewPhotos(String reviewId) async {
    for (final bytes in List<Uint8List>.from(_draftPhotos)) {
      final presign = await _api.post(
        '/business-reviews/$reviewId/photos/presign',
        body: {
          'contentType': _reviewPhotoMime,
          'sizeBytes': bytes.length,
        },
      );
      if (presign is! Map) {
        throw const PlatformApiException(
          'INVALID_PRESIGN',
          'Не удалось подготовить загрузку фото.',
          500,
        );
      }
      final uploadUrl = presign['uploadUrl']?.toString();
      final key = presign['key']?.toString();
      if (uploadUrl == null ||
          uploadUrl.isEmpty ||
          key == null ||
          key.isEmpty) {
        throw const PlatformApiException(
          'INVALID_PRESIGN',
          'Не удалось подготовить загрузку фото.',
          500,
        );
      }
      final put = await http.put(
        Uri.parse(uploadUrl),
        headers: {'content-type': _reviewPhotoMime},
        body: bytes,
      );
      if (put.statusCode >= 300) {
        throw const PlatformApiException(
          'UPLOAD_FAILED',
          'Не удалось загрузить фото. Попробуйте ещё раз.',
          502,
        );
      }
      await _api.post(
        '/business-reviews/$reviewId/photos',
        body: {'key': key, 'contentType': _reviewPhotoMime},
      );
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_draftRating < 1) {
      setState(() => _message = 'Выберите оценку');
      return;
    }
    setState(() {
      _submitting = true;
      _message = null;
    });
    try {
      final created = await _api.post(
        '/businesses/${widget.business.id}/reviews',
        body: {
          'rating': _draftRating,
          'body': _bodyController.text.trim(),
          'language': 'ru',
        },
        idempotencyKey:
            'review-${widget.business.id}-${DateTime.now().millisecondsSinceEpoch}',
      );
      final reviewId = created is Map ? created['id']?.toString() : null;
      if (reviewId != null &&
          reviewId.isNotEmpty &&
          _draftPhotos.isNotEmpty) {
        await _uploadReviewPhotos(reviewId);
      }
      _bodyController.clear();
      setState(() {
        _draftRating = 0;
        _draftPhotos.clear();
        _message = 'Отзыв сохранён';
        _future = _load();
      });
      await DiscoveryRepositories.current.ensureLoaded(force: true);
    } catch (error) {
      setState(() => _message = '$error');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final hasReviewText = _bodyController.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Отзывы', style: theme.text.title),
        const SizedBox(height: 10),
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ваша оценка', style: theme.text.label),
              const SizedBox(height: 8),
              Row(
                children: List.generate(5, (index) {
                  final value = index + 1;
                  final selected = value <= _draftRating;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _draftRating = value),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        selected ? '★' : '☆',
                        style: TextStyle(
                          fontSize: 30,
                          height: 1,
                          color: selected
                              ? const Color(0xFFFBBF24)
                              : theme.textMuted.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.surfaceAlt,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            if (!hasReviewText)
                              IgnorePointer(
                                child: Text(
                                  'Write your review',
                                  style: theme.text.body.copyWith(
                                    color: theme.textMuted,
                                  ),
                                ),
                              ),
                            EditableText(
                              controller: _bodyController,
                              focusNode: _focusNode,
                              style: theme.text.body,
                              cursorColor: theme.accent,
                              backgroundCursorColor: theme.surfaceAlt,
                              maxLines: null,
                              minLines: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    button: true,
                    label: 'Add photo',
                    enabled:
                        !_submitting && _draftPhotos.length < _maxDraftPhotos,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: !_submitting &&
                              _draftPhotos.length < _maxDraftPhotos
                          ? () {
                              HapticFeedback.selectionClick();
                              _pickDraftPhoto();
                            }
                          : null,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Opacity(
                            opacity: _draftPhotos.length < _maxDraftPhotos
                                ? 1
                                : 0.4,
                            child: HugeIcon(
                              icon: HugeIcons.strokeRoundedImageAdd01,
                              size: 22,
                              color: theme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Builder(
                    builder: (context) {
                      final canSend = _draftRating >= 1 && !_submitting;
                      return Semantics(
                        button: true,
                        label: 'Send review',
                        enabled: canSend,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: canSend
                              ? () {
                                  HapticFeedback.lightImpact();
                                  _submit();
                                }
                              : null,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 120),
                                opacity: canSend || _submitting ? 1 : 0.4,
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: canSend || _submitting
                                        ? theme.textPrimary
                                        : theme.textMuted
                                            .withValues(alpha: 0.22),
                                    boxShadow: canSend
                                        ? [
                                            BoxShadow(
                                              color: theme.shadow
                                                  .withValues(alpha: 0.18),
                                              blurRadius: 8,
                                              offset: const Offset(0, 3),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: _submitting
                                      ? CustomLoader(
                                          size: 16,
                                          strokeWidth: 2,
                                          color: theme.isDark
                                              ? const Color(0xFF0B1220)
                                              : AppColors.white,
                                        )
                                      : HugeIcon(
                                          icon: HugeIcons.strokeRoundedSent,
                                          size: 18,
                                          color: canSend
                                              ? (theme.isDark
                                                  ? const Color(0xFF0B1220)
                                                  : AppColors.white)
                                              : theme.textSecondary,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              if (_draftPhotos.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 64,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _draftPhotos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              _draftPhotos[index],
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: -4,
                            right: -4,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _submitting
                                  ? null
                                  : () => setState(
                                        () => _draftPhotos.removeAt(index),
                                      ),
                              child: Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: theme.textPrimary,
                                ),
                                child: HugeIcon(
                                  icon: HugeIcons.strokeRoundedCancel01,
                                  size: 12,
                                  color: theme.isDark
                                      ? const Color(0xFF0B1220)
                                      : AppColors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
              if (_message != null) ...[
                const SizedBox(height: 8),
                Text(_message!, style: theme.text.caption),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('${snapshot.error}', style: theme.text.caption);
            }
            if (!snapshot.hasData) {
              return Text('Загрузка отзывов…', style: theme.text.caption);
            }
            final rows = snapshot.data!;
            if (rows.isEmpty) {
              return Text(
                'Пока нет отзывов — будьте первым.',
                style: theme.text.caption,
              );
            }
            return Column(
              children: rows
                  .map(
                    (row) {
                      final photos = _photoUrlsOf(row);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LiquidGlassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '★ ${row['rating']} · ${row['display_name'] ?? 'Гость'}',
                                style: theme.text.label,
                              ),
                              if ((row['body'] ?? '').toString().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  row['body'].toString(),
                                  style: theme.text.body,
                                ),
                              ],
                              if (photos.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 72,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: photos.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (context, index) {
                                      return ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.network(
                                          photos[index],
                                          width: 72,
                                          height: 72,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) =>
                                                  ColoredBox(
                                            color: theme.surfaceAlt,
                                            child: SizedBox(
                                              width: 72,
                                              height: 72,
                                              child: Center(
                                                child: HugeIcon(
                                                  icon: HugeIcons
                                                      .strokeRoundedImage01,
                                                  size: 20,
                                                  color: theme.textMuted,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _BusinessCatalogSection extends StatefulWidget {
  final String businessId;
  const _BusinessCatalogSection({required this.businessId});

  @override
  State<_BusinessCatalogSection> createState() =>
      _BusinessCatalogSectionState();
}

class _BusinessCatalogSectionState extends State<_BusinessCatalogSection> {
  final _api = PlatformApi();
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<dynamic>> _load() async {
    final data = await _api.getPublic(
      '/businesses/${widget.businessId}/catalogs',
    );
    if (data is List) return data;
    return const [];
  }

  String _text(dynamic value) {
    if (value is Map) {
      final map = value.map((k, v) => MapEntry(k.toString(), v));
      return (map['ru'] ??
              map['en'] ??
              map['zh-Hans'] ??
              (map.values.isEmpty ? '' : map.values.first) ??
              '')
          .toString();
    }
    return value?.toString() ?? '';
  }

  String _price(dynamic item) {
    final minor = item is Map ? item['price_minor'] : null;
    if (minor is! num) return '';
    final amount = minor / 100;
    final formatted = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    return '¥$formatted';
  }

  String _catalogFileLabel(String mime) {
    if (mime.contains('pdf')) return 'PDF';
    if (mime.contains('sheet') || mime.contains('excel')) return 'Excel';
    if (mime.contains('word') || mime.contains('msword')) return 'Word';
    return 'Файл';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return FutureBuilder<List<dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('Загружаем меню…', style: theme.text.caption),
          );
        }
        if (snapshot.hasError) {
          return DiscoveryGlassSurface(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            radius: discoveryGlassCardRadius,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Не удалось загрузить каталог', style: theme.text.title),
                const SizedBox(height: 6),
                Text(
                  'Проверьте соединение и попробуйте ещё раз.',
                  style: theme.text.caption,
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _future = _load()),
                  child: Text(
                    'Повторить',
                    style: theme.text.label.copyWith(color: theme.accent),
                  ),
                ),
              ],
            ),
          );
        }
        final catalogs = snapshot.data ?? const [];
        if (catalogs.isEmpty) {
          return DiscoveryGlassSurface(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            radius: discoveryGlassCardRadius,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.menuNotPublishedTitle, style: theme.text.title),
                const SizedBox(height: 6),
                Text(
                  strings.menuNotPublishedBody,
                  style: theme.text.caption,
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final catalog in catalogs) ...[
              Text(
                _text(catalog is Map ? catalog['title'] : null).isEmpty
                    ? 'Меню / каталог'
                    : _text(catalog is Map ? catalog['title'] : null),
                style: theme.text.title,
              ),
              const SizedBox(height: 10),
              if (catalog is Map &&
                  catalog['photos'] is List &&
                  (catalog['photos'] as List).isNotEmpty)
                SizedBox(
                  height: 110,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: (catalog['photos'] as List).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final photo = (catalog['photos'] as List)[index];
                      final url = photo is Map
                          ? photo['url']?.toString()
                          : null;
                      if (url == null || url.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      final mime = photo is Map
                          ? photo['mimeType']?.toString() ??
                              photo['mime_type']?.toString() ??
                              ''
                          : '';
                      final isImage =
                          mime.isEmpty || mime.startsWith('image/');
                      if (!isImage) {
                        final label = _catalogFileLabel(mime);
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => launchUrl(
                            Uri.parse(url),
                            mode: LaunchMode.externalApplication,
                          ),
                          child: Container(
                            width: 140,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: theme.border.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(label, style: theme.text.label),
                                const SizedBox(height: 4),
                                Text(
                                  'Открыть',
                                  style: theme.text.caption.copyWith(
                                    color: theme.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => launchUrl(
                          Uri.parse(url),
                          mode: LaunchMode.externalApplication,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            url,
                            width: 110,
                            height: 110,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => ColoredBox(
                              color: theme.surface,
                              child: const SizedBox(width: 110, height: 110),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (catalog is Map && catalog['photos'] is List)
                const SizedBox(height: 12),
              for (final section
                  in (catalog is Map && catalog['sections'] is List)
                      ? catalog['sections'] as List
                      : const []) ...[
                Builder(
                  builder: (context) {
                    final items = (section is Map && section['items'] is List)
                        ? section['items'] as List
                        : const [];
                    final sectionTitle = _text(
                      section is Map ? section['title'] : null,
                    );
                    if (items.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sectionTitle.isEmpty ? 'Раздел' : sectionTitle,
                              style: theme.text.label,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'В этом разделе пока нет позиций',
                              style: theme.text.caption,
                            ),
                          ],
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sectionTitle, style: theme.text.label),
                        const SizedBox(height: 6),
                        DiscoveryGlassSurface(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          radius: discoveryGlassCardRadius,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final item in items)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _text(
                                            item is Map ? item['title'] : null,
                                          ),
                                          style: theme.text.body,
                                        ),
                                      ),
                                      Text(
                                        _price(item),
                                        style: theme.text.label,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  },
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class BusinessDetailScreen extends StatelessWidget {
  final Business business;
  const BusinessDetailScreen({super.key, required this.business});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return ColoredBox(
      color: theme.background,
      child: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                DiscoveryGlassHeader(
                  title: business.category,
                  onBack: () => Navigator.pop(context),
                  trailing: _BusinessDetailHeaderActions(business: business),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusXL,
                            ),
                            child: SizedBox(
                              height: 210,
                              width: double.infinity,
                              child: _BusinessBannerCarousel(
                                urls: business.resolvedBannerUrls,
                                theme: theme,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 16,
                            bottom: -28,
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: theme.background,
                                  width: 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x33000000),
                                    blurRadius: 12,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child:
                                  business.logoUrl != null &&
                                      business.logoUrl!.isNotEmpty
                                  ? Image.network(
                                      business.logoUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) =>
                                          _BusinessLogoFallback(
                                            theme: theme,
                                            label: business.name.resolve(),
                                          ),
                                    )
                                  : _BusinessLogoFallback(
                                      theme: theme,
                                      label: business.name.resolve(),
                                    ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),
                      Text(
                        business.name.resolve(),
                        style: theme.text.screenTitle,
                      ),
                      if (business.name.secondaryOriginal() != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          business.name.secondaryOriginal()!,
                          style: theme.text.caption.copyWith(
                            color: theme.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        '★ ${business.rating} · ${strings.chatBusinessReviews(business.reviewCount)} · ♥ ${business.likeCount}${business.peerReviewCount > 0 ? ' · B2B ★ ${business.peerRating} (${business.peerReviewCount})' : ''} · ${business.openNow ? strings.openNowLabel : strings.closedNowLabel}',
                        style: theme.text.label.copyWith(
                          color: business.openNow
                              ? theme.success
                              : theme.destructive,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        business.description.resolve(),
                        style: theme.text.body,
                      ),
                      const SizedBox(height: 20),
                      _BusinessContactAndCouponsRow(business: business),
                      const SizedBox(height: 22),
                      _BusinessPostsSection(businessId: business.id),
                      _BusinessReviewsSection(business: business),
                      const SizedBox(height: 22),
                      _BusinessCatalogSection(businessId: business.id),
                      const SizedBox(height: 22),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _openBusinessMap(context, business),
                        child: _InfoPanel(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    strings.chineseAddressLabel,
                                    style: theme.text.caption,
                                  ),
                                ),
                                HugeIcon(
                                  icon: HugeIcons.strokeRoundedMaps,
                                  color: theme.accent,
                                  size: 20,
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              business.chineseAddress,
                              style: theme.text.title,
                            ),
                            if (business.translatedAddress.trim().isNotEmpty &&
                                business.translatedAddress.trim() !=
                                    business.chineseAddress.trim()) ...[
                              const SizedBox(height: 5),
                              Text(
                                business.translatedAddress,
                                style: theme.text.body,
                              ),
                            ],
                            if (business.metro.trim().isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${strings.metroLabel}: ${business.metro}',
                                      style: theme.text.caption,
                                    ),
                                  ),
                                  _MetroLineBadges(
                                    station: business.metro,
                                    metroLines: business.metroLines,
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: DiscoveryGlassButton(
                                    label: strings.chatCopy,
                                    icon: HugeIcons.strokeRoundedCopy01,
                                    onTap: () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: business.chineseAddress,
                                        ),
                                      );
                                      showDiscoveryMessage(
                                        context,
                                        strings.chineseAddressCopied,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: DiscoveryGlassButton(
                                    label: strings.showDriver,
                                    onTap: () => showDiscoveryDriverAddress(
                                      context,
                                      business,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            Text(
                              'Нажмите на адрес, чтобы открыть карту',
                              style: theme.text.caption.copyWith(
                                color: theme.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      _SectionTitle(strings.foreignerInfo),
                      const SizedBox(height: 12),
                      _InfoPanel(
                        children: [
                          _Requirement(
                            strings.passportRequired,
                            business.requirements.passportRequired,
                          ),
                          _Requirement(
                            strings.chinesePhoneRequired,
                            business.requirements.chinesePhoneRequired,
                          ),
                          _Requirement(
                            strings.chineseIdRequired,
                            business.requirements.chineseIdRequired,
                          ),
                          _Requirement(
                            strings.speaksRussian,
                            business.russianSpeaking,
                          ),
                          _Requirement(
                            strings.speaksEnglish,
                            business.englishSpeaking,
                          ),
                          _Requirement(
                            strings.reservationRequired,
                            business.requirements.reservationRequired,
                          ),
                          const SizedBox(height: 8),
                          Text(strings.paymentMethodsLabel, style: theme.text.label),
                          const SizedBox(height: 10),
                          _PaymentMethods(methods: business.paymentMethods),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: DiscoveryGlassButton(
                        label: strings.chatBusinessBook,
                        icon: HugeIcons.strokeRoundedCalendar01,
                        onTap: () => Navigator.push(
                          context,
                          platformRoute(
                            BookingFlowScreen(
                              businessId: business.id,
                              businessName: business.name.resolve(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DiscoveryGlassButton(
                        label: strings.messageAction,
                        icon: HugeIcons.strokeRoundedMessageMultiple01,
                        onTap: () => Navigator.push(
                          context,
                          platformRoute(
                            ConversationsScreen(
                              businessId: business.id,
                              businessName: business.name.resolve(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BusinessDetailHeaderActions extends StatelessWidget {
  final Business business;
  const _BusinessDetailHeaderActions({required this.business});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final repository = DiscoveryRepositories.current;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: repository.savedIds,
      builder: (context, saved, _) => ValueListenableBuilder<Set<String>>(
        valueListenable: repository.likedIds,
        builder: (context, liked, _) => ValueListenableBuilder<int>(
          valueListenable: repository.revision,
          builder: (context, _, child) {
            final matches = repository.businesses().where(
              (b) => b.id == business.id,
            );
            final live = matches.isEmpty ? business : matches.first;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  button: true,
                  label: 'Нравится (${live.likeCount})',
                  child: GestureDetector(
                    onTap: () {
                      final wasLiked = liked.contains(business.id);
                      repository.toggleLiked(business.id);
                      if (!wasLiked) {
                        DiscoveryEventTracker.instance.trackConvert(
                          business.id,
                          'like',
                        );
                      }
                    },
                    child: DiscoveryGlassSurface(
                      radius: AppDimens.radiusFull,
                      padding: const EdgeInsets.all(10),
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedFavourite,
                        color: context.appTheme.textPrimary,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Semantics(
                  button: true,
                  label: strings.save,
                  child: GestureDetector(
                    onTap: () {
                      final wasSaved = saved.contains(business.id);
                      repository.toggleSaved(business.id);
                      if (!wasSaved) {
                        DiscoveryEventTracker.instance.trackConvert(
                          business.id,
                          'favorite',
                        );
                      }
                    },
                    child: DiscoveryGlassSurface(
                      radius: AppDimens.radiusFull,
                      padding: const EdgeInsets.all(10),
                      child: HugeIcon(
                        icon: saved.contains(business.id)
                            ? HugeIcons.strokeRoundedBookmark02
                            : HugeIcons.strokeRoundedBookmark01,
                        color: context.appTheme.textPrimary,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BusinessContactAndCouponsRow extends StatefulWidget {
  final Business business;
  const _BusinessContactAndCouponsRow({required this.business});

  @override
  State<_BusinessContactAndCouponsRow> createState() =>
      _BusinessContactAndCouponsRowState();
}

class _BusinessContactAndCouponsRowState
    extends State<_BusinessContactAndCouponsRow> {
  bool _contactOpen = false;

  bool get _hasAnyContact {
    final b = widget.business;
    return (b.phone != null && b.phone!.trim().isNotEmpty) ||
        _hasMessengerContacts(b);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final business = widget.business;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: DiscoveryGlassButton(
                label: strings.contactSection,
                icon: HugeIcons.strokeRoundedContact,
                onTap: () {
                  if (!_hasAnyContact) {
                    showDiscoveryMessage(
                      context,
                      strings.noContactChannelsHint,
                    );
                    return;
                  }
                  setState(() => _contactOpen = !_contactOpen);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DiscoveryGlassButton(
                label: strings.couponsVenueTitle,
                icon: HugeIcons.strokeRoundedCoupon01,
                onTap: () => Navigator.push(
                  context,
                  platformRoute(
                    CouponDiscoveryScreen(
                      businessId: business.id,
                      businessName: business.name.resolve(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_contactOpen) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (business.phone != null && business.phone!.trim().isNotEmpty)
                DiscoveryGlassButton(
                  label: strings.callAction,
                  icon: HugeIcons.strokeRoundedCall,
                  onTap: () => launchUrl(
                    Uri(scheme: 'tel', path: business.phone!),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              if (business.whatsappNumber != null &&
                  business.whatsappNumber!.trim().isNotEmpty)
                DiscoveryGlassButton(
                  label: 'WhatsApp',
                  icon: HugeIcons.strokeRoundedWhatsapp,
                  onTap: () {
                    final digits = business.whatsappNumber!
                        .replaceAll(RegExp(r'[^\d+]'), '')
                        .replaceFirst('+', '');
                    ExternalLinkLauncher.open('https://wa.me/$digits');
                  },
                ),
              if (business.telegramHandle != null &&
                  business.telegramHandle!.trim().isNotEmpty)
                DiscoveryGlassButton(
                  label: 'Telegram',
                  icon: HugeIcons.strokeRoundedTelegram,
                  onTap: () {
                    final raw = business.telegramHandle!.trim();
                    final uri = raw.startsWith('http')
                        ? raw
                        : 'https://t.me/${raw.replaceFirst(RegExp(r'^@'), '')}';
                    ExternalLinkLauncher.open(uri);
                  },
                ),
              if (business.wechatId != null &&
                  business.wechatId!.trim().isNotEmpty)
                DiscoveryGlassButton(
                  label: 'WeChat',
                  icon: HugeIcons.strokeRoundedWechat,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: business.wechatId!));
                    showDiscoveryMessage(
                      context,
                      'WeChat ID скопирован. Откройте WeChat и найдите контакт.',
                    );
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}

bool _hasMessengerContacts(Business business) =>
    (business.whatsappNumber != null &&
        business.whatsappNumber!.trim().isNotEmpty) ||
    (business.telegramHandle != null &&
        business.telegramHandle!.trim().isNotEmpty) ||
    (business.wechatId != null && business.wechatId!.trim().isNotEmpty);

class _BusinessCardPlaceholder extends StatelessWidget {
  final dynamic theme;
  const _BusinessCardPlaceholder({required this.theme});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.accent.withValues(alpha: .85),
            theme.accentAlt.withValues(alpha: .72),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: HugeIcon(
          icon: HugeIcons.strokeRoundedPinLocation01,
          color: Color(0xFFFFFFFF),
          size: 34,
        ),
      ),
    );
  }
}

class _BusinessHeroFallback extends StatelessWidget {
  final dynamic theme;
  const _BusinessHeroFallback({required this.theme});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [theme.accent, theme.accentAlt],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: HugeIcon(
          icon: HugeIcons.strokeRoundedCity01,
          size: 72,
          color: Color(0xFFFFFFFF),
        ),
      ),
    );
  }
}

class _BusinessLogoFallback extends StatelessWidget {
  final dynamic theme;
  final String label;
  const _BusinessLogoFallback({required this.theme, required this.label});

  @override
  Widget build(BuildContext context) {
    final trimmed = label.trim();
    final letter = trimmed.isEmpty ? 'A' : trimmed.substring(0, 1).toUpperCase();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [theme.accent, theme.accentAlt],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Text(
          letter,
          style: const TextStyle(
            color: Color(0xFFFFFFFF),
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _BusinessBannerCarousel extends StatefulWidget {
  final List<String> urls;
  final AppThemeData theme;

  const _BusinessBannerCarousel({required this.urls, required this.theme});

  @override
  State<_BusinessBannerCarousel> createState() =>
      _BusinessBannerCarouselState();
}

class _BusinessBannerCarouselState extends State<_BusinessBannerCarousel> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final urls = widget.urls;
    if (urls.isEmpty) {
      return _BusinessHeroFallback(theme: widget.theme);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: urls.length,
          onPageChanged: (value) => setState(() => _index = value),
          itemBuilder: (context, index) {
            return Image.network(
              urls[index],
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  _BusinessHeroFallback(theme: widget.theme),
            );
          },
        ),
        if (urls.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < urls.length; i++)
                  Container(
                    width: i == _index ? 8 : 6,
                    height: i == _index ? 8 : 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _index
                          ? const Color(0xFFFFFFFF)
                          : const Color(0x66FFFFFF),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 2,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MetroLineBadges extends StatelessWidget {
  final String station;
  final List<int> metroLines;
  const _MetroLineBadges({
    required this.station,
    this.metroLines = const [],
  });

  @override
  Widget build(BuildContext context) {
    final lines =
        metroLines.isNotEmpty ? metroLines : resolveMetroLines(station);
    if (lines.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final line in lines)
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Color(kDefaultMetroLineColors[line] ?? 0xFF64748B),
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Text(
              '$line',
              style: TextStyle(
                color: line == 3 || line == 10
                    ? const Color(0xFF1A1A1A)
                    : const Color(0xFFFFFFFF),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
      ],
    );
  }
}
