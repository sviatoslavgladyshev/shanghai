part of 'discovery_screens.dart';

class BusinessPost {
  final String id;
  final String businessId;
  final String? businessName;
  final String kind;
  final String title;
  final String body;
  final String? imageUrl;
  final String? linkUrl;
  final String? startsAt;
  final String? endsAt;
  final String? locationText;

  const BusinessPost({
    required this.id,
    required this.businessId,
    required this.kind,
    required this.title,
    required this.body,
    this.businessName,
    this.imageUrl,
    this.linkUrl,
    this.startsAt,
    this.endsAt,
    this.locationText,
  });

  factory BusinessPost.fromJson(Map<String, dynamic> json) {
    return BusinessPost(
      id: json['id']?.toString() ?? '',
      businessId: (json['businessId'] ?? json['business_id'] ?? '').toString(),
      businessName: json['businessName']?.toString(),
      kind: (json['kind'] ?? 'announcement').toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      imageUrl: json['imageUrl']?.toString(),
      linkUrl: json['linkUrl']?.toString(),
      startsAt: json['startsAt']?.toString(),
      endsAt: json['endsAt']?.toString(),
      locationText: json['locationText']?.toString(),
    );
  }

  String get kindLabel => switch (kind) {
    'event' => 'Событие',
    'promo' => 'Промо',
    _ => 'Объявление',
  };
}

class _WhatsOnSection extends StatefulWidget {
  final String city;
  const _WhatsOnSection({required this.city});

  @override
  State<_WhatsOnSection> createState() => _WhatsOnSectionState();
}

class _WhatsOnSectionState extends State<_WhatsOnSection> {
  final _api = PlatformApi();
  late Future<List<BusinessPost>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant _WhatsOnSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city != widget.city) {
      _future = _load();
    }
  }

  Future<List<BusinessPost>> _load() async {
    final data = await _api.getPublic(
      '/directory/posts',
      query: {'city': widget.city, 'limit': '12'},
    );
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) => BusinessPost.fromJson(Map<String, dynamic>.from(row)))
        .where((post) => post.id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return FutureBuilder<List<BusinessPost>>(
      future: _future,
      builder: (context, snapshot) {
        final posts = snapshot.data ?? const <BusinessPost>[];
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        if (posts.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle('Что происходит'),
            const SizedBox(height: 12),
            SizedBox(
              height: 148,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: posts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final post = posts[index];
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      final business = await DiscoveryRepositories.current
                          .findBusinessById(post.businessId);
                      if (!context.mounted || business == null) return;
                      Navigator.push(
                        context,
                        discoveryGlassPageRoute(
                          BusinessDetailScreen(business: business),
                        ),
                      );
                    },
                    child: DiscoveryGlassSurface(
                      width: 220,
                      padding: const EdgeInsets.all(14),
                      radius: discoveryGlassCardRadius,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            post.kindLabel,
                            style: theme.text.caption.copyWith(
                              color: theme.accent,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            post.title,
                            style: theme.text.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Spacer(),
                          Text(
                            post.businessName ?? '',
                            style: theme.text.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 26),
          ],
        );
      },
    );
  }
}

class _BusinessPostsSection extends StatefulWidget {
  final String businessId;
  const _BusinessPostsSection({required this.businessId});

  @override
  State<_BusinessPostsSection> createState() => _BusinessPostsSectionState();
}

class _BusinessPostsSectionState extends State<_BusinessPostsSection> {
  final _api = PlatformApi();
  late Future<List<BusinessPost>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<BusinessPost>> _load() async {
    final data = await _api.getPublic(
      '/businesses/${widget.businessId}/posts',
    );
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) => BusinessPost.fromJson(Map<String, dynamic>.from(row)))
        .where((post) => post.id.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return FutureBuilder<List<BusinessPost>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final posts = snapshot.data ?? const <BusinessPost>[];
        if (posts.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Объявления и события', style: theme.text.title),
            const SizedBox(height: 10),
            ...posts.map(
              (post) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DiscoveryGlassSurface(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  radius: discoveryGlassCardRadius,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.kindLabel,
                        style: theme.text.caption.copyWith(color: theme.accent),
                      ),
                      const SizedBox(height: 4),
                      Text(post.title, style: theme.text.label),
                      if (post.body.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(post.body, style: theme.text.caption, maxLines: 4),
                      ],
                      if (post.locationText != null &&
                          post.locationText!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(post.locationText!, style: theme.text.caption),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}
