part of 'discovery_screens.dart';

class BusinessMapScreen extends StatefulWidget {
  final Business business;

  const BusinessMapScreen({super.key, required this.business});

  @override
  State<BusinessMapScreen> createState() => _BusinessMapScreenState();
}

class _BusinessMapScreenState extends State<BusinessMapScreen> {
  final AmapMapController _mapController = AmapMapController();
  late final Future<void> _configFuture;
  bool _buildingRoute = false;
  bool _locationReady = false;
  bool _locationFailed = false;
  bool _selectingManualOrigin = false;
  bool _manualOrigin = false;
  _MapRouteMode _routeMode = _MapRouteMode.transit;

  Business get business => widget.business;

  @override
  void initState() {
    super.initState();
    _configFuture = AmapConfiguration.ensureLoaded().then((_) {
      if (AmapConfiguration.isConfigured) {
        UserLocation.instance.locate(switchCity: false);
      }
    });
  }

  void _handleMapStatus(String status) {
    if (!mounted) return;
    setState(() => _buildingRoute = status == 'loading');
    switch (status) {
      case 'location_ready':
        setState(() {
          _locationReady = true;
          _locationFailed = false;
        });
      case 'manual_origin_ready':
        setState(() {
          _locationReady = true;
          _locationFailed = false;
          _selectingManualOrigin = false;
          _manualOrigin = true;
        });
      case 'select_manual_origin':
        setState(() => _selectingManualOrigin = true);
      case 'manual_origin_cancelled':
        setState(() => _selectingManualOrigin = false);
      case 'route_ready':
      case 'location_error':
        setState(() => _locationFailed = true);
      case 'location_required':
      case 'route_error':
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return FutureBuilder<void>(
      future: _configFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ColoredBox(
            color: theme.background,
            child: Stack(
              children: [
                const Center(child: CustomLoader()),
                SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _MapTopBar(
                        title: business.name.ru,
                        onBack: () => Navigator.pop(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        if (AmapConfiguration.isConfigured) {
          return ColoredBox(
            color: theme.background,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AmapMapView(
                    businesses: [business],
                    onBusinessSelected: (_) {},
                    controller: _mapController,
                    onStatusChanged: _handleMapStatus,
                    onBack: () => Navigator.pop(context),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _MapTopBar(
                        title: business.name.ru,
                        onBack: () => Navigator.pop(context),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _selectingManualOrigin
                          ? _ManualOriginPrompt(
                              onCancel: _mapController.cancelManualOrigin,
                            )
                          : _MapPlaceCard(
                              business: business,
                              routeMode: _routeMode,
                              onRouteModeChanged: (mode) =>
                                  setState(() => _routeMode = mode),
                              routeLabel: _buildingRoute
                                  ? 'Строим маршрут…'
                                  : !_locationReady
                                  ? 'Ждём геопозицию'
                                  : 'Построить маршрут',
                              routeEnabled: _locationReady && !_buildingRoute,
                              locationFailed:
                                  _locationFailed && !_locationReady,
                              manualOrigin: _manualOrigin,
                              onManualOrigin:
                                  _mapController.enableManualOrigin,
                              onRoute: () {
                                setState(() => _buildingRoute = true);
                                _mapController.buildRoute(_routeMode.apiValue);
                              },
                            ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return ColoredBox(
          color: theme.background,
          child: Stack(
            children: [
              SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: _MapGlassPanel(
                      radius: 28,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedMapsLocation01,
                              color: theme.accent,
                              size: 32,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Карта временно недоступна',
                              style: theme.text.title,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Не удалось загрузить настройки карты. '
                              'Попробуйте позже.',
                              style: theme.text.body,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: _MapTopBar(
                      title: business.name.ru,
                      onBack: () => Navigator.pop(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _MapRouteMode {
  transit('Транспорт', HugeIcons.strokeRoundedMetro, 'transit'),
  walking('Пешком', HugeIcons.strokeRoundedWorkoutRun, 'walking'),
  taxi('Такси', HugeIcons.strokeRoundedTaxi, 'taxi');

  final String label;
  final List<List<dynamic>> icon;
  final String apiValue;

  const _MapRouteMode(this.label, this.icon, this.apiValue);
}

class _MapTopBar extends StatelessWidget {
  final String title;
  final VoidCallback onBack;

  const _MapTopBar({required this.title, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return _MapGlassPanel(
      radius: 28,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 7, 16, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBack,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowLeft01,
                  size: 25,
                ),
              ),
            ),
            const SizedBox(width: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 250),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Карта',
                    style: context.appTheme.text.caption.copyWith(
                      color: context.appTheme.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTheme.text.title.copyWith(
                      color: const Color(0xFF101717),
                      fontWeight: FontWeight.w800,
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

class _MapPlaceCard extends StatelessWidget {
  final Business business;
  final _MapRouteMode routeMode;
  final ValueChanged<_MapRouteMode> onRouteModeChanged;
  final String routeLabel;
  final bool routeEnabled;
  final bool locationFailed;
  final bool manualOrigin;
  final VoidCallback onManualOrigin;
  final VoidCallback onRoute;

  const _MapPlaceCard({
    required this.business,
    required this.routeMode,
    required this.onRouteModeChanged,
    required this.routeLabel,
    required this.routeEnabled,
    required this.locationFailed,
    required this.manualOrigin,
    required this.onManualOrigin,
    required this.onRoute,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return _MapGlassPanel(
      radius: 30,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: Color(0xFF147F77),
                    shape: BoxShape.circle,
                  ),
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedPinLocation01,
                    color: Color(0xFFFFFFFF),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        business.name.ru,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.text.title.copyWith(
                          color: const Color(0xFF101717),
                        ),
                      ),
                      Text(
                        business.chineseAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.text.caption.copyWith(
                          color: const Color(0xFF526666),
                        ),
                      ),
                      if (business.metro.trim().isNotEmpty)
                        Text(
                          business.metro.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.text.caption.copyWith(
                            color: const Color(0xFF147F77),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onManualOrigin,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: locationFailed
                      ? const Color(0xFFFFF2DB)
                      : const Color(0xBFFFFFFF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: locationFailed
                        ? const Color(0xFFE7B65B)
                        : const Color(0xFFFFFFFF),
                  ),
                ),
                child: Row(
                  children: [
                    HugeIcon(
                      icon: manualOrigin
                          ? HugeIcons.strokeRoundedGps01
                          : locationFailed
                          ? HugeIcons.strokeRoundedGpsOff01
                          : HugeIcons.strokeRoundedGps01,
                      color: locationFailed
                          ? const Color(0xFF9A6515)
                          : const Color(0xFF147F77),
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Откуда',
                            style: theme.text.caption.copyWith(
                              fontSize: 10,
                              color: const Color(0xFF647573),
                            ),
                          ),
                          Text(
                            manualOrigin
                                ? 'Точка выбрана на карте'
                                : locationFailed
                                ? 'Геопозиция недоступна'
                                : 'Моя геопозиция',
                            style: theme.text.label.copyWith(
                              color: const Color(0xFF172321),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Изменить',
                      style: theme.text.caption.copyWith(
                        color: const Color(0xFF147F77),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: _MapRouteMode.values.map((mode) {
                final selected = routeMode == mode;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: mode == _MapRouteMode.taxi ? 0 : 6,
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onRouteModeChanged(mode),
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF147F77)
                              : const Color(0xFFE8F3F1),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HugeIcon(
                              icon: mode.icon,
                              size: 18,
                              color: selected
                                  ? const Color(0xFFFFFFFF)
                                  : const Color(0xFF253D3A),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              mode.label,
                              maxLines: 1,
                              style: theme.text.caption.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? const Color(0xFFFFFFFF)
                                    : const Color(0xFF253D3A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: routeEnabled ? onRoute : null,
              child: AnimatedOpacity(
                duration: AppMotion.fast,
                opacity: routeEnabled ? 1 : .55,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F3F1),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFFFFFFF)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedRoute01,
                        color: Color(0xFF101717),
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        routeLabel,
                        style: theme.text.button.copyWith(
                          color: const Color(0xFF101717),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualOriginPrompt extends StatelessWidget {
  final VoidCallback onCancel;

  const _ManualOriginPrompt({required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return _MapGlassPanel(
      radius: 26,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: Color(0xFF147F77),
                shape: BoxShape.circle,
              ),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedLocationAdd01,
                color: Color(0xFFFFFFFF),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Выберите точку старта',
                    style: theme.text.title.copyWith(
                      color: const Color(0xFF101717),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Нажмите на нужное место на карте',
                    style: theme.text.caption.copyWith(
                      color: const Color(0xFF526666),
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onCancel,
              child: SizedBox(
                width: 44,
                height: 44,
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedCancel01,
                  color: theme.textSecondary,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapGlassPanel extends StatelessWidget {
  final Widget child;
  final double radius;

  const _MapGlassPanel({required this.child, required this.radius});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2B102C2A),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xE8FFFFFF), Color(0xC9EDF9F7)],
              ),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: const Color(0xEFFFFFFF), width: 1.2),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
