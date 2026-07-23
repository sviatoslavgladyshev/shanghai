part of 'profile_screen.dart';

class _ProfileOverviewCard extends StatelessWidget {
  final User? user;
  final String initials;
  final Widget Function() buildInitials;
  final VoidCallback? onPhotoTap;
  final String? titleOverride;
  final String? subtitleOverride;

  const _ProfileOverviewCard({
    required this.user,
    required this.initials,
    required this.buildInitials,
    this.onPhotoTap,
    this.titleOverride,
    this.subtitleOverride,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final photoUrl = user?.photoURL;

    return SectionCard(
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(vertical: 28),
      liquidGlass: true,
      crossAxisAlignment: CrossAxisAlignment.center,
      child: Column(
        children: [
          GestureDetector(
            onTap: onPhotoTap,
            behavior: HitTestBehavior.opaque,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: theme.muted,
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.border, width: 1),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: photoUrl != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            buildInitials(),
                            Image(
                              image: DesignService.getSizedImageProvider(
                                photoUrl,
                                cacheWidth: 144,
                                cacheHeight: 144,
                              ),
                              width: 72,
                              height: 72,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                              frameBuilder:
                                  (
                                    context,
                                    child,
                                    frame,
                                    wasSynchronouslyLoaded,
                                  ) {
                                    if (wasSynchronouslyLoaded ||
                                        frame != null) {
                                      return child;
                                    }
                                    return const SizedBox.shrink();
                                  },
                              errorBuilder: (context, error, stackTrace) =>
                                  buildInitials(),
                            ),
                          ],
                        )
                      : buildInitials(),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: theme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: theme.card, width: 2),
                    ),
                    child: Center(
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedCamera01,
                        size: 12,
                        color: theme.background,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            titleOverride ?? user?.displayName ?? 'User',
            style: AppTextStyles.subheading.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppDimens.gapXS),
          Text(
            subtitleOverride ?? user?.email ?? '',
            style: AppTextStyles.body.copyWith(color: theme.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// class _ProfileScanCard extends StatelessWidget {
//   final bool isUsageExceeded;
//   final VoidCallback onTap;

//   const _ProfileScanCard({
//     required this.isUsageExceeded,
//     required this.onTap,
//   });

//   @override
//   Widget build(BuildContext context) {
//     final theme = context.appTheme;

//     return Container(
//       width: double.infinity,
//       decoration: AppDecorations.card(theme: theme),
//       child: AppActionRow(
//         title: 'Start New Scan',
//         subtitle: isUsageExceeded
//             ? 'You reached your monthly scan allowance'
//             : 'Scan your room and generate a new design',
//         onTap: onTap,
//         titleStyle: AppTextStyles.body.copyWith(
//           color: theme.textPrimary,
//           fontWeight: FontWeight.w600,
//         ),
//         subtitleStyle: AppTextStyles.label.copyWith(
//           color: theme.textSecondary,
//           fontWeight: FontWeight.w400,
//         ),
//       ),
//     );
//   }
// }

class _ProfileMenuItem {
  final String title;
  final VoidCallback onTap;

  const _ProfileMenuItem({required this.title, required this.onTap});
}

class _ProfileMenuCard extends StatelessWidget {
  final List<_ProfileMenuItem> items;

  const _ProfileMenuCard({required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return SectionCard(
      borderRadius: 24,
      padding: EdgeInsets.zero,
      liquidGlass: true,
      child: Column(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            AppActionRow(
              title: items[index].title,
              onTap: items[index].onTap,
              titleStyle: AppTextStyles.body.copyWith(
                color: theme.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (index < items.length - 1) const _ProfileDivider(),
          ],
        ],
      ),
    );
  }
}

class _ProfileDivider extends StatelessWidget {
  const _ProfileDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: AppDimens.gapM),
      color: context.appTheme.border,
    );
  }
}
