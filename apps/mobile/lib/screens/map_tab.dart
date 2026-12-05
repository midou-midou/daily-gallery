import 'dart:async';

import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../scope.dart';
import 'photo_detail_screen.dart';

/// Photos that carry a location, plotted on a map. Bounds are fetched for the
/// visible viewport with a short debounce, keeping requests proportional to
/// what the person is actually looking at.
class MapTab extends StatefulWidget {
  const MapTab({super.key, required this.space});

  final Space space;

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  final _controller = MapController();
  final _photos = <Photo>[];
  Timer? _debounce;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _load);
  }

  Future<void> _load() async {
    final bounds = _controller.camera.visibleBounds;
    final bbox =
        '${bounds.southWest.longitude},${bounds.southWest.latitude},'
        '${bounds.northEast.longitude},${bounds.northEast.latitude}';
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await GalleryScope.of(context).api.client
          .mapPhotos(widget.space.id, bbox: bbox, limit: 100);
      if (mounted)
        setState(
          () => _photos
            ..clear()
            ..addAll(page.items),
        );
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final located = _photos.where((photo) => photo.location != null).toList();
    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: const LatLng(30, 5),
            initialZoom: 1.6,
            onPositionChanged: (camera, hasGesture) {
              if (hasGesture) _schedule();
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.dailygallery.mobile',
            ),
            MarkerLayer(
              markers: [
                for (final photo in located)
                  Marker(
                    point: LatLng(
                      photo.location!.latitude,
                      photo.location!.longitude,
                    ),
                    width: 48,
                    height: 48,
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PhotoDetailScreen(
                            space: widget.space,
                            photoId: photo.id,
                          ),
                        ),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: GalleryColors.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.photo_camera_outlined,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (_loading)
          const Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(child: CircularProgressIndicator()),
          ),
        if (!_loading && located.isEmpty)
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _error != null
                      ? 'Could not load photos with locations. Pull the map to retry.'
                      : 'No photos with a location in this view yet.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
