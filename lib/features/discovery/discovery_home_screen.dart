part of 'discovery_screens.dart';

class DiscoveryHomeScreen extends StatefulWidget {
  const DiscoveryHomeScreen({super.key});

  @override
  State<DiscoveryHomeScreen> createState() => _DiscoveryHomeScreenState();
}

class _DiscoveryHomeScreenState extends State<DiscoveryHomeScreen> {
  final LayerLink _cityMenuLink = LayerLink();
  String _city = 'Шанхай';
  String _query = '';
  List<Business>? _searchResults;
  bool _searchLoading = false;
  bool _directoryReady = false;
  Timer? _searchDebounce;
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    final preferences = DiscoveryPreferences.instance;
    preferences.addListener(_syncPreferences);
    preferences.load();
    _city = preferences.city;
    final repo = DiscoveryRepositories.current;
    repo.revision.addListener(_onDirectoryChanged);
    UserLocation.instance.addListener(_onLocationChanged);
    // Soft locate when permission already granted — no prompt on cold start.
    UserLocation.instance.locateIfPermitted();
    unawaited(_bootstrapDirectory());
  }

  Future<void> _bootstrapDirectory() async {
    await DiscoveryRepositories.current.ensureLoaded();
    if (!mounted) return;
    setState(() => _directoryReady = true);
  }

  void _onDirectoryChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _onLocationChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _syncPreferences() {
    if (!mounted || _city == DiscoveryPreferences.instance.city) return;
    setState(() => _city = DiscoveryPreferences.instance.city);
    if (_query.trim().isNotEmpty) {
      _scheduleSearch(_query);
    }
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _scheduleSearch(value);
  }

  void _scheduleSearch(String value) {
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _searchResults = null;
        _searchLoading = false;
      });
      return;
    }
    setState(() => _searchLoading = true);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_runSearch(trimmed));
    });
  }

  Future<void> _runSearch(String query) async {
    final token = ++_searchToken;
    final results = await DiscoveryRepositories.current.searchBusinesses(
      query: query,
      city: _city,
    );
    if (!mounted || token != _searchToken || _query.trim() != query) return;
    setState(() {
      _searchResults = results;
      _searchLoading = false;
    });
  }

  Future<void> _locateMe() async {
    final ok = await UserLocation.instance.locate(switchCity: true);
    if (!mounted) return;
    final location = UserLocation.instance;
    if (ok) {
      showDiscoveryMessage(
        context,
        'Местоположение обновлено · места рядом пересчитаны',
      );
    } else {
      showDiscoveryMessage(
        context,
        location.lastError ?? 'Не удалось определить местоположение',
      );
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    DiscoveryPreferences.instance.removeListener(_syncPreferences);
    DiscoveryRepositories.current.revision.removeListener(_onDirectoryChanged);
    UserLocation.instance.removeListener(_onLocationChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    DiscoveryPreferences.instance.load();
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final searching = _query.trim().isNotEmpty;
    final results = searching
        ? (_searchResults ?? const <Business>[])
        : DiscoveryRepositories.current.businesses(city: _city);
    final recommended = searching
        ? const <Business>[]
        : results.take(8).toList();
    final directoryLoading =
        !_directoryReady && !DiscoveryRepositories.current.isLoaded;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: directoryLoading
            ? Center(
                child: CustomLoader(
                  size: 36,
                  color: theme.textPrimary.withValues(alpha: 0.72),
                ),
              )
            : ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 132),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Сейчас в Китае', style: theme.text.caption),
                      const SizedBox(height: 2),
                      GestureDetector(
                        onTap: () => _selectCity(context),
                        child: Row(
                          children: [
                            Text(
                              discoveryCityLabel(_city),
                              style: theme.text.screenTitle,
                            ),
                            const SizedBox(width: 6),
                            CompositedTransformTarget(
                              link: _cityMenuLink,
                              child: HugeIcon(
                                icon: HugeIcons.strokeRoundedArrowDown01,
                                color: theme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _LocateMeButton(
                  locating: UserLocation.instance.locating,
                  hasFix: UserLocation.instance.hasFix,
                  onTap: UserLocation.instance.locating ? null : _locateMe,
                ),
              ],
            ),
            const SizedBox(height: 18),
            DiscoveryGlassSearchField(
              placeholder: strings.searchHint,
              onChanged: _onQueryChanged,
            ),
            const SizedBox(height: 24),
            _WhatsOnSection(city: _city),
            _SectionTitle('Популярные категории'),
            const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final categories = discoveryLiveCategories();
                if (categories.isEmpty) {
                  return const DiscoveryEmptyCard(
                    'Категории появятся позже',
                    'Когда бизнесы присоединятся к Ateno, категории появятся здесь.',
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: categories
                      .map(
                        (item) => DiscoveryGlassChip(
                          label: item,
                          icon: _categoryIcon(item),
                          onTap: () => _onQueryChanged(item),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 26),
            if (!searching) ...[
              _SectionTitle(strings.recommended),
              const SizedBox(height: 12),
              if (recommended.isEmpty)
                const DiscoveryEmptyCard(
                  'Рекомендации появятся позже',
                  'Когда появятся заведения в этом городе, мы подберём лучшие.',
                )
              else
                ...recommended.map(
                  (business) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: BusinessCard(business: business),
                  ),
                ),
              const SizedBox(height: 26),
            ],
            _SectionTitle(searching ? 'Результаты поиска' : strings.nearby),
            const SizedBox(height: 12),
            if (searching && _searchLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CustomLoader(size: 28)),
              )
            else if (results.isEmpty)
              const DiscoveryEmptyCard(
                'Ничего не найдено',
                'Попробуйте изменить запрос или выбрать другой город.',
              )
            else
              ...results.map(
                (business) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BusinessCard(business: business),
                ),
              ),
            const SizedBox(height: 16),
            _SectionTitle(strings.usefulInChina),
            const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final guides = discoveryGuides(strings);
                final groups = discoveryGuideGroups(strings);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.push(
                    context,
                    discoveryGlassPageRoute(const UsefulChinaScreen()),
                  ),
                  child: DiscoveryGlassSurface(
                    radius: discoveryGlassCardRadius,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: theme.accent.withValues(
                                  alpha: theme.isDark ? 0.18 : 0.12,
                                ),
                              ),
                              child: HugeIcon(
                                icon: HugeIcons.strokeRoundedBook02,
                                color: theme.accent,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    strings.usefulChinaGuidesTitle,
                                    style: theme.text.title,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    strings.usefulChinaGuidesSubtitle,
                                    style: theme.text.caption,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    strings.usefulChinaGuidesCount(
                                      guides.length,
                                    ),
                                    style: theme.text.caption.copyWith(
                                      color: theme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedArrowRight01,
                              color: theme.textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: groups
                              .map(
                                (group) => _Tag(
                                  '${group.title} · ${group.articleIds.length}',
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectCity(BuildContext context) async {
    final selected = await Navigator.of(context).push<String>(
      PageRouteBuilder<String>(
        opaque: false,
        barrierDismissible: true,
        transitionDuration: AppMotion.medium,
        reverseTransitionDuration: AppMotion.fast,
        pageBuilder: (context, animation, secondaryAnimation) =>
            DiscoveryCityGlassPopup(
              currentCity: _city,
              anchorLink: _cityMenuLink,
              animation: CurvedAnimation(
                parent: animation,
                curve: AppMotion.emphasize,
                reverseCurve: AppMotion.exit,
              ),
            ),
      ),
    );
    if (selected != null) {
      setState(() => _city = selected);
      DiscoveryPreferences.instance.setCity(selected);
    }
  }
}
