import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Lightweight interactive map picker (Leaflet + OSM tiles) via WebView.
/// No API key required. Used for chat location sharing.
class LocationMapPicker extends StatefulWidget {
  final double latitude;
  final double longitude;
  final ValueChanged<LocationMapPoint> onPointChanged;
  final double height;

  const LocationMapPicker({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.onPointChanged,
    this.height = 220,
  });

  @override
  State<LocationMapPicker> createState() => _LocationMapPickerState();
}

class LocationMapPoint {
  final double latitude;
  final double longitude;
  const LocationMapPoint({required this.latitude, required this.longitude});
}

class _LocationMapPickerState extends State<LocationMapPicker> {
  WebViewController? _controller;
  bool _ready = false;
  bool _unsupported = false;

  @override
  void initState() {
    super.initState();
    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFFE8EEF4))
        ..addJavaScriptChannel(
          'AtenoPick',
          onMessageReceived: (message) {
            try {
              final data = jsonDecode(message.message) as Map<String, dynamic>;
              final lat = (data['lat'] as num?)?.toDouble();
              final lng = (data['lng'] as num?)?.toDouble();
              if (lat == null || lng == null) return;
              widget.onPointChanged(
                LocationMapPoint(latitude: lat, longitude: lng),
              );
            } catch (_) {}
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (mounted) setState(() => _ready = true);
              _setCenter(widget.latitude, widget.longitude, animate: false);
            },
          ),
        )
        ..loadHtmlString(_html);
      _controller = controller;
    } catch (_) {
      _unsupported = true;
    }
  }

  @override
  void didUpdateWidget(covariant LocationMapPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_unsupported || !_ready || _controller == null) return;
    if ((oldWidget.latitude - widget.latitude).abs() > 0.00001 ||
        (oldWidget.longitude - widget.longitude).abs() > 0.00001) {
      _setCenter(widget.latitude, widget.longitude, animate: true);
    }
  }

  Future<void> _setCenter(double lat, double lng, {required bool animate}) {
    final controller = _controller;
    if (controller == null) return Future.value();
    return controller.runJavaScript(
      'window.setPick(${jsonEncode(lat)}, ${jsonEncode(lng)}, ${animate ? 'true' : 'false'});',
    );
  }

  static const _html = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no" />
  <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" />
  <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
  <style>
    html, body, #map { margin:0; padding:0; height:100%; width:100%; background:#e8eef4; }
    .leaflet-control-attribution { font-size: 9px; }
  </style>
</head>
<body>
  <div id="map"></div>
  <script>
    const map = L.map('map', { zoomControl: false, attributionControl: true })
      .setView([31.2304, 121.4737], 15);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
      attribution: '&copy; OpenStreetMap'
    }).addTo(map);
    L.control.zoom({ position: 'bottomright' }).addTo(map);
    let marker = L.marker([31.2304, 121.4737], { draggable: true }).addTo(map);

    function emit() {
      const p = marker.getLatLng();
      AtenoPick.postMessage(JSON.stringify({ lat: p.lat, lng: p.lng }));
    }
    marker.on('dragend', emit);
    map.on('click', (e) => {
      marker.setLatLng(e.latlng);
      emit();
    });
    window.setPick = function(lat, lng, animate) {
      const ll = L.latLng(lat, lng);
      marker.setLatLng(ll);
      if (animate) map.panTo(ll); else map.setView(ll, map.getZoom());
    };
  </script>
</body>
</html>
''';

  @override
  Widget build(BuildContext context) {
    if (_unsupported || _controller == null) {
      return SizedBox(
        height: widget.height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFE8EEF4),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Center(
            child: Text(
              '${widget.latitude.toStringAsFixed(5)}, ${widget.longitude.toStringAsFixed(5)}',
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            WebViewWidget(controller: _controller!),
            if (!_ready)
              const ColoredBox(
                color: Color(0xFFE8EEF4),
                child: Center(
                  child: Text(
                    '…',
                    style: TextStyle(fontSize: 22, color: Color(0xFF94A3B8)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
