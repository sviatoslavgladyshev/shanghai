part of 'discovery_screens.dart';

class DiscoveryPlacesScreen extends StatefulWidget {
  const DiscoveryPlacesScreen({super.key});

  @override
  State<DiscoveryPlacesScreen> createState() => _DiscoveryPlacesScreenState();
}

class _DiscoveryPlacesScreenState extends State<DiscoveryPlacesScreen> {
  String _query = '';
  String? _category;
  List<Business>? _searchResults;
  bool _searchLoading = false;
  bool _directoryReady = false;
  Timer? _searchDebounce;
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    DiscoveryRepositories.current.revision.addListener(_onDirectoryChanged);
    UserLocation.instance.addListener(_onDirectoryChanged);
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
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

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _scheduleSearch();
  }

  void _onCategoryChanged(String? category) {
    setState(() => _category = category);
    if (_query.trim().isNotEmpty) {
      _scheduleSearch();
    }
  }

  void _scheduleSearch() {
    _searchDebounce?.cancel();
    final trimmed = _query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _searchResults = null;
        _searchLoading = false;
      });
      return;
    }
    setState(() => _searchLoading = true);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_runSearch(trimmed, _category));
    });
  }

  Future<void> _runSearch(String query, String? category) async {
    final token = ++_searchToken;
    final results = await DiscoveryRepositories.current.searchBusinesses(
      query: query,
      category: category,
    );
    if (!mounted ||
        token != _searchToken ||
        _query.trim() != query ||
        _category != category) {
      return;
    }
    setState(() {
      _searchResults = results;
      _searchLoading = false;
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    DiscoveryRepositories.current.revision.removeListener(_onDirectoryChanged);
    UserLocation.instance.removeListener(_onDirectoryChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final searching = _query.trim().isNotEmpty;
    final city = DiscoveryPreferences.instance.city;
    final List<Business> businesses;
    if (!_directoryReady && !DiscoveryRepositories.current.isLoaded) {
      businesses = const [];
    } else if (searching) {
      businesses = _searchResults ?? const <Business>[];
    } else {
      final matches = DiscoveryRepositories.current.businesses(city: city);
      var filtered = _category == null
          ? matches
          : matches.where((item) => item.category == _category).toList();
      // "Near you": only keep reachable places when GPS is local to the city.
      if (_category == null) {
        final near = filtered
            .where(
              (b) =>
                  b.distanceKm > 0 && b.distanceKm <= kDiscoveryNearMeMaxKm,
            )
            .toList(growable: false);
        if (near.isNotEmpty) {
          filtered = near;
        }
      }
      businesses = filtered;
    }

    return SafeArea(
      bottom: false,
      child: AnimatedBuilder(
        animation: DiscoveryPreferences.instance,
        builder: (context, _) {
          final strings = AppStrings.forCode(
            DiscoveryPreferences.instance.language.code,
          );
          if (!_directoryReady && !DiscoveryRepositories.current.isLoaded) {
            return Center(
              child: CustomLoader(
                size: 36,
                color: theme.textPrimary.withValues(alpha: 0.72),
              ),
            );
          }
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
            children: [
              Text(strings.places, style: theme.text.screenTitle),
              const SizedBox(height: 6),
              Text(strings.searchHint, style: theme.text.caption),
              const SizedBox(height: 18),
              DiscoveryGlassSearchField(
                placeholder: strings.searchHint,
                onChanged: _onQueryChanged,
              ),
              const SizedBox(height: 11),
              SizedBox(
                height: 52,
                child: Builder(
                  builder: (context) {
                    final categories = discoveryLiveCategories();
                    return ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      itemCount: categories.length + 1,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 7),
                      itemBuilder: (context, index) {
                        final category = index == 0
                            ? null
                            : categories[index - 1];
                        return Align(
                          alignment: Alignment.center,
                          child: DiscoveryGlassChip(
                            label: category ?? strings.nearby,
                            icon: category == null
                                ? HugeIcons.strokeRoundedGridView
                                : _categoryIcon(category),
                            selected: _category == category,
                            onTap: () => _onCategoryChanged(category),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 13),
              _SectionTitle(
                searching && _searchLoading
                    ? strings.messagesLoading
                    : '${strings.recommended}: ${businesses.length}',
              ),
              const SizedBox(height: 10),
              if (searching && _searchLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CustomLoader(size: 28)),
                )
              else if (businesses.isEmpty)
                DiscoveryEmptyCard(
                  strings.messagesEmptyTitle,
                  strings.searchHint,
                )
              else
                ...businesses.map(
                  (business) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: BusinessCard(business: business),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
