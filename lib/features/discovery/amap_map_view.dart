import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../core/config/app_environment.dart';
import '../../data/discovery/business.dart';
import '../../data/platform/platform_api.dart';

/// AMap JS WebView keys. Production loads them from `GET /map/config` on the
/// API (ECS env). Debug / `dev_preview` may fall back to dart-define / `.env`.
class AmapConfiguration {
  AmapConfiguration._();

  static const _webKeyDefine = String.fromEnvironment('AMAP_WEB_KEY');
  static const _securityCodeDefine = String.fromEnvironment(
    'AMAP_SECURITY_CODE',
  );

  static String _webKey = '';
  static String _securityCode = '';
  static bool _loaded = false;
  static bool _loading = false;
  static Object? _error;
  static Future<void>? _inFlight;

  static String get webKey => _webKey;
  static String get securityCode => _securityCode;
  static bool get isConfigured =>
      _webKey.isNotEmpty && _securityCode.isNotEmpty;
  static bool get isLoading => _loading;
  static Object? get error => _error;
  static bool get isLoaded => _loaded;

  /// Fetch (or reuse) map config from the API. Safe to call repeatedly.
  static Future<void> ensureLoaded({bool force = false}) {
    if (!force && _loaded) return Future<void>.value();
    if (!force && _inFlight != null) return _inFlight!;
    return _inFlight = _load().whenComplete(() {
      _inFlight = null;
    });
  }

  static Future<void> _load() async {
    _loading = true;
    _error = null;
    try {
      final raw = await PlatformApi().getPublic('/map/config');
      final map = raw is Map ? Map<String, dynamic>.from(raw) : null;
      final enabled = map?['enabled'] == true;
      final apiWebKey = (map?['webKey'] ?? '').toString().trim();
      final apiSecurity = (map?['securityCode'] ?? '').toString().trim();

      if (enabled && apiWebKey.isNotEmpty && apiSecurity.isNotEmpty) {
        _webKey = apiWebKey;
        _securityCode = apiSecurity;
      } else if (_allowLocalFallback) {
        _applyLocalFallback();
      } else {
        _webKey = '';
        _securityCode = '';
      }
      _loaded = true;
    } catch (e) {
      _error = e;
      if (_allowLocalFallback) {
        _applyLocalFallback();
        _loaded = true;
      } else {
        _webKey = '';
        _securityCode = '';
        _loaded = true;
      }
    } finally {
      _loading = false;
    }
  }

  static bool get _allowLocalFallback =>
      !kReleaseMode || AppEnvironmentConfig.allowsMockData;

  static void _applyLocalFallback() {
    final definedKey = _webKeyDefine.trim();
    final definedCode = _securityCodeDefine.trim();
    final envKey = dotenv.isInitialized
        ? (dotenv.env['AMAP_WEB_KEY'] ?? '').trim()
        : '';
    final envCode = dotenv.isInitialized
        ? (dotenv.env['AMAP_SECURITY_CODE'] ?? '').trim()
        : '';
    _webKey = definedKey.isNotEmpty ? definedKey : envKey;
    _securityCode = definedCode.isNotEmpty ? definedCode : envCode;
  }

  /// Test / preview helper.
  @visibleForTesting
  static void resetForTest() {
    _webKey = '';
    _securityCode = '';
    _loaded = false;
    _loading = false;
    _error = null;
    _inFlight = null;
  }
}

class AmapMapController {
  WebViewController? _webViewController;

  Future<void> buildRoute(String mode) async {
    await _webViewController?.runJavaScript(
      'window.buildRoute(${jsonEncode(mode)});',
    );
  }

  Future<void> enableManualOrigin() async {
    await _webViewController?.runJavaScript('window.enableManualOrigin();');
  }

  Future<void> cancelManualOrigin() async {
    await _webViewController?.runJavaScript('window.cancelManualOrigin();');
  }
}

class AmapMapView extends StatefulWidget {
  final List<Business> businesses;
  final ValueChanged<String> onBusinessSelected;
  final AmapMapController? controller;
  final ValueChanged<String>? onStatusChanged;
  final VoidCallback? onBack;

  const AmapMapView({
    super.key,
    required this.businesses,
    required this.onBusinessSelected,
    this.controller,
    this.onStatusChanged,
    this.onBack,
  });

  @override
  State<AmapMapView> createState() => _AmapMapViewState();
}

class _AmapMapViewState extends State<AmapMapView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = _createController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..addJavaScriptChannel(
        'AtenoMap',
        onMessageReceived: (message) =>
            widget.onBusinessSelected(message.message),
      )
      ..addJavaScriptChannel(
        'AtenoMapStatus',
        onMessageReceived: (message) =>
            widget.onStatusChanged?.call(message.message),
      )
      ..addJavaScriptChannel(
        'AtenoMapNavigation',
        onMessageReceived: (_) => widget.onBack?.call(),
      )
      // baseUrl gives AMap a stable origin/referrer inside WebView HTML.
      ..loadHtmlString(
        _mapHtml(),
        baseUrl: 'https://webapi.amap.com/',
      );
    _configurePlatformGeolocation(_controller);
    widget.controller?._webViewController = _controller;
  }

  WebViewController _createController() {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      WebViewPlatform.instance ??= WebKitWebViewPlatform();
      return WebViewController.fromPlatformCreationParams(
        WebKitWebViewControllerCreationParams(
          allowsInlineMediaPlayback: true,
          mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      WebViewPlatform.instance ??= AndroidWebViewPlatform();
      return WebViewController.fromPlatformCreationParams(
        AndroidWebViewControllerCreationParams(),
      );
    }
    return WebViewController();
  }

  Future<void> _configurePlatformGeolocation(WebViewController controller) async {
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      await platform.setGeolocationPermissionsPromptCallbacks(
        onShowPrompt: (_) async => const GeolocationPermissionsResponse(
          allow: true,
          retain: true,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);

  String _mapHtml() {
    final places = widget.businesses
        .map(
          (business) => {
            'id': business.id,
            'name': business.name.ru,
            'nameZh': business.name.zhHans,
            'address': business.chineseAddress,
            'metro': business.metro.trim(),
            'city': switch (business.city) {
              'Пекин' => '北京市',
              'Гуанчжоу' => '广州市',
              'Шэньчжэнь' => '深圳市',
              'Чэнду' => '成都市',
              'Ханчжоу' => '杭州市',
              'Санья' => '三亚市',
              'Харбин' => '哈尔滨市',
              _ => '上海市',
            },
            'lng': business.longitude,
            'lat': business.latitude,
          },
        )
        .toList();
    final placesJson = jsonEncode(places).replaceAll('</', r'<\/');
    final securityCode = jsonEncode(AmapConfiguration.securityCode);

    return '''
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="initial-scale=1, maximum-scale=1, user-scalable=no">
  <style>
    html, body, #map { width:100%; height:100%; margin:0; background:#eef2f3; overflow:hidden; }
    #map { opacity:0; transform:scale(1.012); transition:opacity .42s ease,transform .55s cubic-bezier(.2,.8,.2,1); }
    body.loaded #map { opacity:1; transform:scale(1); }
    * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
    body { font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif; color:#102321; }
    .marker {
      width: 34px; height: 34px; border-radius: 17px 17px 17px 5px;
      transform: rotate(-45deg); background: #0f766e; border: 3px solid white;
      box-shadow: 0 5px 14px rgba(0,0,0,.25);
    }
    .marker::after {
      content:""; width:10px; height:10px; border-radius:50%; background:white;
      position:absolute; left:9px; top:9px;
    }
    .manual-marker {
      position:relative; width:44px; height:44px; border-radius:50% 50% 50% 10px;
      transform:rotate(-45deg); background:#ff5a67; border:4px solid white;
      box-shadow:0 8px 22px rgba(139,21,35,.4); z-index:20;
    }
    .manual-marker::before {
      content:""; position:absolute; inset:-10px; border:3px solid rgba(255,90,103,.35);
      border-radius:50%; animation:manualPulse 1.7s ease-out infinite;
    }
    .manual-marker::after {
      content:""; position:absolute; width:12px; height:12px; left:12px; top:12px;
      border-radius:50%; background:white;
    }
    @keyframes manualPulse {
      0% { transform:scale(.72); opacity:1; }
      100% { transform:scale(1.45); opacity:0; }
    }
    .amap-logo, .amap-copyright { opacity:.72; }
    .glass {
      position:fixed; z-index:1000;
      background:linear-gradient(135deg,rgba(255,255,255,.76),rgba(230,248,245,.58));
      -webkit-backdrop-filter:blur(22px) saturate(1.35);
      backdrop-filter:blur(22px) saturate(1.35);
      border:1px solid rgba(255,255,255,.9);
      box-shadow:0 12px 34px rgba(17,58,54,.18), inset 0 1px rgba(255,255,255,.9);
    }
    .map-chrome { opacity:0; transform:translateY(7px); transition:opacity .32s ease .15s,transform .42s cubic-bezier(.2,.8,.2,1) .15s; }
    body.loaded .map-chrome { opacity:1; transform:translateY(0); }
    .map-loader {
      position:fixed; inset:0; z-index:2000; display:grid; place-items:center;
      background:linear-gradient(145deg,#edf7f5,#f8fbfa);
      transition:opacity .32s ease,visibility .32s ease;
    }
    body.loaded .map-loader { opacity:0; visibility:hidden; pointer-events:none; }
    .loader-pill {
      padding:15px 20px; border-radius:28px; display:flex; align-items:center; gap:12px;
      background:rgba(255,255,255,.68); -webkit-backdrop-filter:blur(18px);
      border:1px solid rgba(255,255,255,.92); box-shadow:0 12px 30px rgba(18,75,68,.14);
      color:#173633; font-size:14px; font-weight:750;
    }
    .spinner {
      width:21px; height:21px; border-radius:50%; border:2px solid rgba(19,135,126,.2);
      border-top-color:#13877e; animation:spin .75s linear infinite;
    }
    @keyframes spin { to { transform:rotate(360deg); } }
    .topbar {
      top:max(58px,env(safe-area-inset-top)); left:14px; right:72px;
      height:62px; border-radius:31px; display:flex; align-items:center; padding:7px 16px 7px 8px;
    }
    .back {
      width:48px; height:48px; border:0; border-radius:24px; background:rgba(255,255,255,.38);
      font-size:28px; line-height:48px; color:#102321;
    }
    .topcopy { min-width:0; margin-left:10px; }
    .eyebrow { color:#087f76; font-size:12px; font-weight:750; }
    .title { font-size:18px; font-weight:800; white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
    .planner {
      left:14px; right:14px; bottom:max(14px,env(safe-area-inset-bottom));
      border-radius:34px; padding:16px;
    }
    .destination { display:flex; align-items:center; gap:11px; margin-bottom:11px; }
    .pin { width:40px; height:40px; border-radius:20px; background:#13877e; color:white;
      display:grid; place-items:center; font-size:21px; flex:none; }
    .destination-copy { min-width:0; }
    .destination-name { font-size:17px; font-weight:800; white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
    .destination-address { font-size:12px; color:#526b68; white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
    .destination-metro { display:none; margin-top:2px; font-size:11px; color:#147f77; white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
    .destination-metro.visible { display:block; }
    .origin {
      width:100%; border:1px solid rgba(255,255,255,.9); background:rgba(255,255,255,.42);
      border-radius:22px; padding:11px 13px; display:flex; align-items:center; text-align:left; color:#102321;
    }
    .origin-icon { color:#13877e; font-size:19px; margin-right:10px; }
    .origin-copy { flex:1; }
    .origin-label { font-size:10px; color:#657a77; }
    .origin-value { font-size:13px; font-weight:700; }
    .change { color:#087f76; font-size:12px; font-weight:750; }
    .modes { display:flex; gap:8px; margin-top:11px; }
    .mode {
      flex:1; height:52px; border-radius:26px; border:1px solid rgba(255,255,255,.9);
      background:rgba(255,255,255,.38); color:#28423f; font-size:11px; font-weight:750;
      display:flex; align-items:center; justify-content:center; gap:6px;
    }
    .mode svg { width:19px; height:19px; fill:none; stroke:currentColor; stroke-width:1.9; stroke-linecap:round; stroke-linejoin:round; }
    .mode.active { background:rgba(19,135,126,.88); color:white; box-shadow:inset 0 1px rgba(255,255,255,.35); }
    .route {
      width:100%; height:52px; margin-top:11px; border:1px solid rgba(255,255,255,.9);
      border-radius:26px; background:linear-gradient(135deg,rgba(20,138,129,.95),rgba(44,168,198,.9));
      color:white; font-size:15px; font-weight:800; box-shadow:0 8px 20px rgba(16,112,105,.22);
    }
    .route:disabled { opacity:.5; }
    .manual {
      left:14px; right:14px; bottom:max(14px,env(safe-area-inset-bottom)); border-radius:30px;
      padding:13px 14px; display:none; align-items:center; gap:12px;
    }
    .manual.visible { display:flex; }
    .manual-copy { flex:1; }
    .manual-title { font-size:16px; font-weight:800; }
    .manual-subtitle { font-size:12px; color:#526b68; margin-top:2px; }
    .cancel { width:44px; height:44px; border:0; border-radius:22px; background:rgba(255,255,255,.42); font-size:22px; }
    .zoom {
      top:145px; right:14px; width:54px; border-radius:27px; overflow:hidden;
      display:flex; flex-direction:column; padding:3px;
    }
    .zoom button {
      width:48px; height:48px; border:0; border-radius:24px;
      background:rgba(255,255,255,.24); color:#173633; font-size:28px;
      font-weight:350; line-height:48px;
    }
    .zoom-separator { height:1px; margin:0 10px; background:rgba(56,94,89,.16); }
    button { font-family:inherit; cursor:pointer; }
    .toast {
      top:130px; left:50%; transform:translate(-50%,-8px); max-width:calc(100% - 110px);
      border-radius:22px; padding:11px 16px; font-size:13px; font-weight:750;
      text-align:center; opacity:0; pointer-events:none; transition:.22s ease;
    }
    .toast.visible { opacity:1; transform:translate(-50%,0); }
    .route-sheet {
      left:14px; right:14px; bottom:max(14px,env(safe-area-inset-bottom));
      max-height:58vh; border-radius:32px; padding:0; overflow:hidden; display:none;
    }
    .route-sheet.visible { display:block; }
    .route-sheet-header {
      display:flex; align-items:center; padding:15px 15px 12px 17px;
      border-bottom:1px solid rgba(63,102,96,.12);
    }
    .route-sheet-title { flex:1; font-size:17px; font-weight:850; }
    .route-sheet-close {
      width:40px; height:40px; border:0; border-radius:20px;
      background:rgba(255,255,255,.42); color:#173633; font-size:21px;
    }
    #routeDetails {
      max-height:calc(58vh - 68px); overflow-y:auto; -webkit-overflow-scrolling:touch;
      padding:0 14px 16px; background:transparent;
    }
    #routeDetails .amap-lib-transfer,
    #routeDetails .amap-lib-walking,
    #routeDetails .amap-lib-driving { background:transparent!important; border:0!important; }
    #routeDetails .amap-lib-transfer .planTitle,
    #routeDetails .amap-lib-driving .planTitle,
    #routeDetails .amap-lib-walking .planTitle {
      border-radius:18px!important; margin-top:8px!important; border:0!important;
      background:rgba(255,255,255,.46)!important;
    }
    #routeDetails * { font-family:inherit!important; }
  </style>
  <script>
    window._AMapSecurityConfig = { securityJsCode: $securityCode };
  </script>
  <script src="https://webapi.amap.com/maps?v=2.0&key=${AmapConfiguration.webKey}"></script>
</head>
<body>
  <div id="map"></div>
  <div class="map-loader"><div class="loader-pill"><div class="spinner"></div><span>Загружаем карту</span></div></div>
  <div class="glass topbar map-chrome">
    <button class="back" onclick="AtenoMapNavigation.postMessage('back')">‹</button>
    <div class="topcopy"><div class="eyebrow">Карта</div><div class="title" id="topTitle"></div></div>
  </div>
  <div class="glass planner map-chrome" id="planner">
    <div class="destination">
      <div class="pin">⌖</div>
      <div class="destination-copy">
        <div class="destination-name" id="placeName"></div>
        <div class="destination-address" id="placeAddress"></div>
        <div class="destination-metro" id="placeMetro"></div>
      </div>
    </div>
    <button class="origin" onclick="enableManualOrigin()">
      <span class="origin-icon">◎</span>
      <span class="origin-copy"><span class="origin-label">ОТКУДА</span><br><span class="origin-value" id="originValue">Определяем геопозицию…</span></span>
      <span class="change">Изменить</span>
    </button>
    <div class="modes">
      <button class="mode active" data-mode="transit">
        <svg viewBox="0 0 24 24"><rect x="5" y="3" width="14" height="15" rx="4"/><path d="M8 7h8M8 18l-2 3M16 18l2 3M8.5 14h.01M15.5 14h.01"/></svg>
        <span>Транспорт</span>
      </button>
      <button class="mode" data-mode="walking">
        <svg viewBox="0 0 24 24"><circle cx="13" cy="4" r="2"/><path d="M10 21l2-7-3-3 2-4 4 3 3 1M12 14l4 3 1 4M9 11l-4 3"/></svg>
        <span>Пешком</span>
      </button>
      <button class="mode" data-mode="taxi">
        <svg viewBox="0 0 24 24"><path d="M5 17h14l-1-7a3 3 0 0 0-3-2H9a3 3 0 0 0-3 2l-1 7Z"/><path d="M8 8l1-3h6l1 3M4 13h16M7 17v3M17 17v3"/></svg>
        <span>Такси</span>
      </button>
    </div>
    <button class="route" id="routeButton" disabled>Построить маршрут</button>
  </div>
  <div class="glass manual" id="manualPrompt">
    <div class="pin">+</div>
    <div class="manual-copy"><div class="manual-title">Выберите точку старта</div><div class="manual-subtitle">Коснитесь нужного места на карте</div></div>
    <button class="cancel" onclick="cancelManualOrigin()">×</button>
  </div>
  <div class="glass zoom map-chrome">
    <button aria-label="Приблизить" onclick="map.zoomIn()">+</button>
    <div class="zoom-separator"></div>
    <button aria-label="Отдалить" onclick="map.zoomOut()">−</button>
  </div>
  <div class="glass toast" id="mapToast"></div>
  <div class="glass route-sheet" id="routeSheet">
    <div class="route-sheet-header">
      <div class="route-sheet-title" id="routeSheetTitle">Детали маршрута</div>
      <button class="route-sheet-close" onclick="closeRouteDetails()">×</button>
    </div>
    <div id="routeDetails"></div>
  </div>
  <script>
    const places = $placesJson;
    const first = places[0] || {lng:121.4737, lat:31.2304};
    document.getElementById('topTitle').textContent = first.name || '';
    document.getElementById('placeName').textContent = first.nameZh || first.name || '';
    document.getElementById('placeAddress').textContent = first.address || '';
    const metroEl = document.getElementById('placeMetro');
    if (first.metro) {
      metroEl.textContent = '地铁 · ' + first.metro;
      metroEl.classList.add('visible');
    }
    const destination = new AMap.LngLat(first.lng, first.lat);
    const map = new AMap.Map('map', {
      viewMode: '2D',
      zoom: 13,
      center: [first.lng, first.lat],
      mapStyle: 'amap://styles/normal'
    });
    map.on('complete', () => {
      requestAnimationFrame(() => document.body.classList.add('loaded'));
    });
    setTimeout(() => document.body.classList.add('loaded'), 2800);

    const markers = places.map((place) => {
      const marker = new AMap.Marker({
        position: [place.lng, place.lat],
        anchor: 'bottom-center',
        title: place.nameZh,
        content: '<div class="marker"></div>',
        extData: place
      });
      marker.on('click', () => AtenoMap.postMessage(place.id));
      return marker;
    });
    map.add(markers);
    if (markers.length > 1) map.setFitView(markers, false, [90, 40, 170, 40], 15);

    let geolocation;
    let driving;
    let routePlanner;
    let manualOriginMarker;
    let selectingManualOrigin = false;
    let selectedMode = 'transit';
    const planner = document.getElementById('planner');
    const manualPrompt = document.getElementById('manualPrompt');
    const originValue = document.getElementById('originValue');
    const routeButton = document.getElementById('routeButton');
    const mapToast = document.getElementById('mapToast');
    const routeSheet = document.getElementById('routeSheet');
    let toastTimer;
    const showToast = (message) => {
      clearTimeout(toastTimer);
      mapToast.textContent = message;
      mapToast.classList.add('visible');
      toastTimer = setTimeout(() => mapToast.classList.remove('visible'), 2400);
    };
    document.querySelectorAll('.mode').forEach((button) => {
      button.addEventListener('click', () => {
        selectedMode = button.dataset.mode;
        document.querySelectorAll('.mode').forEach((item) => item.classList.remove('active'));
        button.classList.add('active');
      });
    });
    routeButton.addEventListener('click', () => window.buildRoute(selectedMode));
    AMap.plugin(['AMap.Scale', 'AMap.Geolocation'], () => {
      map.addControl(new AMap.Scale());
      geolocation = new AMap.Geolocation({
        position: {right:'12px', bottom:'180px'},
        showCircle: true,
        showMarker: true,
        zoomToAccuracy: true
      });
      map.addControl(geolocation);
      geolocation.getCurrentPosition((status, result) => {
        if (status === 'complete' && result.position) {
          window.currentPosition = result.position;
          originValue.textContent = 'Моя геопозиция';
          routeButton.disabled = false;
          AtenoMapStatus.postMessage('location_ready');
        } else {
          originValue.textContent = 'Выберите точку на карте';
          showToast('Геопозиция недоступна — выберите точку вручную');
          AtenoMapStatus.postMessage('location_error');
        }
      });
    });

    map.on('click', (event) => {
      if (!selectingManualOrigin) return;
      selectingManualOrigin = false;
      window.currentPosition = event.lnglat;
      if (manualOriginMarker) map.remove(manualOriginMarker);
      manualOriginMarker = new AMap.Marker({
        position: event.lnglat,
        anchor: 'bottom-center',
        title: 'Точка отправления',
        zIndex: 300,
        content: '<div class="manual-marker"></div>'
      });
      map.add(manualOriginMarker);
      originValue.textContent = 'Точка выбрана на карте';
      routeButton.disabled = false;
      planner.style.display = 'block';
      manualPrompt.classList.remove('visible');
      showToast('Точка отправления выбрана');
      AtenoMapStatus.postMessage('manual_origin_ready');
    });

    window.enableManualOrigin = () => {
      selectingManualOrigin = true;
      planner.style.display = 'none';
      manualPrompt.classList.add('visible');
      AtenoMapStatus.postMessage('select_manual_origin');
    };

    window.cancelManualOrigin = () => {
      selectingManualOrigin = false;
      planner.style.display = 'block';
      manualPrompt.classList.remove('visible');
      AtenoMapStatus.postMessage('manual_origin_cancelled');
    };

    window.buildRoute = (mode) => {
      if (!window.currentPosition) {
        showToast('Сначала выберите точку отправления');
        AtenoMapStatus.postMessage('location_required');
        return;
      }
      AtenoMapStatus.postMessage('loading');
      routeButton.disabled = true;
      routeButton.textContent = 'Строим маршрут…';
      const plugin = mode === 'walking'
        ? 'AMap.Walking'
        : mode === 'transit'
          ? 'AMap.Transfer'
          : 'AMap.Driving';
      AMap.plugin([plugin], () => {
        if (routePlanner) routePlanner.clear();
        if (mode === 'walking') {
          routePlanner = new AMap.Walking({
            map: map, panel: 'routeDetails', autoFitView: true
          });
        } else if (mode === 'transit') {
          routePlanner = new AMap.Transfer({
            map: map,
            panel: 'routeDetails',
            city: first.city || '上海市',
            policy: AMap.TransferPolicy.LEAST_TIME,
            autoFitView: true
          });
        } else {
          routePlanner = new AMap.Driving({
            map: map,
            panel: 'routeDetails',
            policy: AMap.DrivingPolicy.LEAST_TIME,
            hideMarkers: false,
            autoFitView: true
          });
        }
        routePlanner.search(
          window.currentPosition,
          destination,
          (routeStatus) => {
          AtenoMapStatus.postMessage(
            routeStatus === 'complete' ? 'route_ready' : 'route_error'
          );
          routeButton.disabled = false;
          routeButton.textContent = routeStatus === 'complete'
            ? 'Маршрут построен'
            : 'Попробовать снова';
          if (routeStatus === 'complete') {
            planner.style.display = 'none';
            routeSheet.classList.add('visible');
            document.getElementById('routeSheetTitle').textContent =
              mode === 'transit' ? 'Общественный транспорт'
              : mode === 'walking' ? 'Пеший маршрут'
              : 'Маршрут на такси';
            showToast('Маршрут построен');
          } else {
            showToast('Не удалось построить маршрут');
          }
          }
        );
      });
    };

    window.closeRouteDetails = () => {
      routeSheet.classList.remove('visible');
      planner.style.display = 'block';
    };
  </script>
</body>
</html>
''';
  }
}
