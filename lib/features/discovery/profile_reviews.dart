part of 'discovery_profile_screen.dart';

class _MyBusinessReviewsList extends StatefulWidget {
  const _MyBusinessReviewsList();

  @override
  State<_MyBusinessReviewsList> createState() => _MyBusinessReviewsListState();
}

class _MyBusinessReviewsListState extends State<_MyBusinessReviewsList> {
  final _api = PlatformApi();
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final data = await _api.get('/me/business-reviews');
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  void _reload() => setState(() => _future = _load());

  String _formatDate(Object? raw) {
    if (raw == null) return '';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day.$month.${local.year}';
  }

  int _ratingValue(Object? raw) {
    final value = int.tryParse(raw?.toString() ?? '');
    if (value == null) return 0;
    return value.clamp(0, 5);
  }

  Widget _ratingStars(int rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final filled = index < rating;
        return Padding(
          padding: EdgeInsets.only(right: index == 4 ? 0 : 2),
          child: HugeIcon(
            icon: filled
                ? HugeIcons.strokeRoundedStar
                : HugeIcons.strokeRoundedStar,
            size: 16,
            color: filled
                ? const Color(0xFFF59E0B)
                : context.appTheme.textMuted.withValues(alpha: 0.45),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DiscoveryEmptyCard('Не удалось загрузить', '${snapshot.error}'),
              const SizedBox(height: 12),
              DiscoveryGlassButton(
                label: 'Повторить',
                icon: HugeIcons.strokeRoundedRefresh,
                onTap: _reload,
              ),
            ],
          );
        }
        if (!snapshot.hasData) {
          return DiscoveryGlassSurface(
            radius: discoveryGlassCardRadius,
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const CustomLoader(size: 22),
                const SizedBox(width: 12),
                Text('Загрузка отзывов…', style: theme.text.caption),
              ],
            ),
          );
        }

        final rows = snapshot.data!;
        if (rows.isEmpty) {
          return const DiscoveryEmptyCard(
            'Отзывов пока нет',
            'Откройте посещённое место и поделитесь впечатлением.',
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(
                rows.length == 1 ? '1 отзыв' : '${rows.length} отзыва',
                style: theme.text.caption,
              ),
            ),
            DiscoveryGlassSurface(
              radius: 26,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  rows[i]['business_name']?.toString() ??
                                      'Бизнес',
                                  style: theme.text.label,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (_formatDate(
                                rows[i]['created_at'],
                              ).isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  _formatDate(rows[i]['created_at']),
                                  style: theme.text.caption,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          _ratingStars(_ratingValue(rows[i]['rating'])),
                          if ((rows[i]['body'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              rows[i]['body'].toString(),
                              style: theme.text.body,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (i < rows.length - 1)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: ColoredBox(
                          color: theme.glassBorder.withValues(alpha: 0.55),
                          child: const SizedBox(
                            height: 0.5,
                            width: double.infinity,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
