part of 'discovery_screens.dart';

class UsefulChinaScreen extends StatelessWidget {
  const UsefulChinaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppNavHeader(
              title: strings.usefulChinaGuidesTitle,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  DiscoveryGlassSurface(
                    radius: discoveryGlassCardRadius,
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            strings.usefulChinaIntroBody,
                            style: theme.text.body,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Builder(
                    builder: (context) {
                      final guides = discoveryGuides(strings);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: discoveryGuideGroups(strings).map((group) {
                          final articles = guides
                              .where(
                                (article) =>
                                    group.articleIds.contains(article.id),
                              )
                              .toList();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    HugeIcon(
                                      icon: group.icon,
                                      color: theme.accent,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        group.title,
                                        style: theme.text.title,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  group.description,
                                  style: theme.text.caption,
                                ),
                                const SizedBox(height: 10),
                                ...articles.map(
                                  (article) => DiscoveryGlassListRow(
                                    icon: article.icon,
                                    label: article.title,
                                    onTap: () => Navigator.push(
                                      context,
                                      discoveryGlassPageRoute(
                                        _GuideArticleScreen(article: article),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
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

class _GuideArticleScreen extends StatelessWidget {
  final _GuideArticle article;
  const _GuideArticleScreen({required this.article});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppNavHeader(
              title: article.title,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  DiscoveryGlassSurface(
                    radius: discoveryGlassCardRadius,
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.accent.withValues(
                              alpha: theme.isDark ? 0.18 : 0.12,
                            ),
                          ),
                          child: HugeIcon(
                            icon: article.icon,
                            size: 28,
                            color: theme.accent,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(article.title, style: theme.text.screenTitle),
                        const SizedBox(height: 10),
                        Text(article.intro, style: theme.text.body),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ...article.sections.map(
                    (section) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: DiscoveryGlassSurface(
                        radius: discoveryGlassCardRadius,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(section.title, style: theme.text.title),
                            const SizedBox(height: 12),
                            ...section.points.indexed.map(
                              (entry) => Padding(
                                padding: const EdgeInsets.only(bottom: 11),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 25,
                                      height: 25,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: theme.accent.withValues(
                                          alpha: theme.isDark ? .16 : .1,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        '${entry.$1 + 1}',
                                        style: theme.text.caption.copyWith(
                                          color: theme.accent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        entry.$2,
                                        style: theme.text.body,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  DiscoveryGlassSurface(
                    radius: discoveryGlassControlRadius,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedInformationCircle,
                          color: theme.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            strings.usefulChinaDisclaimer,
                            style: theme.text.caption,
                          ),
                        ),
                      ],
                    ),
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

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) =>
      Text(text, style: context.appTheme.text.title);
}

class _Tag extends StatelessWidget {
  final String text;
  const _Tag(this.text);
  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.surfaceAlt.withValues(alpha: theme.isDark ? 0.72 : 0.92),
        borderRadius: BorderRadius.circular(AppDimens.radiusFull),
        border: Border.all(
          color: theme.border.withValues(alpha: theme.isDark ? 0.55 : 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HugeIcon(
              icon: _tagIcon(text),
              size: 13,
              color: theme.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              text,
              style: theme.text.caption.copyWith(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  final List<Widget> children;
  const _InfoPanel({required this.children});
  @override
  Widget build(BuildContext context) => DiscoveryGlassSurface(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    radius: discoveryGlassCardRadius,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class _Requirement extends StatelessWidget {
  final String label;
  final bool value;
  const _Requirement(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          HugeIcon(
            icon: value
                ? HugeIcons.strokeRoundedCheckmarkCircle02
                : HugeIcons.strokeRoundedCancel01,
            size: 19,
            color: value
                ? context.appTheme.success
                : context.appTheme.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Text(
            value ? strings.yesLabel : strings.noLabel,
            style: context.appTheme.text.label,
          ),
        ],
      ),
    );
  }
}

class _PaymentMethods extends StatelessWidget {
  final List<String> methods;
  const _PaymentMethods({required this.methods});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: methods
        .map(
          (method) => Semantics(
            label: method,
            button: false,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.appTheme.surfaceAlt.withValues(
                  alpha: context.appTheme.isDark ? 0.72 : 0.92,
                ),
                borderRadius: BorderRadius.circular(AppDimens.radiusFull),
                border: Border.all(
                  color: context.appTheme.border.withValues(alpha: 0.65),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: _PaymentIcon(method: method),
              ),
            ),
          ),
        )
        .toList(),
  );
}

class _PaymentIcon extends StatelessWidget {
  final String method;
  const _PaymentIcon({required this.method});

  @override
  Widget build(BuildContext context) {
    final normalized = method.toLowerCase();
    if (normalized.contains('alipay')) {
      return SvgPicture.asset(
        'assets/icon/alipay.svg',
        width: 21,
        height: 21,
        colorFilter: const ColorFilter.mode(Color(0xFF1677FF), BlendMode.srcIn),
        semanticsLabel: 'Alipay',
      );
    }
    if (normalized.contains('wechat')) {
      return SvgPicture.asset(
        'assets/icon/wechat.svg',
        width: 21,
        height: 21,
        semanticsLabel: 'WeChat Pay',
      );
    }
    if (normalized.contains('visa')) {
      return SvgPicture.asset(
        'assets/icon/visa.svg',
        width: 28,
        height: 18,
        fit: BoxFit.contain,
        semanticsLabel: 'Visa',
      );
    }
    if (normalized.contains('master')) {
      return SvgPicture.asset(
        'assets/icon/mastercard.svg',
        width: 28,
        height: 18,
        fit: BoxFit.contain,
        semanticsLabel: 'Mastercard',
      );
    }
    if (normalized.contains('union') || normalized.contains('银联')) {
      return SvgPicture.asset(
        'assets/icon/unionpay.svg',
        width: 28,
        height: 18,
        fit: BoxFit.contain,
        semanticsLabel: 'UnionPay',
      );
    }
    if (normalized.contains('amex') ||
        normalized.contains('american express') ||
        normalized.contains('american')) {
      return SvgPicture.asset(
        'assets/icon/amex.svg',
        width: 28,
        height: 18,
        fit: BoxFit.contain,
        semanticsLabel: 'American Express',
      );
    }
    if (normalized.contains('налич') || normalized.contains('cash')) {
      return HugeIcon(
        icon: HugeIcons.strokeRoundedPayment01,
        size: 21,
        color: context.appTheme.success,
      );
    }
    return HugeIcon(
      icon: HugeIcons.strokeRoundedCreditCard,
      size: 21,
      color: context.appTheme.textSecondary,
    );
  }
}
