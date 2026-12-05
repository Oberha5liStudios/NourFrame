import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart' as vector;
import 'package:url_launcher/url_launcher.dart';

import 'routine.dart' show ask;

abstract interface class RouteMapProvider {
  Future<Widget> load();
  String get attribution;
  String get host;
}

class ConfiguredTiles implements RouteMapProvider {
  const ConfiguredTiles();
  static const raster = String.fromEnvironment('WALK_TILE_URL');
  static const style = String.fromEnvironment(
    'WALK_STYLE_URL',
    defaultValue: 'https://tiles.openfreemap.org/styles/positron',
  );
  @override
  String get host => Uri.parse(raster.isEmpty ? style : raster).host;
  @override
  String get attribution => const String.fromEnvironment(
    'WALK_TILE_ATTRIBUTION',
    defaultValue: 'OpenFreeMap · © OpenMapTiles · © OpenStreetMap',
  );
  @override
  Future<Widget> load() async {
    if (raster.isNotEmpty) {
      if (!raster.startsWith('https://')) {
        throw StateError('Map tiles require HTTPS.');
      }
      return TileLayer(
        urlTemplate: raster,
        userAgentPackageName: 'com.healthos.healthos',
      );
    }
    if (!style.startsWith('https://')) {
      throw StateError('Map styles require HTTPS.');
    }
    final mapStyle = await vector.StyleReader(uri: style)
        .read()
        .timeout(const Duration(seconds: 18));
    return vector.VectorTileLayer(
      tileProviders: mapStyle.providers,
      theme: mapStyle.theme,
      sprites: mapStyle.sprites,
      maximumZoom: 20,
      layerMode: vector.VectorTileLayerMode.vector,
      fileCacheMaximumSizeInBytes: 0,
    );
  }
}

class WalkMap extends StatefulWidget {
  const WalkMap(
    this.route, {
    super.key,
    this.provider = const ConfiguredTiles(),
  });
  final List<List<num>> route;
  final RouteMapProvider provider;
  @override
  State<WalkMap> createState() => _WalkMapState();
}

class _WalkMapState extends State<WalkMap> {
  bool ready = false, loading = false;
  Widget? tiles;
  Future<void> toggle() async {
    if (tiles != null) {
      setState(() => tiles = null);
      return;
    }
    if (!await ask(
          context,
          'Load street map?',
          'The map provider at ${widget.provider.host} receives requests for the area on screen. Your recorded route is drawn on this device.',
          'Load map',
        ) ||
        !mounted) {
      return;
    }
    setState(() => loading = true);
    try {
      final layer = await widget.provider.load();
      if (mounted) setState(() => tiles = layer);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Street map unavailable. Your GPS route is still visible.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  final controller = MapController();
  List<LatLng> get points => [
    for (final p in widget.route) LatLng(p[0].toDouble(), p[1].toDouble()),
  ];
  void fit() {
    final p = points;
    if (!ready || p.isEmpty) return;
    if (p.length == 1 || p.every((v) => v == p.first)) {
      controller.move(p.first, 17);
    } else {
      controller.fitCamera(
        CameraFit.coordinates(
          coordinates: p,
          padding: const EdgeInsets.all(38),
          maxZoom: 18,
        ),
      );
    }
  }

  @override
  void didUpdateWidget(WalkMap old) {
    super.didUpdateWidget(old);
    if (widget.route.length != old.route.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) fit();
      });
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = points, tracks = <List<LatLng>>[];
    for (var i = 0; i < p.length; i++) {
      if (i == 0 || widget.route[i][2] != widget.route[i - 1][2]) {
        tracks.add([]);
      }
      tracks.last.add(p[i]);
    }
    if (p.isEmpty) {
      return Container(
        height: 145,
        alignment: Alignment.center,
        color: const Color(0xffedf4ef),
        child: const Text('No route points yet'),
      );
    }
    final layer = tiles;
    return SizedBox(
      height: 225,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            FlutterMap(
              mapController: controller,
              options: MapOptions(
                backgroundColor: const Color(0xffedf4ef),
                initialCenter: p.first,
                initialZoom: 16,
                onMapReady: () {
                  ready = true;
                  fit();
                },
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                ?layer,
                PolylineLayer(
                  polylines: [
                    for (final track in tracks)
                      if (track.length > 1)
                        Polyline(
                          points: track,
                          color: const Color(0xff247951),
                          strokeWidth: 4,
                        ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    for (final i in {0, math.max(0, p.length - 1)})
                      Marker(
                        point: p[i],
                        width: 15,
                        height: 15,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: i == 0
                                ? const Color(0xff278651)
                                : const Color(0xff245c8c),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                const Scalebar(alignment: Alignment.bottomLeft),
              ],
            ),
            Positioned(
              top: 6,
              right: 6,
              child: IconButton.filledTonal(
                tooltip: 'Fit route',
                onPressed: fit,
                icon: const Icon(Icons.center_focus_strong),
              ),
            ),
            Positioned(
              top: 6,
              left: 6,
              child: ActionChip(
                label: Text(
                  loading
                      ? 'Loading…'
                      : layer != null
                      ? 'Hide streets'
                      : 'Load street map',
                ),
                onPressed: loading ? null : toggle,
              ),
            ),
            Positioned(
              bottom: 4,
              right: 6,
              child: ColoredBox(
                color: Colors.white,
                child: GestureDetector(
                  onTap: layer == null
                      ? null
                      : () => launchUrl(
                          Uri.parse('https://www.openstreetmap.org/copyright'),
                          mode: LaunchMode.externalApplication,
                        ),
                  child: Text(
                    layer != null
                        ? widget.provider.attribution
                        : 'N ↑  ·  GPS route',
                    style: const TextStyle(fontSize: 10),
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
