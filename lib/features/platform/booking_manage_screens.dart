import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../l10n/app_strings.dart';
import '../../ui/widgets/misc/nav_header.dart';
import 'booking_ui.dart';
import 'liquid_platform_ui.dart';

/// Full-screen reschedule flow: pick a day, load availability slots, confirm.
class BookingRescheduleScreen extends StatefulWidget {
  final String bookingId;
  final Map<String, dynamic> booking;

  const BookingRescheduleScreen({
    super.key,
    required this.bookingId,
    required this.booking,
  });

  @override
  State<BookingRescheduleScreen> createState() =>
      _BookingRescheduleScreenState();
}

class _BookingRescheduleScreenState extends State<BookingRescheduleScreen> {
  final _api = PlatformApi();
  late DateTime _selectedDay;
  List<Map<String, dynamic>> _slots = const [];
  Map<String, dynamic>? _selectedSlot;
  String? _businessId;
  String? _locationId;
  String? _serviceId;
  String? _staffId;
  bool _loadingMeta = true;
  bool _loadingSlots = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final current = DateTime.tryParse(
      widget.booking['starts_at']?.toString() ?? '',
    )?.toLocal();
    final now = DateTime.now();
    final seed = current != null && current.isAfter(now)
        ? current
        : now.add(const Duration(days: 1));
    _selectedDay = DateTime(seed.year, seed.month, seed.day);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loadingMeta = true;
      _error = null;
    });
    try {
      _businessId = widget.booking['business_id']?.toString();
      _locationId = widget.booking['location_id']?.toString();
      _serviceId = widget.booking['service_id']?.toString();
      _staffId = widget.booking['staff_id']?.toString();

      if (_businessId == null || _businessId!.isEmpty) {
        throw StateError('Missing business for this booking.');
      }

      if (_locationId == null ||
          _locationId!.isEmpty ||
          _serviceId == null ||
          _serviceId!.isEmpty) {
        final locations =
            await _api.get('/businesses/$_businessId/locations') as List? ??
            const [];
        final services =
            await _api.get('/businesses/$_businessId/services') as List? ??
            const [];
        if (locations.isNotEmpty &&
            (_locationId == null || _locationId!.isEmpty)) {
          _locationId = (locations.first as Map)['id']?.toString();
        }
        if (services.isNotEmpty &&
            (_serviceId == null || _serviceId!.isEmpty)) {
          _serviceId = (services.first as Map)['id']?.toString();
        }
      }

      if (_locationId == null ||
          _locationId!.isEmpty ||
          _serviceId == null ||
          _serviceId!.isEmpty) {
        throw StateError(
          'This venue has no bookable service/location for reschedule.',
        );
      }

      await _loadSlots();
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loadingMeta = false);
  }

  Future<void> _loadSlots() async {
    if (_businessId == null || _locationId == null || _serviceId == null) {
      return;
    }
    setState(() {
      _loadingSlots = true;
      _error = null;
      _selectedSlot = null;
    });
    try {
      final partySize =
          int.tryParse(widget.booking['party_size']?.toString() ?? '') ?? 1;
      final date =
          '${_selectedDay.year.toString().padLeft(4, '0')}-'
          '${_selectedDay.month.toString().padLeft(2, '0')}-'
          '${_selectedDay.day.toString().padLeft(2, '0')}';
      final result = await _api.get(
        '/businesses/$_businessId/availability',
        query: {
          'locationId': _locationId!,
          'serviceId': _serviceId!,
          'date': date,
          'partySize': '$partySize',
          if (_staffId != null && _staffId!.isNotEmpty) 'staffId': _staffId!,
        },
      );
      final raw = result is Map ? result['slots'] : null;
      _slots = raw is List
          ? raw
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
          : const [];
      if (_slots.isNotEmpty) _selectedSlot = _slots.first;
    } catch (e) {
      _error = '$e';
      _slots = const [];
    }
    if (mounted) setState(() => _loadingSlots = false);
  }

  Future<void> _confirm() async {
    final slot = _selectedSlot;
    if (slot == null || _submitting) return;
    final startsAt = slot['startsAt']?.toString();
    if (startsAt == null || startsAt.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await _api.post(
        '/bookings/${widget.bookingId}/reschedule',
        body: {
          'startsAt': startsAt,
          if (_staffId != null && _staffId!.isNotEmpty) 'staffId': _staffId,
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = '$e';
        });
      }
    }
  }

  List<DateTime> get _days {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    return List.generate(14, (i) => start.add(Duration(days: i + 1)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final businessName = BookingPresentation.businessTitle(
      businessName: widget.booking['business_name']?.toString(),
      confirmationCode: widget.booking['confirmation_code']?.toString() ?? '',
    );

    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Column(
          children: [
            AppNavHeader(title: strings.bookingRescheduleScreenTitle),
            Expanded(
              child: _loadingMeta
                  ? const BookingSkeletonList()
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      children: [
                        Text(businessName, style: theme.text.sectionTitle),
                        const SizedBox(height: 6),
                        Text(
                          strings.bookingRescheduleSubtitle,
                          style: theme.text.caption,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          strings.bookingSelectDate,
                          style: theme.text.label,
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 78,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _days.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final day = _days[index];
                              final selected =
                                  day.year == _selectedDay.year &&
                                  day.month == _selectedDay.month &&
                                  day.day == _selectedDay.day;
                              return _DayChip(
                                day: day,
                                selected: selected,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedDay = day);
                                  _loadSlots();
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          strings.bookingSelectTime,
                          style: theme.text.label,
                        ),
                        const SizedBox(height: 10),
                        if (_loadingSlots)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              strings.bookingLoadingSlots,
                              style: theme.text.caption,
                            ),
                          )
                        else if (_slots.isEmpty)
                          LiquidGlassBookingCard(
                            child: Text(
                              strings.bookingNoSlots,
                              style: theme.text.body,
                            ),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _slots.map((slot) {
                              final starts = DateTime.tryParse(
                                slot['startsAt']?.toString() ?? '',
                              )?.toLocal();
                              final label = starts == null
                                  ? '—'
                                  : BookingPresentation.formatTime(starts);
                              final selected = identical(slot, _selectedSlot);
                              return LiquidGlassButton(
                                label: label,
                                selected: selected,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedSlot = slot);
                                },
                              );
                            }).toList(),
                          ),
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _error!,
                            style: theme.text.caption.copyWith(
                              color: theme.destructive,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: LiquidGlassButton(
                  label: _submitting
                      ? strings.bookingSubmitting
                      : strings.bookingConfirmReschedule,
                  onTap: _selectedSlot == null || _submitting || _loadingSlots
                      ? null
                      : _confirm,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen waitlist join: preferred date + party size, then API submit.
class BookingWaitlistScreen extends StatefulWidget {
  final String bookingId;
  final Map<String, dynamic> booking;

  const BookingWaitlistScreen({
    super.key,
    required this.bookingId,
    required this.booking,
  });

  @override
  State<BookingWaitlistScreen> createState() => _BookingWaitlistScreenState();
}

class _BookingWaitlistScreenState extends State<BookingWaitlistScreen> {
  final _api = PlatformApi();
  late DateTime _preferredDay;
  late int _partySize;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final current = DateTime.tryParse(
      widget.booking['starts_at']?.toString() ?? '',
    )?.toLocal();
    final now = DateTime.now();
    final seed = (current ?? now).add(const Duration(days: 1));
    final day = seed.isAfter(now) ? seed : now.add(const Duration(days: 1));
    _preferredDay = DateTime(day.year, day.month, day.day);
    _partySize =
        int.tryParse(widget.booking['party_size']?.toString() ?? '') ?? 1;
    if (_partySize < 1) _partySize = 1;
    if (_partySize > 20) _partySize = 20;
  }

  List<DateTime> get _days {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    return List.generate(21, (i) => start.add(Duration(days: i + 1)));
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final date =
          '${_preferredDay.year.toString().padLeft(4, '0')}-'
          '${_preferredDay.month.toString().padLeft(2, '0')}-'
          '${_preferredDay.day.toString().padLeft(2, '0')}';
      await _api.post(
        '/bookings/${widget.bookingId}/join-waitlist',
        body: {'preferredDate': date, 'partySize': _partySize},
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final businessName = BookingPresentation.businessTitle(
      businessName: widget.booking['business_name']?.toString(),
      confirmationCode: widget.booking['confirmation_code']?.toString() ?? '',
    );

    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Column(
          children: [
            AppNavHeader(title: strings.bookingWaitlistScreenTitle),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                children: [
                  Text(businessName, style: theme.text.sectionTitle),
                  const SizedBox(height: 6),
                  Text(
                    strings.bookingWaitlistSubtitle,
                    style: theme.text.caption,
                  ),
                  const SizedBox(height: 18),
                  Text(strings.bookingPreferredDate, style: theme.text.label),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 78,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _days.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final day = _days[index];
                        final selected =
                            day.year == _preferredDay.year &&
                            day.month == _preferredDay.month &&
                            day.day == _preferredDay.day;
                        return _DayChip(
                          day: day,
                          selected: selected,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _preferredDay = day);
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(strings.bookingPartySize, style: theme.text.label),
                  const SizedBox(height: 10),
                  LiquidGlassBookingCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        _RoundIconButton(
                          icon: HugeIcons.strokeRoundedMinusSign,
                          enabled: _partySize > 1,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _partySize -= 1);
                          },
                        ),
                        Expanded(
                          child: Text(
                            BookingPresentation.formatGuests(_partySize),
                            textAlign: TextAlign.center,
                            style: theme.text.title,
                          ),
                        ),
                        _RoundIconButton(
                          icon: HugeIcons.strokeRoundedAdd01,
                          enabled: _partySize < 20,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _partySize += 1);
                          },
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: theme.text.caption.copyWith(
                        color: theme.destructive,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: LiquidGlassButton(
                  label: _submitting
                      ? strings.bookingSubmitting
                      : strings.bookingJoinWaitlistConfirm,
                  onTap: _submitting ? null : _submit,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final DateTime day;
  final bool selected;
  final VoidCallback onTap;

  const _DayChip({
    required this.day,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final weekday = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][day.weekday - 1];
    return Semantics(
      button: true,
      selected: selected,
      label: BookingPresentation.formatDate(day),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 64,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? theme.accent.withValues(alpha: theme.isDark ? 0.28 : 0.16)
                : theme.glassCard.withValues(alpha: theme.isDark ? 0.55 : 0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? theme.accent : theme.glassBorder,
              width: selected ? 1.2 : 0.8,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                weekday,
                style: theme.text.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: selected ? theme.accent : theme.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${day.day}',
                style: theme.text.label.copyWith(
                  fontWeight: FontWeight.w700,
                  color: selected ? theme.accent : theme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final List<List<dynamic>> icon;
  final bool enabled;
  final VoidCallback onTap;

  const _RoundIconButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Semantics(
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.glassCard.withValues(alpha: 0.7),
              border: Border.all(color: theme.glassBorder),
            ),
            child: Center(
              child: HugeIcon(icon: icon, size: 18, color: theme.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
