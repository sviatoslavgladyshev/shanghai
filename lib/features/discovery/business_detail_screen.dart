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
            Container(
              width: 92,
              height: 112,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  colors: [
                    theme.accent.withValues(alpha: .85),
                    theme.accentAlt.withValues(alpha: .72),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedPinLocation01,
                color: Color(0xFFFFFFFF),
                size: 34,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    business.name.ru,
                    style: theme.text.sectionTitle,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    business.name.zhHans,
                    style: theme.text.caption.copyWith(
                      color: theme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '★ ${business.rating} (${business.reviewCount})  ·  ♥ ${business.likeCount}  ·  ${business.priceRange}',
                    style: theme.text.caption,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${business.district} · ${_formatDistanceKm(business.distanceKm)} · ${business.metro.split('·').first}',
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
  final _api = PlatformApi();
  late Future<List<Map<String, dynamic>>> _future;
  int _draftRating = 5;
  final _bodyController = TextEditingController();
  final _focusNode = FocusNode();
  bool _submitting = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _future = _load();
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

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _message = null;
    });
    try {
      await _api.post(
        '/businesses/${widget.business.id}/reviews',
        body: {
          'rating': _draftRating,
          'body': _bodyController.text.trim(),
          'language': 'ru',
        },
        idempotencyKey:
            'review-${widget.business.id}-${DateTime.now().millisecondsSinceEpoch}',
      );
      _bodyController.clear();
      setState(() {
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
                  return GestureDetector(
                    onTap: () => setState(() => _draftRating = value),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        value <= _draftRating ? '★' : '☆',
                        style: theme.text.title.copyWith(color: theme.accent),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: EditableText(
                    controller: _bodyController,
                    focusNode: _focusNode,
                    style: theme.text.body,
                    cursorColor: theme.accent,
                    backgroundCursorColor: theme.surfaceAlt,
                    maxLines: null,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              DiscoveryGlassButton(
                label: _submitting ? 'Сохранение…' : 'Оставить отзыв',
                icon: HugeIcons.strokeRoundedStar,
                onTap: _submitting ? () {} : _submit,
              ),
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
                    (row) => Padding(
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
                          ],
                        ),
                      ),
                    ),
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

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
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
                Text('Меню пока не опубликовано', style: theme.text.title),
                const SizedBox(height: 6),
                Text(
                  'Когда заведение добавит меню или прайс, он появится здесь.',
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
                      return ClipRRect(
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
    final repository = DiscoveryRepositories.current;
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
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                    children: [
                      Container(
                        height: 210,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusXL,
                          ),
                          gradient: LinearGradient(
                            colors: [theme.accent, theme.accentAlt],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedCity01,
                          size: 72,
                          color: Color(0xFFFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(business.name.ru, style: theme.text.screenTitle),
                      const SizedBox(height: 5),
                      Text(business.name.zhHans, style: theme.text.title),
                      Text(business.name.en, style: theme.text.caption),
                      const SizedBox(height: 12),
                      Text(
                        '★ ${business.rating} · ${business.reviewCount} отзывов · ♥ ${business.likeCount}${business.peerReviewCount > 0 ? ' · B2B ★ ${business.peerRating} (${business.peerReviewCount})' : ''} · ${business.openNow ? 'Открыто' : 'Закрыто'}',
                        style: theme.text.label.copyWith(
                          color: business.openNow
                              ? theme.success
                              : theme.destructive,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(business.description.ru, style: theme.text.body),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: DiscoveryGlassButton(
                              label: 'Забронировать',
                              icon: HugeIcons.strokeRoundedCalendar01,
                              onTap: () => Navigator.push(
                                context,
                                platformRoute(
                                  BookingFlowScreen(
                                    businessId: business.id,
                                    businessName: business.name.ru,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DiscoveryGlassButton(
                              label: 'Написать бизнесу',
                              icon: HugeIcons.strokeRoundedMessageMultiple01,
                              onTap: () => Navigator.push(
                                context,
                                platformRoute(
                                  ConversationsScreen(
                                    businessId: business.id,
                                    businessName: business.name.ru,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DiscoveryGlassButton(
                        label: 'Купоны заведения',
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
                      const SizedBox(height: 22),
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
                                    'Адрес на китайском',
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
                            const SizedBox(height: 5),
                            Text(
                              business.translatedAddress,
                              style: theme.text.body,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Метро: ${business.metro}',
                              style: theme.text.caption,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: DiscoveryGlassButton(
                                    label: 'Копировать',
                                    icon: HugeIcons.strokeRoundedCopy01,
                                    onTap: () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: business.chineseAddress,
                                        ),
                                      );
                                      showDiscoveryMessage(
                                        context,
                                        'Китайский адрес скопирован',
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
                            'Принимают иностранцев',
                            business.requirements.foreignersAccepted,
                          ),
                          _Requirement(
                            'Нужен паспорт',
                            business.requirements.passportRequired,
                          ),
                          _Requirement(
                            'Нужен китайский номер',
                            business.requirements.chinesePhoneRequired,
                          ),
                          _Requirement(
                            'Нужен китайский ID',
                            business.requirements.chineseIdRequired,
                          ),
                          _Requirement(
                            'Говорят по-русски',
                            business.russianSpeaking,
                          ),
                          _Requirement(
                            'Говорят по-английски',
                            business.englishSpeaking,
                          ),
                          _Requirement(
                            'Нужна предварительная бронь',
                            business.requirements.reservationRequired,
                          ),
                          const SizedBox(height: 8),
                          Text('Способы оплаты', style: theme.text.label),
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
                child: ValueListenableBuilder<Set<String>>(
                  valueListenable: repository.savedIds,
                  builder: (context, saved, _) =>
                      ValueListenableBuilder<Set<String>>(
                        valueListenable: repository.likedIds,
                        builder: (context, liked, _) =>
                            ValueListenableBuilder<int>(
                              valueListenable: repository.revision,
                              builder: (context, _, child) {
                                final matches = repository.businesses().where(
                                  (b) => b.id == business.id,
                                );
                                final live = matches.isEmpty
                                    ? business
                                    : matches.first;
                                return Row(
                                  children: [
                                    Expanded(
                                      child: DiscoveryGlassButton(
                                        label: strings.route,
                                        icon: HugeIcons.strokeRoundedRoute01,
                                        onTap: () =>
                                            _openBusinessMap(context, business),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    DiscoveryGlassIconButton(
                                      label: 'Нравится (${live.likeCount})',
                                      icon: liked.contains(business.id)
                                          ? HugeIcons.strokeRoundedFavourite
                                          : HugeIcons.strokeRoundedFavourite,
                                      onTap: () {
                                        final wasLiked = liked.contains(
                                          business.id,
                                        );
                                        repository.toggleLiked(business.id);
                                        if (!wasLiked) {
                                          DiscoveryEventTracker.instance
                                              .trackConvert(
                                                business.id,
                                                'like',
                                              );
                                        }
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    DiscoveryGlassIconButton(
                                      label: strings.save,
                                      icon: saved.contains(business.id)
                                          ? HugeIcons.strokeRoundedBookmark02
                                          : HugeIcons.strokeRoundedBookmark01,
                                      onTap: () {
                                        final wasSaved = saved.contains(
                                          business.id,
                                        );
                                        repository.toggleSaved(business.id);
                                        if (!wasSaved) {
                                          DiscoveryEventTracker.instance
                                              .trackConvert(
                                                business.id,
                                                'favorite',
                                              );
                                        }
                                      },
                                    ),
                                  ],
                                );
                              },
                            ),
                      ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
