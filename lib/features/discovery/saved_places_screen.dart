part of 'discovery_screens.dart';

class SavedPlacesScreen extends StatelessWidget {
  const SavedPlacesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final repo = DiscoveryRepositories.current;
    final theme = context.appTheme;
    return SafeArea(
      child: ValueListenableBuilder<Set<String>>(
        valueListenable: repo.savedIds,
        builder: (context, ids, child) {
          final items = repo
              .businesses()
              .where((item) => ids.contains(item.id))
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
            children: [
              Text('Сохранённое', style: theme.text.screenTitle),
              const SizedBox(height: 6),
              Text('Ваши места и будущие коллекции', style: theme.text.caption),
              const SizedBox(height: 20),
              if (items.isEmpty)
                DiscoveryEmptyCard(
                  'Пока ничего нет',
                  'Сохраняйте места, чтобы быстро найти их во время поездки.',
                ),
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BusinessCard(business: item),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
