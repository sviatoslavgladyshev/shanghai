import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/theme/theme.dart';
import '../../data/platform/platform_models.dart';
import '../../features/discovery/app_language.dart';
import '../../features/discovery/discovery_preferences.dart';
import 'liquid_platform_ui.dart';

/// Localized booking presentation helpers (UI only).
class BookingPresentation {
  BookingPresentation._();

  static AppLanguage get _lang => DiscoveryPreferences.instance.language;

  static const _monthsRu = <String>[
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];
  static const _monthsEn = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _weekdaysRu = <String>[
    'Понедельник',
    'Вторник',
    'Среда',
    'Четверг',
    'Пятница',
    'Суббота',
    'Воскресенье',
  ];
  static const _weekdaysEn = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _weekdaysZh = <String>[
    '星期一',
    '星期二',
    '星期三',
    '星期四',
    '星期五',
    '星期六',
    '星期日',
  ];

  static String statusLabel(String raw) {
    switch (raw.toUpperCase()) {
      case 'CONFIRMED':
        return switch (_lang) {
          AppLanguage.en => 'Confirmed',
          AppLanguage.zh => '已确认',
          AppLanguage.ru => 'Подтверждено',
        };
      case 'COMPLETED':
        return switch (_lang) {
          AppLanguage.en => 'Completed',
          AppLanguage.zh => '已完成',
          AppLanguage.ru => 'Завершено',
        };
      case 'PENDING':
        return switch (_lang) {
          AppLanguage.en => 'Pending',
          AppLanguage.zh => '待确认',
          AppLanguage.ru => 'Ожидает',
        };
      case 'CANCELLED':
      case 'CANCELLED_BY_CUSTOMER':
      case 'CANCELLED_BY_BUSINESS':
      case 'NO_SHOW':
        return switch (_lang) {
          AppLanguage.en => 'Cancelled',
          AppLanguage.zh => '已取消',
          AppLanguage.ru => 'Отменено',
        };
      default:
        return raw;
    }
  }

  static BookingStatusTone statusTone(String raw) {
    switch (raw.toUpperCase()) {
      case 'CONFIRMED':
        return BookingStatusTone.confirmed;
      case 'COMPLETED':
        return BookingStatusTone.completed;
      case 'PENDING':
        return BookingStatusTone.pending;
      case 'CANCELLED':
      case 'CANCELLED_BY_CUSTOMER':
      case 'CANCELLED_BY_BUSINESS':
      case 'NO_SHOW':
        return BookingStatusTone.cancelled;
      default:
        return BookingStatusTone.neutral;
    }
  }

  /// Soft accent used as hero edge tint (not saturated).
  static Color statusAccent(String raw, {required bool isDark}) {
    switch (statusTone(raw)) {
      case BookingStatusTone.confirmed:
        return isDark ? const Color(0xFF3D9B78) : const Color(0xFF2F9E7A);
      case BookingStatusTone.completed:
        return isDark ? const Color(0xFF6B9BD1) : const Color(0xFF4A7FB5);
      case BookingStatusTone.pending:
        return isDark ? const Color(0xFFD4A05A) : const Color(0xFFC9852E);
      case BookingStatusTone.cancelled:
        return isDark ? const Color(0xFFD4788A) : const Color(0xFFC45B6E);
      case BookingStatusTone.neutral:
        return isDark ? const Color(0xFF8A9199) : const Color(0xFF6B7280);
    }
  }

  static const _weekdaysShortRu = <String>[
    'Пн',
    'Вт',
    'Ср',
    'Чт',
    'Пт',
    'Сб',
    'Вс',
  ];
  static const _weekdaysShortEn = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  static const _weekdaysShortZh = <String>['一', '二', '三', '四', '五', '六', '日'];
  static const _monthsShortRu = <String>[
    'янв.',
    'фев.',
    'мар.',
    'апр.',
    'мая',
    'июн.',
    'июл.',
    'авг.',
    'сен.',
    'окт.',
    'ноя.',
    'дек.',
  ];
  static const _monthsShortEn = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String shortWeekday(DateTime value) {
    final local = value.toLocal();
    return switch (_lang) {
      AppLanguage.en => _weekdaysShortEn[local.weekday - 1],
      AppLanguage.zh => _weekdaysShortZh[local.weekday - 1],
      AppLanguage.ru => _weekdaysShortRu[local.weekday - 1],
    };
  }

  static String shortMonth(DateTime value) {
    final local = value.toLocal();
    return switch (_lang) {
      AppLanguage.en => _monthsShortEn[local.month - 1],
      AppLanguage.zh => '${local.month}月',
      AppLanguage.ru => _monthsShortRu[local.month - 1],
    };
  }

  /// Compact date for strips: day number, optionally with short month.
  static String dateStripDayLabel(DateTime value, {required bool showMonth}) {
    final local = value.toLocal();
    if (!showMonth) return '${local.day}';
    return switch (_lang) {
      AppLanguage.zh => '${local.day}\n${shortMonth(local)}',
      _ => '${local.day} ${shortMonth(local)}',
    };
  }

  /// True when [slotLocal] falls on a later calendar day than [selectedDay].
  static bool isNextCalendarDay(DateTime selectedDay, DateTime slotLocal) {
    final day = DateTime(selectedDay.year, selectedDay.month, selectedDay.day);
    final slotDay = DateTime(slotLocal.year, slotLocal.month, slotLocal.day);
    return slotDay.isAfter(day);
  }

  /// Splits shared venue prefixes ("Юйюань · …") into context + short labels.
  static ({String? context, List<String> labels}) locationDisplayLabels(
    List<String> names,
  ) {
    if (names.isEmpty) return (context: null, labels: const []);
    const separators = <String>[' · ', ' - ', ' / ', ' ·', '–'];
    final parsed = <({String? prefix, String rest})>[];
    for (final name in names) {
      String? prefix;
      var rest = name.trim();
      for (final sep in separators) {
        final index = rest.indexOf(sep);
        if (index > 0) {
          prefix = rest.substring(0, index).trim();
          rest = rest.substring(index + sep.length).trim();
          break;
        }
      }
      parsed.add((prefix: prefix, rest: rest.isEmpty ? name.trim() : rest));
    }
    final prefixes = parsed
        .map((item) => item.prefix)
        .whereType<String>()
        .where((p) => p.isNotEmpty)
        .toSet();
    if (prefixes.length == 1 &&
        parsed.every((item) => item.prefix == prefixes.first)) {
      return (
        context: prefixes.first,
        labels: parsed.map((item) => item.rest).toList(),
      );
    }
    return (context: null, labels: names.map((n) => n.trim()).toList());
  }

  static String formatDate(DateTime value) {
    final local = value.toLocal();
    return switch (_lang) {
      AppLanguage.en =>
        '${local.day} ${_monthsEn[local.month - 1]} ${local.year}',
      AppLanguage.zh => '${local.year}年${local.month}月${local.day}日',
      AppLanguage.ru =>
        '${local.day} ${_monthsRu[local.month - 1]} ${local.year}',
    };
  }

  static String formatDateLong(DateTime value) {
    final local = value.toLocal();
    final weekday = switch (_lang) {
      AppLanguage.en => _weekdaysEn[local.weekday - 1],
      AppLanguage.zh => _weekdaysZh[local.weekday - 1],
      AppLanguage.ru => _weekdaysRu[local.weekday - 1],
    };
    return '$weekday, ${formatDate(local)}';
  }

  static String formatTime(DateTime value) {
    final local = value.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatGuests(int count) {
    return switch (_lang) {
      AppLanguage.en => count == 1 ? '$count guest' : '$count guests',
      AppLanguage.zh => '$count 位',
      AppLanguage.ru => () {
        final n = count.abs() % 100;
        final n1 = n % 10;
        if (n > 10 && n < 20) return '$count гостей';
        if (n1 == 1) return '$count гость';
        if (n1 >= 2 && n1 <= 4) return '$count гостя';
        return '$count гостей';
      }(),
    };
  }

  static String formatPrice(int totalMinor, String currency) {
    final major = totalMinor / 100;
    if (totalMinor == 0) {
      return switch (_lang) {
        AppLanguage.en => 'Free',
        AppLanguage.zh => '免费',
        AppLanguage.ru => 'Бесплатно',
      };
    }
    final amount = major == major.roundToDouble()
        ? major.toInt().toString()
        : major.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return '$amount $currency';
  }

  static String reservationLabel(String code) => switch (_lang) {
    AppLanguage.en => 'Booking $code',
    AppLanguage.zh => '预订 $code',
    AppLanguage.ru => 'Бронь №$code',
  };

  static String businessTitle({
    required String? businessName,
    required String confirmationCode,
  }) {
    final name = businessName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return switch (_lang) {
      AppLanguage.en => 'Booking',
      AppLanguage.zh => '预订',
      AppLanguage.ru => 'Бронирование',
    };
  }

  static String? chineseName(Map<String, dynamic> map) {
    for (final key in [
      'business_name_zh',
      'business_name_zh_hans',
      'name_zh',
      'chinese_name',
    ]) {
      final value = map[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    final nested = map['business_name_i18n'];
    if (nested is Map) {
      final zh = (nested['zh'] ?? nested['zh-Hans'] ?? nested['zh_CN'])
          ?.toString()
          .trim();
      if (zh != null && zh.isNotEmpty) return zh;
    }
    return null;
  }
}

enum BookingStatusTone { confirmed, completed, pending, cancelled, neutral }

class BookingStatusCapsule extends StatelessWidget {
  final String status;

  const BookingStatusCapsule(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final tone = BookingPresentation.statusTone(status);
    final colors = _palette(theme, tone);
    return Semantics(
      label: BookingPresentation.statusLabel(status),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.$1,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: colors.$2, width: 0.8),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            BookingPresentation.statusLabel(status),
            style: theme.text.caption.copyWith(
              color: colors.$3,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  (Color, Color, Color) _palette(AppThemeData theme, BookingStatusTone tone) {
    switch (tone) {
      case BookingStatusTone.confirmed:
        return (
          const Color(0x1A2F9E7A),
          const Color(0x402F9E7A),
          theme.isDark ? const Color(0xFF7DDBB8) : const Color(0xFF1F7A5C),
        );
      case BookingStatusTone.completed:
        return (
          const Color(0x1A4A7FB5),
          const Color(0x404A7FB5),
          theme.isDark ? const Color(0xFF9EC0E8) : const Color(0xFF2F5F8F),
        );
      case BookingStatusTone.pending:
        return (
          const Color(0x1AD97706),
          const Color(0x40D97706),
          theme.isDark ? const Color(0xFFF0C078) : const Color(0xFFB45309),
        );
      case BookingStatusTone.cancelled:
        return (
          const Color(0x1AE11D48),
          const Color(0x40E11D48),
          theme.isDark ? const Color(0xFFF0A0B0) : const Color(0xFFBE123C),
        );
      case BookingStatusTone.neutral:
        return (
          theme.accent.withValues(alpha: 0.12),
          theme.accent.withValues(alpha: 0.28),
          theme.accent,
        );
    }
  }
}

class BookingPassCard extends StatefulWidget {
  final BookingSummary booking;
  final VoidCallback onOpen;
  final VoidCallback? onShowQr;
  final VoidCallback? onDirections;
  final VoidCallback? onMessage;

  const BookingPassCard({
    super.key,
    required this.booking,
    required this.onOpen,
    this.onShowQr,
    this.onDirections,
    this.onMessage,
  });

  @override
  State<BookingPassCard> createState() => _BookingPassCardState();
}

class _BookingPassCardState extends State<BookingPassCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final b = widget.booking;
    final title = BookingPresentation.businessTitle(
      businessName: b.businessName,
      confirmationCode: b.confirmationCode,
    );
    final date = BookingPresentation.formatDate(b.startsAt);
    final time = BookingPresentation.formatTime(b.startsAt);
    final guests = BookingPresentation.formatGuests(b.partySize);
    final code = BookingPresentation.reservationLabel(b.confirmationCode);

    return Semantics(
      button: true,
      label: [
        title,
        BookingPresentation.statusLabel(b.status),
        date,
        time,
        guests,
        code,
      ].join('. '),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onOpen,
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: LiquidGlassBookingCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.text.title.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            code,
                            style: theme.text.caption.copyWith(
                              fontSize: 13,
                              color: theme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    BookingStatusCapsule(b.status),
                  ],
                ),
                const SizedBox(height: 16),
                _MetaRow(icon: HugeIcons.strokeRoundedCalendar01, label: date),
                const SizedBox(height: 8),
                _MetaRow(icon: HugeIcons.strokeRoundedClock01, label: time),
                const SizedBox(height: 8),
                _MetaRow(icon: HugeIcons.strokeRoundedUserGroup, label: guests),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ActionChip(
                          icon: HugeIcons.strokeRoundedArrowRight01,
                          label: 'Открыть',
                          onTap: widget.onOpen,
                        ),
                        if (widget.onShowQr != null)
                          _ActionChip(
                            icon: HugeIcons.strokeRoundedQrCode01,
                            label: 'QR',
                            onTap: widget.onShowQr!,
                          ),
                        if (widget.onDirections != null)
                          _ActionChip(
                            icon: HugeIcons.strokeRoundedLocation01,
                            label: 'Маршрут',
                            onTap: widget.onDirections!,
                          ),
                        if (widget.onMessage != null)
                          _ActionChip(
                            icon: HugeIcons.strokeRoundedMessage01,
                            label: 'Чат',
                            onTap: widget.onMessage!,
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.isDark
                ? const Color(0x18FFFFFF)
                : theme.glassCard.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: theme.glassBorder, width: 0.8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                HugeIcon(icon: icon, size: 14, color: theme.textSecondary),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.text.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;

  const _MetaRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Row(
      children: [
        HugeIcon(icon: icon, size: 18, color: theme.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: theme.text.body.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class BookingSkeletonList extends StatelessWidget {
  const BookingSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: const [
        _SkeletonCard(),
        SizedBox(height: 8),
        _SkeletonCard(),
        SizedBox(height: 8),
        _SkeletonCard(),
      ],
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: theme.textMuted.withValues(alpha: theme.isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
    );

    return LiquidGlassBookingCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: bar(160, 22)),
              bar(78, 24),
            ],
          ),
          const SizedBox(height: 10),
          bar(120, 13),
          const SizedBox(height: 18),
          bar(140, 16),
          const SizedBox(height: 10),
          bar(70, 16),
          const SizedBox(height: 10),
          bar(90, 16),
        ],
      ),
    );
  }
}
