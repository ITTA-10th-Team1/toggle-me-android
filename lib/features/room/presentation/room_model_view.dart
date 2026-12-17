import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../domain/room_data.dart';
import '../domain/room_weather.dart';
import 'room_camera_config.dart';
import 'room_lighting_config.dart';
import 'room_scene_bridge.dart';
import 'room_sky.dart';
import 'room_weather_effect.dart';
import 'room_web_view_stub.dart'
    if (dart.library.js_interop) 'room_web_view.dart';

/// The same fixed 3D scene is used for the member room and the editing preview.
class RoomModelView extends StatefulWidget {
  const RoomModelView({
    super.key,
    this.furniture,
    this.onFurniture,
    this.onBounds,
    this.onSelectionBounds,
    this.onReady,
    this.sparklingFurnitureTypeId,
    this.weather,
    this.editing = false,
  });

  final List<RoomFurniture>? furniture;
  final ValueChanged<String>? onFurniture;
  final ValueChanged<Rect>? onBounds;
  final void Function(String, Rect)? onSelectionBounds;
  final VoidCallback? onReady;
  final int? sparklingFurnitureTypeId;
  final RoomWeather? weather;
  final bool editing;

  @override
  State<RoomModelView> createState() => RoomModelViewState();
}

class RoomModelViewState extends State<RoomModelView> {
  bool _loaded = false;
  bool _failed = false;
  int _attempt = 0;
  Timer? _timeout;
  bool _reduceMotion = false;
  Future<void> Function(String)? _runRoomScript;
  ValueChanged<String>? _sendWebEdit;
  int _request = 0;
  Completer<Map<String, dynamic>>? _pending;

  bool get ready => _loaded && widget.editing;

  void edit(String action, {String? code, bool? visible, Offset? delta}) {
    if (!ready) return;
    final json = jsonEncode({
      'action': action,
      'code': code,
      'visible': visible,
      'request': _request,
      if (delta != null) ...{'x': delta.dx, 'y': delta.dy},
    });
    if (kIsWeb) {
      _sendWebEdit?.call(json);
    } else {
      unawaited(
        _runRoomScript?.call('globalThis.roomEdit?.($json);').catchError((
          Object _,
        ) {
          if (mounted) _onStatus('error');
        }),
      );
    }
  }

  Future<Map<String, dynamic>> snapshot({required bool saving}) async {
    if (!ready) throw StateError('Room is not ready');
    final pending = _pending = Completer<Map<String, dynamic>>();
    _request++;
    edit(saving ? 'save' : 'close');
    try {
      return await pending.future.timeout(const Duration(seconds: 3));
    } finally {
      _pending = null;
    }
  }

  void _onEdit(String json) {
    final pending = _pending;
    if (!mounted) return;
    try {
      final data = jsonDecode(json) as Map<String, dynamic>;
      if (data case {
        'selection': final String code,
        'bounds': [num l, num t, num r, num b],
      }) {
        final rect = Rect.fromLTRB(
          l.toDouble(),
          t.toDouble(),
          r.toDouble(),
          b.toDouble(),
        );
        if (rect.isFinite && !rect.isEmpty) {
          widget.onSelectionBounds?.call(code, rect);
        }
      } else if (data['request'] == _request && pending?.isCompleted == false) {
        pending!.complete(data);
      }
    } catch (error) {
      if (pending?.isCompleted == false) pending!.completeError(error);
    }
  }

  @override
  void initState() {
    super.initState();
    _startTimeout();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion != _reduceMotion) {
      _reduceMotion = reduceMotion;
      unawaited(_syncWeather());
    }
  }

  @override
  void didUpdateWidget(covariant RoomModelView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.weather != widget.weather) {
      unawaited(_syncWeather());
    }
  }

  Future<void> _syncWeather() async {
    final run = _runRoomScript;
    if (!_loaded || run == null) return;
    final mode = _reduceMotion ? null : widget.weather?.precipitation;
    try {
      await run('globalThis.setRoomWeather?.(${jsonEncode(mode)});');
    } catch (_) {
      // The WebView can be disposed while an update is in flight.
    }
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  void _startTimeout() {
    _timeout?.cancel();
    _timeout = Timer(const Duration(seconds: 30), () {
      if (mounted && !_loaded) setState(() => _failed = true);
    });
  }

  void _onStatus(String status) {
    if (status.startsWith('bounds:')) {
      if (!mounted || widget.onBounds == null) return;
      try {
        final v = jsonDecode(status.substring(7));
        if (v is List &&
            v.length == 4 &&
            v.every((n) => n is num && n >= 0 && n <= 1)) {
          final rect = Rect.fromLTRB(
            v[0].toDouble(),
            v[1].toDouble(),
            v[2].toDouble(),
            v[3].toDouble(),
          );
          if (!rect.isEmpty) widget.onBounds!(rect);
        }
      } on FormatException {
        return;
      }
      return;
    }
    if (!mounted) return;
    _timeout?.cancel();
    setState(() {
      _loaded = status == 'loaded';
      _failed = !_loaded;
    });
    if (_loaded) widget.onReady?.call();
    if (_loaded && widget.weather != null) unawaited(_syncWeather());
  }

  void _onFurniture(String code) {
    if (mounted && _loaded) widget.onFurniture?.call(code);
  }

  void _retry() {
    setState(() {
      _attempt++;
      _runRoomScript = null;
      _failed = false;
      _loaded = false;
    });
    _startTimeout();
  }

  @override
  Widget build(BuildContext context) {
    final furniture = widget.furniture;
    final attempt = _attempt;
    final bridge = furniture == null
        ? roomSceneBridge
        : roomSceneBridgeFor(
            furniture,
            sparklingFurnitureTypeId: widget.sparklingFurnitureTypeId,
            editing: widget.editing,
          );
    return Stack(
      alignment: Alignment.center,
      children: [
        if (kIsWeb)
          RoomWebView(
            key: ValueKey(_attempt),
            bridge: bridge,
            interactive: _loaded && widget.onFurniture != null,
            onFurniture: _onFurniture,
            onEdit: widget.editing ? _onEdit : null,
            onEditReady: (send) => _sendWebEdit = send,
            onStatus: _onStatus,
          )
        else
          ModelViewer(
            key: ValueKey(_attempt),
            src: 'assets/models/toggleme_room.glb',
            alt: '나의 3D 방',
            backgroundColor: Colors.transparent,
            environmentImage: RoomLightingConfig.environment,
            exposure: RoomLightingConfig.exposure,
            shadowIntensity: RoomLightingConfig.shadowIntensity,
            shadowSoftness: RoomLightingConfig.shadowSoftness,
            loading: Loading.eager,
            cameraControls: false,
            disablePan: true,
            disableTap: true,
            autoRotate: false,
            disableZoom: true,
            cameraOrbit: RoomCameraConfig.orbit,
            fieldOfView: RoomCameraConfig.fieldOfView,
            minFieldOfView: RoomCameraConfig.fieldOfView,
            maxFieldOfView: RoomCameraConfig.fieldOfView,
            minCameraOrbit: RoomCameraConfig.orbit,
            maxCameraOrbit: RoomCameraConfig.orbit,
            interactionPrompt: InteractionPrompt.none,
            relatedCss: 'model-viewer { touch-action: none; }',
            javascriptChannels: {
              if (widget.editing)
                JavascriptChannel(
                  'RoomEdit',
                  onMessageReceived: (message) => _onEdit(message.message),
                ),
              JavascriptChannel(
                'RoomFurniture',
                onMessageReceived: (message) => _onFurniture(message.message),
              ),
              JavascriptChannel(
                'RoomStatus',
                onMessageReceived: (message) => _onStatus(message.message),
              ),
            },
            onWebViewCreated: (controller) {
              if (mounted && _attempt == attempt) {
                _runRoomScript = controller.runJavaScript;
              }
            },
            relatedJs: '$roomWeatherEffect\n$bridge',
          ),
        if (_loaded && !widget.editing && widget.weather?.hasSky == true)
          Positioned.fill(child: RoomSky(weather: widget.weather!)),
        if (!_loaded)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_failed) const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(_failed ? '3D 방을 불러오지 못했어요.' : '3D 방을 불러오는 중이에요.'),
                if (_failed)
                  TextButton(onPressed: _retry, child: const Text('다시 시도')),
              ],
            ),
          ),
      ],
    );
  }
}
