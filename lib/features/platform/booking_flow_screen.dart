import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../features/discovery/app_language.dart';
import '../../features/discovery/discovery_preferences.dart';
import '../../l10n/app_strings.dart';
import '../../ui/widgets/misc/nav_header.dart';
import 'booking_flow_ui.dart';
import 'booking_ui.dart';
import 'liquid_platform_ui.dart';
import 'platform_screens.dart'
    show
        ConversationsScreen,
        BookingDetailScreen,
        MyBookingsScreen,
        platformRoute;

/// Guided booking creation with liquid-glass selectors and a sticky confirm.
class BookingFlowScreen extends StatefulWidget {
  final String businessId;
  final String businessName;

  const BookingFlowScreen({
    super.key,
    required this.businessId,
    required this.businessName,
  });

  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  final _api = PlatformApi();

  List<dynamic> _services = const [];
  List<dynamic> _locations = const [];
  List<dynamic> _staff = const [];
  List<dynamic> _slots = const [];

  dynamic _service;
  dynamic _location;
  dynamic _teamMember;
  dynamic _slot;

  late DateTime _selectedDate;
  int _partySize = 1;
  int _availabilityGeneration = 0;

  bool _bootstrapping = true;
  bool _slotsLoading = false;
  bool _submitting = false;
  bool _showIncompleteHint = false;
  String? _error;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final seed = now.add(const Duration(days: 1));
    _selectedDate = DateTime(seed.year, seed.month, seed.day);
    _bootstrap();
  }

  List<DateTime> get _days {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    return List.generate(14, (i) => start.add(Duration(days: i + 1)));
  }

  int get _maxGuests {
    final raw = _service is Map
        ? (_service['maximumParticipants'] ??
              _service['maximum_participants'] ??
              12)
        : 12;
    final parsed = int.tryParse(raw.toString()) ?? 12;
    return parsed.clamp(1, 100);
  }

  bool get _canConfirm =>
      _service != null &&
      _location != null &&
      _slot != null &&
      !_slotsLoading &&
      !_submitting &&
      !_bootstrapping;

  Future<void> _bootstrap() async {
    setState(() {
      _bootstrapping = true;
      _error = null;
    });
    try {
      final services =
          await _api.get('/businesses/${widget.businessId}/services')
              as List? ??
          const [];
      final locations =
          await _api.get('/businesses/${widget.businessId}/locations')
              as List? ??
          const [];
      _services = List<dynamic>.from(services);
      _locations = List<dynamic>.from(locations);
      if (_services.isNotEmpty && _locations.isNotEmpty) {
        _service = _services.first;
        _location = _locations.first;
        final max = _maxGuests;
        if (_partySize > max) _partySize = max;
        await _loadStaff();
        await _loadAvailability();
      }
    } catch (_) {
      _error = 'load_failed';
    }
    if (mounted) setState(() => _bootstrapping = false);
  }

  Future<void> _loadStaff() async {
    if (_service == null || _location == null) return;
    _staff =
        await _api.get(
              '/businesses/${widget.businessId}/staff',
              query: {
                'locationId': _location['id']?.toString() ?? '',
                'serviceId': _service['id']?.toString() ?? '',
              },
            )
            as List? ??
        const [];
    _teamMember = _staff.isEmpty ? null : _staff.first;
  }

  Future<void> _loadAvailability() async {
    if (_service == null || _location == null) return;
    final generation = ++_availabilityGeneration;
    setState(() {
      _slotsLoading = true;
      _submitError = null;
    });
    try {
      final date =
          '${_selectedDate.year.toString().padLeft(4, '0')}-'
          '${_selectedDate.month.toString().padLeft(2, '0')}-'
          '${_selectedDate.day.toString().padLeft(2, '0')}';
      final result = await _api.get(
        '/businesses/${widget.businessId}/availability',
        query: {
          'locationId': _location['id']?.toString() ?? '',
          'serviceId': _service['id']?.toString() ?? '',
          'date': date,
          'partySize': '$_partySize',
          if (_teamMember != null)
            'staffId': _teamMember['id']?.toString() ?? '',
        },
      );
      if (!mounted || generation != _availabilityGeneration) return;
      final rawSlots = result is Map ? result['slots'] : null;
      _slots = rawSlots is List ? List<dynamic>.from(rawSlots) : const [];
      _slot = _slots.isEmpty ? null : _slots.first;
    } catch (_) {
      if (!mounted || generation != _availabilityGeneration) return;
      _slots = const [];
      _slot = null;
    }
    if (mounted && generation == _availabilityGeneration) {
      setState(() => _slotsLoading = false);
    }
  }

  Future<void> _onSelectionChanged({bool reloadStaff = false}) async {
    setState(() {
      _showIncompleteHint = false;
      _submitError = null;
    });
    try {
      if (reloadStaff) await _loadStaff();
      await _loadAvailability();
    } catch (_) {
      if (mounted) {
        setState(() {
          _slots = const [];
          _slot = null;
          _slotsLoading = false;
        });
      }
    }
  }

  Future<void> _confirm() async {
    if (!_canConfirm) {
      setState(() => _showIncompleteHint = true);
      return;
    }
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _submitError = null;
      _showIncompleteHint = false;
    });
    try {
      final lang = DiscoveryPreferences.instance.language;
      final created = await _api.post(
        '/bookings',
        idempotencyKey: 'mobile-${DateTime.now().microsecondsSinceEpoch}',
        body: {
          'businessId': widget.businessId,
          'locationId': _location['id'],
          'serviceId': _service['id'],
          if (_teamMember != null) 'staffId': _teamMember['id'],
          'startsAt': _slot['startsAt'],
          'partySize': _partySize,
          'customerName': switch (lang) {
            AppLanguage.en => 'Traveler',
            AppLanguage.zh => '旅客',
            AppLanguage.ru => 'Путешественник',
          },
          'languagePreference': switch (lang) {
            AppLanguage.en => 'en',
            AppLanguage.zh => 'zh-Hans',
            AppLanguage.ru => 'ru',
          },
        },
      );
      final bookingId = created is Map ? created['id']?.toString() : null;
      if (!mounted) return;
      if (bookingId != null) {
        Navigator.pushReplacement(
          context,
          platformRoute(BookingDetailScreen(bookingId, justCreated: true)),
        );
        return;
      }
      Navigator.pushReplacement(
        context,
        platformRoute(const MyBookingsScreen()),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = 'submit_failed';
      });
    }
  }

  String _localizedMapText(dynamic value, String fallback) {
    if (value is Map) {
      final map = value.map((k, v) => MapEntry(k.toString(), v));
      final picked =
          map['ru'] ??
          map['en'] ??
          map['zh-Hans'] ??
          (map.values.isEmpty ? null : map.values.first);
      if (picked != null && picked.toString().trim().isNotEmpty) {
        return picked.toString();
      }
    } else if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString();
    }
    return fallback;
  }

  String _serviceLabel(dynamic item) =>
      _localizedMapText(item is Map ? item['name'] : null, '—');

  String _locationFullName(dynamic item) =>
      item is Map ? (item['name']?.toString() ?? '—') : '—';

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);

    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                AppNavHeader(title: strings.bookingFlowTitle),
                Expanded(child: _buildBody(context, strings, theme)),
              ],
            ),
            if (!_bootstrapping &&
                _error == null &&
                _services.isNotEmpty &&
                _locations.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: BookingConfirmationFooter(
                  label: strings.bookingFlowConfirm,
                  enabled: _canConfirm,
                  submitting: _submitting,
                  hint: _showIncompleteHint && !_canConfirm
                      ? strings.bookingFlowIncomplete
                      : (_submitError != null
                            ? strings.bookingFlowSubmitFailed
                            : null),
                  onConfirm: _confirm,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppStrings strings,
    AppThemeData theme,
  ) {
    if (_bootstrapping) {
      return Center(
        child: Text(
          strings.bookingFlowLoadingServices,
          style: theme.text.caption,
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LiquidGlassCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  strings.bookingFlowSubmitFailed,
                  textAlign: TextAlign.center,
                  style: theme.text.body,
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: _bootstrap,
                  child: Text(
                    strings.bookingFlowRetry,
                    style: theme.text.label.copyWith(color: theme.accent),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_services.isEmpty || _locations.isEmpty) {
      return _notConfigured(context, strings);
    }

    final serviceLabels = _services.map(_serviceLabel).toList();
    final serviceIndex = _service == null ? 0 : _services.indexOf(_service);
    final locationNames = _locations.map(_locationFullName).toList();
    final locationParts = BookingPresentation.locationDisplayLabels(
      locationNames,
    );
    final locationIndex = _location == null ? 0 : _locations.indexOf(_location);
    final locationSegmentLabels = locationParts.context != null
        ? locationParts.labels
        : locationNames;

    final locationShort =
        locationParts.context != null &&
            locationIndex >= 0 &&
            locationIndex < locationParts.labels.length
        ? '${locationParts.context} · ${locationParts.labels[locationIndex]}'
        : _locationFullName(_location);

    final slotOptions = _slots.map((raw) {
      final map = raw is Map
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{};
      final starts = DateTime.tryParse(
        map['startsAt']?.toString() ?? '',
      )?.toLocal();
      final id = map['startsAt']?.toString() ?? raw.toString();
      final timeLabel = starts == null
          ? '—'
          : BookingPresentation.formatTime(starts);
      return BookingTimeSlotOption(
        id: id,
        timeLabel: timeLabel,
        selected: identical(raw, _slot),
        onTap: () => setState(() {
          _slot = raw;
          _showIncompleteHint = false;
        }),
      );
    }).toList();

    final summaryDate = BookingPresentation.formatDate(_selectedDate);
    final summaryTime = () {
      final starts = _slot is Map
          ? DateTime.tryParse(_slot['startsAt']?.toString() ?? '')?.toLocal()
          : null;
      if (starts == null) return null;
      return BookingPresentation.formatTime(starts);
    }();

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        BookingConfirmationFooter.scrollBottomPadding(
          context,
          hasHint: _showIncompleteHint || _submitError != null,
        ),
      ),
      children: [
        BookingFlowBusinessHeader(
          businessName: widget.businessName,
          subtitle: strings.bookingFlowSubtitle,
        ),
        const SizedBox(height: AppDimens.gapL),
        BookingFlowSection(
          title: strings.bookingFlowService,
          child: LiquidSegmentedSelector(
            labels: serviceLabels,
            selectedIndex: serviceIndex < 0 ? 0 : serviceIndex,
            onChanged: (index) {
              setState(() => _service = _services[index]);
              final max = _maxGuests;
              if (_partySize > max) {
                setState(() => _partySize = max);
              }
              _onSelectionChanged(reloadStaff: true);
            },
          ),
        ),
        const SizedBox(height: AppDimens.gapL),
        BookingFlowSection(
          title: strings.bookingFlowLocation,
          contextLabel: locationParts.context,
          child: LiquidSegmentedSelector(
            labels: locationSegmentLabels,
            selectedIndex: locationIndex < 0 ? 0 : locationIndex,
            scrollable: locationSegmentLabels.length > 3,
            onChanged: (index) {
              setState(() => _location = _locations[index]);
              _onSelectionChanged(reloadStaff: true);
            },
          ),
        ),
        if (_staff.isNotEmpty) ...[
          const SizedBox(height: AppDimens.gapL),
          BookingFlowSection(
            title: strings.bookingFlowStaff,
            child: LiquidSegmentedSelector(
              labels: _staff
                  .map(
                    (item) => item is Map
                        ? (item['displayName']?.toString() ?? '—')
                        : '—',
                  )
                  .toList(),
              selectedIndex: _teamMember == null
                  ? 0
                  : (_staff.indexOf(_teamMember).clamp(0, _staff.length - 1)),
              scrollable: _staff.length > 3,
              onChanged: (index) {
                setState(() => _teamMember = _staff[index]);
                _onSelectionChanged();
              },
            ),
          ),
        ],
        const SizedBox(height: AppDimens.gapL),
        BookingFlowSection(
          title: strings.bookingFlowDate,
          child: BookingDateStrip(
            days: _days,
            selected: _selectedDate,
            onChanged: (day) {
              setState(() => _selectedDate = day);
              _onSelectionChanged();
            },
          ),
        ),
        const SizedBox(height: AppDimens.gapL),
        BookingFlowSection(
          title: strings.bookingFlowGuests,
          child: GuestStepper(
            value: _partySize,
            min: 1,
            max: _maxGuests,
            decreaseLabel: strings.bookingFlowDecreaseGuests,
            increaseLabel: strings.bookingFlowIncreaseGuests,
            onChanged: (next) {
              setState(() => _partySize = next);
              _onSelectionChanged();
            },
          ),
        ),
        const SizedBox(height: AppDimens.gapL),
        BookingTimeSelector(
          title: strings.bookingFlowAvailableTimes,
          contextLine:
              '${BookingPresentation.formatDate(_selectedDate)} · $locationShort',
          loading: _slotsLoading,
          loadingLabel: strings.bookingFlowLoadingSlots,
          emptyLabel: strings.bookingFlowNoTimes,
          slots: slotOptions,
        ),
        const SizedBox(height: AppDimens.gapL),
        BookingSummaryCard(
          title: strings.bookingFlowSummary,
          service: _serviceLabel(_service),
          location: locationShort,
          date: summaryDate,
          time: summaryTime,
          guests: BookingPresentation.formatGuests(_partySize),
        ),
        const SizedBox(height: AppDimens.gapS),
      ],
    );
  }

  Widget _notConfigured(BuildContext context, AppStrings strings) {
    final theme = context.appTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: LiquidGlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.accent.withValues(alpha: .14),
                ),
                child: Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedCalendar01,
                    size: 30,
                    color: theme.accent,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                strings.bookingFlowNotConfiguredTitle,
                textAlign: TextAlign.center,
                style: theme.text.title,
              ),
              const SizedBox(height: 10),
              Text(
                strings.bookingFlowNotConfiguredBody(widget.businessName),
                textAlign: TextAlign.center,
                style: theme.text.body,
              ),
              const SizedBox(height: 18),
              LiquidGlassButton(
                label: strings.bookingFlowMessageBusiness,
                onTap: () => Navigator.pushReplacement(
                  context,
                  platformRoute(
                    ConversationsScreen(
                      businessId: widget.businessId,
                      businessName: widget.businessName,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              LiquidGlassButton(
                label: strings.bookingFlowBack,
                onTap: () => Navigator.maybePop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
