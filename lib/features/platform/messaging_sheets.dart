import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/theme/theme.dart';
import '../../data/discovery/business.dart';
import '../../features/discovery/discovery_preferences.dart';
import '../../l10n/app_strings.dart';
import '../../ui/widgets/buttons/close_button.dart';
import 'location_map_picker.dart';
import 'messaging_ui.dart' show ConversationAvatar;

Future<T?> showChatBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxHeightFactor = 0.92,
  bool expandToMax = false,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'dismiss',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    pageBuilder: (dialogContext, _, _) => _ChatBottomSheetHost(
      maxHeightFactor: maxHeightFactor,
      expandToMax: expandToMax,
      builder: builder,
    ),
  );
}

class _ChatBottomSheetHost extends StatefulWidget {
  final WidgetBuilder builder;
  final double maxHeightFactor;
  final bool expandToMax;

  const _ChatBottomSheetHost({
    required this.builder,
    required this.maxHeightFactor,
    required this.expandToMax,
  });

  @override
  State<_ChatBottomSheetHost> createState() => _ChatBottomSheetHostState();
}

class _ChatBottomSheetHostState extends State<_ChatBottomSheetHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  double _dragOffset = 0;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 230),
    )..forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Future<void> dismiss([Object? result]) async {
    if (_closing || !mounted) return;
    _closing = true;
    final height = MediaQuery.sizeOf(context).height;
    final start = _dragOffset;
    setState(() => _dragOffset = 0);
    _entrance.value = (1 - start / height).clamp(0.0, 1.0);
    await _entrance.reverse();
    if (mounted) Navigator.pop(context, result);
  }

  void _onDragUpdate(double deltaDy) {
    if (_closing) return;
    final next = (_dragOffset + deltaDy).clamp(0.0, 1200.0);
    if (next != _dragOffset) setState(() => _dragOffset = next);
  }

  void _onDragEnd(double velocity) {
    if (_closing) return;
    final height = MediaQuery.sizeOf(context).height;
    if (_dragOffset > height * 0.14 || velocity > 900) {
      dismiss();
    } else {
      setState(() => _dragOffset = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final maxHeight = size.height * widget.maxHeightFactor;

    return AnimatedBuilder(
      animation: _entrance,
      builder: (context, child) {
        final progress = Curves.easeOutCubic.transform(_entrance.value);
        final dismissProgress = 1 - (_dragOffset / size.height).clamp(0.0, 1.0);
        return SizedBox.expand(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: dismiss,
                  child: ColoredBox(
                    color: Color.fromRGBO(
                      0,
                      0,
                      0,
                      0.32 * _entrance.value * dismissProgress,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Transform.translate(
                  offset: Offset(0, (1 - progress) * size.height + _dragOffset),
                  child: child,
                ),
              ),
            ],
          ),
        );
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: maxHeight,
          minHeight: widget.expandToMax ? maxHeight : 0,
        ),
        child: widget.expandToMax
            ? SizedBox(
                height: maxHeight,
                child: Builder(builder: widget.builder),
              )
            : Builder(builder: widget.builder),
      ),
    );
  }
}

class ChatSheetChrome extends StatelessWidget {
  final Widget body;
  final Widget? stickyFooter;

  const ChatSheetChrome({super.key, required this.body, this.stickyFooter});

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final host = context.findAncestorStateOfType<_ChatBottomSheetHostState>();
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final panelColor = t.isDark
        ? const Color(0xFF141418)
        : const Color(0xFFF7F8FA);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: panelColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: t.border.withValues(alpha: 0.7))),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: t.isDark ? 0.38 : 0.18),
            blurRadius: 34,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (details) =>
                host?._onDragUpdate(details.delta.dy),
            onVerticalDragEnd: (details) =>
                host?._onDragEnd(details.primaryVelocity ?? 0),
            child: SizedBox(
              height: 56,
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      margin: const EdgeInsets.only(top: 10),
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: t.textMuted.withValues(alpha: 0.38),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: AppCloseButton(
                      size: 42,
                      onTap: () => host?.dismiss(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Flexible(child: body),
          if (stickyFooter != null)
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + bottomInset),
              decoration: BoxDecoration(
                color: panelColor,
                border: Border(
                  top: BorderSide(color: t.border.withValues(alpha: 0.7)),
                ),
              ),
              child: stickyFooter,
            ),
        ],
      ),
    );
  }
}

Future<void> showEncryptionInfoSheet(BuildContext context) {
  return showChatBottomSheet<void>(
    context: context,
    maxHeightFactor: 0.48,
    builder: (_) => ChatSheetChrome(body: const _SecureConnectionContent()),
  );
}

class _SecureConnectionContent extends StatelessWidget {
  const _SecureConnectionContent();

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final s = AppStrings.of(context);
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;
    final cardColor = t.isDark ? const Color(0xFF1C1C22) : AppColors.white;

    return ListView(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, 4, 20, 16 + bottomPad),
      children: [
        Text(
          s.chatEncryptionTitle,
          style: t.text.screenTitle.copyWith(fontSize: 22, height: 1.15),
        ),
        const SizedBox(height: 6),
        Text(
          s.chatConnectionProtectedLong,
          style: t.text.caption.copyWith(
            color: t.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: t.isDark
                  ? AppColors.white.withValues(alpha: 0.08)
                  : const Color(0xFFE8EAED),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.isDark
                      ? AppColors.white.withValues(alpha: 0.08)
                      : const Color(0xFFF0F1F3),
                ),
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedLock,
                  size: 18,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.chatEncryptionBody,
                  style: t.text.body.copyWith(
                    color: t.textPrimary.withValues(alpha: 0.9),
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Action that should keep the about-business sheet underneath (push / nested sheet).
typedef BusinessSheetNavAction = void Function(BuildContext sheetContext);

Future<void> showBusinessInfoSheet(
  BuildContext context, {
  required Business business,
  required String presenceLabel,
  required bool online,
  BusinessSheetNavAction? onOpenFullCard,
  BusinessSheetNavAction? onOpenRoute,
  BusinessSheetNavAction? onOpenReviews,
  BusinessSheetNavAction? onSecurity,
  VoidCallback? onReport,
}) {
  return showChatBottomSheet<void>(
    context: context,
    maxHeightFactor: 0.92,
    builder: (_) => ChatSheetChrome(
      body: _BusinessInfoContent(
        business: business,
        presenceLabel: presenceLabel,
        online: online,
        onOpenFullCard: onOpenFullCard,
        onOpenRoute: onOpenRoute,
        onOpenReviews: onOpenReviews,
        onSecurity: onSecurity,
        onReport: onReport,
      ),
    ),
  );
}

class _BusinessInfoContent extends StatefulWidget {
  final Business business;
  final String presenceLabel;
  final bool online;
  final BusinessSheetNavAction? onOpenFullCard;
  final BusinessSheetNavAction? onOpenRoute;
  final BusinessSheetNavAction? onOpenReviews;
  final BusinessSheetNavAction? onSecurity;
  final VoidCallback? onReport;

  const _BusinessInfoContent({
    required this.business,
    required this.presenceLabel,
    required this.online,
    this.onOpenFullCard,
    this.onOpenRoute,
    this.onOpenReviews,
    this.onSecurity,
    this.onReport,
  });

  @override
  State<_BusinessInfoContent> createState() => _BusinessInfoContentState();
}

class _BusinessInfoContentState extends State<_BusinessInfoContent> {
  bool _descriptionExpanded = false;

  String get _initials {
    final words = widget.business.name.ru
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) {
      final word = words.first;
      return word.substring(0, word.length.clamp(1, 2)).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  bool get _hasCoordinates =>
      widget.business.latitude.abs() > 0.0001 &&
      widget.business.longitude.abs() > 0.0001;

  String get _primaryAddress {
    final translated = widget.business.translatedAddress.trim();
    if (translated.isNotEmpty) return translated;
    return [
      widget.business.district.trim(),
      widget.business.city.trim(),
    ].where((part) => part.isNotEmpty).join(', ');
  }

  void _runKeepSheet(BusinessSheetNavAction? action) {
    if (action == null) return;
    // Keep the about-business sheet under nested routes / sheets so
    // closing them returns here.
    action(context);
  }

  Future<void> _runAfterDismiss(VoidCallback? action) async {
    if (action == null) return;
    final host = context.findAncestorStateOfType<_ChatBottomSheetHostState>();
    await host?.dismiss();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    action();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final s = AppStrings.of(context);
    final business = widget.business;
    final cardColor = t.isDark ? const Color(0xFF1C1C22) : AppColors.white;
    final chineseAddress = business.chineseAddress.trim();
    final primaryAddress = _primaryAddress;
    final description = business.description.ru.trim();
    final reviewsAction = widget.onOpenReviews ?? widget.onOpenFullCard;
    final status = business.openNow
        ? s.chatBusinessOpenNow
        : s.chatBusinessClosed;
    final response = widget.online
        ? s.chatBusinessResponds
        : s.chatBusinessOffline;

    return ListView(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        20,
        2,
        20,
        20 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      children: [
        Center(child: ConversationAvatar(initials: _initials, size: 88)),
        const SizedBox(height: 14),
        Text(
          business.name.ru,
          textAlign: TextAlign.center,
          style: t.text.screenTitle.copyWith(fontSize: 25),
        ),
        if (business.name.zhHans.trim().isNotEmpty &&
            business.name.zhHans.trim() != business.name.ru.trim()) ...[
          const SizedBox(height: 4),
          Text(
            business.name.zhHans,
            textAlign: TextAlign.center,
            style: t.text.title.copyWith(
              color: t.textSecondary,
              fontSize: 17,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          '●  $status · $response',
          textAlign: TextAlign.center,
          style: t.text.caption.copyWith(
            color: business.openNow ? t.success : t.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: t.border.withValues(alpha: 0.72)),
          ),
          child: Column(
            children: [
              _InfoRow(
                icon: HugeIcons.strokeRoundedCoffee01,
                title: s.chatBusinessCategory,
                value: business.category,
              ),
              _SheetDivider(color: t.border),
              _InfoRow(
                icon: HugeIcons.strokeRoundedClock01,
                title: s.chatBusinessHours,
                value: status,
                valueColor: business.openNow ? t.success : t.textSecondary,
              ),
              _SheetDivider(color: t.border),
              _InfoRow(
                icon: HugeIcons.strokeRoundedStar,
                title: s.chatBusinessRating,
                value:
                    '${business.rating.toStringAsFixed(1)} · ${s.chatBusinessReviews(business.reviewCount)}',
                onTap: reviewsAction == null
                    ? null
                    : () => _runKeepSheet(reviewsAction),
              ),
              if (primaryAddress.isNotEmpty || chineseAddress.isNotEmpty) ...[
                _SheetDivider(color: t.border),
                _InfoRow(
                  icon: HugeIcons.strokeRoundedLocation01,
                  title: s.chatBusinessAddress,
                  value: primaryAddress,
                  secondary:
                      chineseAddress.isNotEmpty &&
                          chineseAddress != primaryAddress
                      ? chineseAddress
                      : null,
                  onTap: _hasCoordinates && widget.onOpenRoute != null
                      ? () => _runKeepSheet(widget.onOpenRoute)
                      : null,
                  onLongPress: () {
                    final address = [
                      primaryAddress,
                      chineseAddress,
                    ].where((part) => part.isNotEmpty).toSet().join('\n');
                    Clipboard.setData(ClipboardData(text: address));
                    HapticFeedback.selectionClick();
                  },
                ),
              ],
            ],
          ),
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            description,
            maxLines: _descriptionExpanded ? null : 3,
            overflow: _descriptionExpanded
                ? TextOverflow.visible
                : TextOverflow.ellipsis,
            style: t.text.body.copyWith(color: t.textSecondary),
          ),
          if (description.length > 120)
            Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(
                  () => _descriptionExpanded = !_descriptionExpanded,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _descriptionExpanded
                        ? s.chatBusinessLess
                        : s.chatBusinessMore,
                    style: t.text.label.copyWith(
                      color: t.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
        if ((_hasCoordinates && widget.onOpenRoute != null) ||
            widget.onOpenFullCard != null) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              if (_hasCoordinates && widget.onOpenRoute != null)
                Expanded(
                  child: _SheetButton(
                    label: s.chatBusinessRoute,
                    icon: HugeIcons.strokeRoundedLocation01,
                    onTap: () => _runKeepSheet(widget.onOpenRoute),
                    secondary: widget.onOpenFullCard != null,
                  ),
                ),
              if (_hasCoordinates &&
                  widget.onOpenRoute != null &&
                  widget.onOpenFullCard != null)
                const SizedBox(width: 10),
              if (widget.onOpenFullCard != null)
                Expanded(
                  child: _SheetButton(
                    label: s.chatBusinessOpenCard,
                    icon: HugeIcons.strokeRoundedArrowRight01,
                    onTap: () => _runKeepSheet(widget.onOpenFullCard),
                  ),
                ),
            ],
          ),
        ],
        if (widget.onSecurity != null) ...[
          const SizedBox(height: 14),
          _CompactActionRow(
            icon: HugeIcons.strokeRoundedLock,
            label: s.chatMessagesProtected,
            onTap: () => _runKeepSheet(widget.onSecurity),
          ),
        ],
        if (widget.onReport != null) ...[
          const SizedBox(height: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _runAfterDismiss(widget.onReport),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedAlert02,
                    size: 16,
                    color: t.destructive,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    s.chatBusinessReportPlace,
                    style: t.text.label.copyWith(color: t.destructive),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ManualLocationPick {
  final double lat;
  final double lng;
  final String label;

  const ManualLocationPick({
    required this.lat,
    required this.lng,
    required this.label,
  });
}

Future<ManualLocationPick?> showManualLocationPicker(
  BuildContext context, {
  String? hint,
  ManualLocationPick? cachedFix,
}) {
  return showChatBottomSheet<ManualLocationPick>(
    context: context,
    maxHeightFactor: 0.9,
    expandToMax: true,
    builder: (_) => _LocationSheet(hint: hint, initial: cachedFix),
  );
}

Future<ManualLocationPick?> showLocationPickerSheet(
  BuildContext context, {
  ManualLocationPick? initial,
}) {
  return showManualLocationPicker(context, cachedFix: initial);
}

enum _GpsState { locating, ready, servicesOff, denied, deniedForever, failed }

class _LocationSheet extends StatefulWidget {
  final String? hint;
  final ManualLocationPick? initial;

  const _LocationSheet({this.hint, this.initial});

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  final FocusNode _latFocus = FocusNode();
  final FocusNode _lngFocus = FocusNode();
  _GpsState _gpsState = _GpsState.locating;
  Position? _position;
  ManualLocationPick? _selection;
  bool _manualExpanded = false;
  String? _coordError;

  static const _shanghaiPresets = <ManualLocationPick>[
    ManualLocationPick(lat: 31.2337, lng: 121.4737, label: 'Народный парк'),
    ManualLocationPick(lat: 31.2400, lng: 121.4900, label: 'Бунд'),
    ManualLocationPick(lat: 31.2270, lng: 121.4920, label: 'Юйюань'),
  ];
  static const _shenzhenPresets = <ManualLocationPick>[
    ManualLocationPick(lat: 22.5431, lng: 114.0579, label: 'Футянь'),
    ManualLocationPick(lat: 22.5333, lng: 114.1172, label: 'Лоху'),
    ManualLocationPick(lat: 22.5170, lng: 113.9304, label: 'Наньшань'),
  ];

  List<ManualLocationPick> get _presets {
    final city = DiscoveryPreferences.instance.city.toLowerCase();
    return city.contains('шэнь') ||
            city.contains('shenzhen') ||
            city.contains('深圳')
        ? _shenzhenPresets
        : _shanghaiPresets;
  }

  double get _mapLat =>
      _selection?.lat ??
      _position?.latitude ??
      (_presets.isEmpty ? 31.2304 : _presets.first.lat);
  double get _mapLng =>
      _selection?.lng ??
      _position?.longitude ??
      (_presets.isEmpty ? 121.4737 : _presets.first.lng);

  @override
  void initState() {
    super.initState();
    _selection = widget.initial;
    _latController = TextEditingController(
      text: widget.initial?.lat.toStringAsFixed(6) ?? '',
    );
    _lngController = TextEditingController(
      text: widget.initial?.lng.toStringAsFixed(6) ?? '',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _probeGps());
  }

  @override
  void dispose() {
    _latController.dispose();
    _lngController.dispose();
    _latFocus.dispose();
    _lngFocus.dispose();
    super.dispose();
  }

  Future<void> _probeGps() async {
    if (!mounted) return;
    setState(() => _gpsState = _GpsState.locating);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) setState(() => _gpsState = _GpsState.servicesOff);
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        if (mounted) setState(() => _gpsState = _GpsState.denied);
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _gpsState = _GpsState.deniedForever);
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (mounted) {
        setState(() {
          _position = position;
          _gpsState = _GpsState.ready;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _gpsState = _GpsState.failed);
    }
  }

  void _select(ManualLocationPick pick) {
    setState(() {
      _selection = pick;
      _coordError = null;
      _latController.text = pick.lat.toStringAsFixed(6);
      _lngController.text = pick.lng.toStringAsFixed(6);
    });
    HapticFeedback.selectionClick();
  }

  void _applyCoordinates() {
    final lat = double.tryParse(
      _latController.text.trim().replaceAll(',', '.'),
    );
    final lng = double.tryParse(
      _lngController.text.trim().replaceAll(',', '.'),
    );
    if (lat == null ||
        lng == null ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180) {
      setState(
        () => _coordError = AppStrings.of(context).chatLocationInvalidCoords,
      );
      return;
    }
    _select(
      ManualLocationPick(
        lat: lat,
        lng: lng,
        label: widget.hint?.trim().isNotEmpty == true
            ? widget.hint!.trim()
            : '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
      ),
    );
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final t = context.appTheme;
    final host = context.findAncestorStateOfType<_ChatBottomSheetHostState>();

    return ChatSheetChrome(
      stickyFooter: _SheetButton(
        label: s.chatLocationSend,
        onTap: _selection == null ? null : () => host?.dismiss(_selection),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 22),
        children: [
          Text(s.chatLocationTitle, style: t.text.screenTitle),
          const SizedBox(height: 5),
          Text(
            s.chatLocationSubtitle,
            style: t.text.body.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: 18),
          _GpsBanner(
            state: _gpsState,
            position: _position,
            onRetry: _probeGps,
            onUseMine: _position == null
                ? null
                : () => _select(
                    ManualLocationPick(
                      lat: _position!.latitude,
                      lng: _position!.longitude,
                      label: s.chatLocationMyLabel,
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          _CompactActionRow(
            icon: HugeIcons.strokeRoundedLocation01,
            label: s.chatLocationSearchUnsupported,
          ),
          const SizedBox(height: 16),
          LocationMapPicker(
            latitude: _mapLat,
            longitude: _mapLng,
            height: 220,
            onPointChanged: (point) => _select(
              ManualLocationPick(
                lat: point.latitude,
                lng: point.longitude,
                label:
                    '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            s.chatLocationMapHint,
            textAlign: TextAlign.center,
            style: t.text.caption.copyWith(color: t.textMuted),
          ),
          if (_selection != null) ...[
            const SizedBox(height: 14),
            _SelectedLocationCard(selection: _selection!),
          ],
          const SizedBox(height: 20),
          Text(
            s.chatLocationPopular,
            style: t.text.title.copyWith(fontSize: 17),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets
                .map(
                  (preset) => _PresetChip(
                    preset: preset,
                    selected: _selection?.label == preset.label,
                    onTap: () => _select(preset),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 18),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _manualExpanded = !_manualExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedLocation01,
                    size: 19,
                    color: t.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s.chatLocationManual, style: t.text.label),
                  ),
                  AnimatedRotation(
                    turns: _manualExpanded ? 0.25 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: HugeIcon(
                      icon: HugeIcons.strokeRoundedArrowRight01,
                      size: 18,
                      color: t.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_manualExpanded) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _CoordinateField(
                    label: s.chatLocationLat,
                    controller: _latController,
                    focusNode: _latFocus,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CoordinateField(
                    label: s.chatLocationLng,
                    controller: _lngController,
                    focusNode: _lngFocus,
                  ),
                ),
              ],
            ),
            if (_coordError != null) ...[
              const SizedBox(height: 7),
              Text(
                _coordError!,
                style: t.text.caption.copyWith(color: t.destructive),
              ),
            ],
            const SizedBox(height: 10),
            _SheetButton(
              label: s.chatLocationApplyCoords,
              onTap: _applyCoordinates,
              secondary: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _GpsBanner extends StatelessWidget {
  final _GpsState state;
  final Position? position;
  final VoidCallback onRetry;
  final VoidCallback? onUseMine;

  const _GpsBanner({
    required this.state,
    required this.position,
    required this.onRetry,
    required this.onUseMine,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final t = context.appTheme;
    final isReady = state == _GpsState.ready;
    final text = switch (state) {
      _GpsState.locating => s.chatLocationLocating,
      _GpsState.ready => s.chatLocationCurrent,
      _GpsState.servicesOff => s.chatLocationServicesOff,
      _GpsState.denied => s.chatLocationDenied,
      _GpsState.deniedForever => s.chatLocationDeniedForever,
      _GpsState.failed => s.chatLocationGpsFailed,
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isReady
            ? t.successMuted
            : (t.isDark ? const Color(0xFF1C1C22) : AppColors.white),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isReady
              ? t.success.withValues(alpha: 0.28)
              : t.border.withValues(alpha: 0.75),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (state == _GpsState.locating)
                const CupertinoActivityIndicator(radius: 9)
              else
                HugeIcon(
                  icon: HugeIcons.strokeRoundedLocation01,
                  size: 20,
                  color: isReady ? t.success : t.textSecondary,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: t.text.body.copyWith(
                    color: isReady ? t.textPrimary : t.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (isReady && position != null) ...[
            const SizedBox(height: 10),
            _SheetButton(
              label: s.chatLocationUseMine,
              onTap: onUseMine,
              secondary: true,
            ),
          ] else if (state != _GpsState.locating) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SheetButton(
                    label: s.chatLocationRetry,
                    onTap: onRetry,
                    secondary: true,
                  ),
                ),
                if (state == _GpsState.servicesOff ||
                    state == _GpsState.deniedForever) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SheetButton(
                      label: s.chatLocationOpenSettings,
                      onTap: () {
                        if (state == _GpsState.servicesOff) {
                          Geolocator.openLocationSettings();
                        } else {
                          Geolocator.openAppSettings();
                        }
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final dynamic icon;
  final String title;
  final String value;
  final String? secondary;
  final Color? valueColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _InfoRow({
    required this.icon,
    required this.title,
    required this.value,
    this.secondary,
    this.valueColor,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HugeIcon(icon: icon, size: 20, color: t.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.text.caption.copyWith(color: t.textMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: t.text.body.copyWith(
                      color: valueColor ?? t.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (secondary != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      secondary!,
                      style: t.text.caption.copyWith(color: t.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowRight01,
                  size: 17,
                  color: t.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SheetDivider extends StatelessWidget {
  final Color color;
  const _SheetDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.only(left: 46),
      color: color.withValues(alpha: 0.65),
    );
  }
}

class _SheetButton extends StatelessWidget {
  final String label;
  final dynamic icon;
  final VoidCallback? onTap;
  final bool secondary;

  const _SheetButton({
    required this.label,
    this.icon,
    required this.onTap,
    this.secondary = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final enabled = onTap != null;
    final background = secondary
        ? (t.isDark ? const Color(0xFF25252C) : AppColors.white)
        : t.primary;
    final foreground = secondary
        ? t.textPrimary
        : (t.isDark ? AppColors.black : AppColors.white);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.42,
        duration: const Duration(milliseconds: 150),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(15),
            border: secondary ? Border.all(color: t.border) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                HugeIcon(icon: icon, size: 18, color: foreground),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.text.label.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactActionRow extends StatelessWidget {
  final dynamic icon;
  final String label;
  final VoidCallback? onTap;

  const _CompactActionRow({
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: t.isDark ? const Color(0xFF1C1C22) : AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border.withValues(alpha: 0.72)),
        ),
        child: Row(
          children: [
            HugeIcon(icon: icon, size: 18, color: t.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: t.text.caption.copyWith(color: t.textSecondary),
              ),
            ),
            if (onTap != null)
              HugeIcon(
                icon: HugeIcons.strokeRoundedArrowRight01,
                size: 16,
                color: t.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}

class _SelectedLocationCard extends StatelessWidget {
  final ManualLocationPick selection;
  const _SelectedLocationCard({required this.selection});

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.accent.withValues(alpha: t.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: t.accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          HugeIcon(
            icon: HugeIcons.strokeRoundedLocation01,
            size: 20,
            color: t.accent,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.chatLocationSelected, style: t.text.caption),
                const SizedBox(height: 2),
                Text(
                  selection.label,
                  style: t.text.label.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${selection.lat.toStringAsFixed(5)}, ${selection.lng.toStringAsFixed(5)}',
                  style: t.text.caption.copyWith(color: t.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final ManualLocationPick preset;
  final bool selected;
  final VoidCallback onTap;

  const _PresetChip({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? t.accent.withValues(alpha: 0.14)
              : (t.isDark ? const Color(0xFF1C1C22) : AppColors.white),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? t.accent.withValues(alpha: 0.35) : t.border,
          ),
        ),
        child: Text(
          preset.label,
          style: t.text.label.copyWith(
            color: selected ? t.accent : t.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _CoordinateField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;

  const _CoordinateField({
    required this.label,
    required this.controller,
    required this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
      decoration: BoxDecoration(
        color: t.isDark ? const Color(0xFF1C1C22) : AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.text.caption.copyWith(color: t.textMuted)),
          CupertinoTextField.borderless(
            controller: controller,
            focusNode: focusNode,
            padding: const EdgeInsets.only(top: 3),
            style: t.text.body.copyWith(fontWeight: FontWeight.w600),
            cursorColor: t.accent,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
          ),
        ],
      ),
    );
  }
}
