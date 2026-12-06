import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

const _landmarks = <({String name, double lat, double lng})>[
  (name: '上海 · 外滩', lat: 31.2400, lng: 121.4900),
  (name: '东京 · 涩谷', lat: 35.6595, lng: 139.7005),
  (name: '巴黎 · 塞纳河', lat: 48.8584, lng: 2.2945),
  (name: '旧金山 · 金门', lat: 37.8199, lng: -122.4783),
  (name: '京都 · 鸭川', lat: 35.0116, lng: 135.7681),
];

/// Interactive Lv.19-style map picker used when adding or editing a photo
/// location. Returns WGS84 coordinates, never the device's live position.
class LocationPickerSheet extends StatefulWidget {
  const LocationPickerSheet({
    super.key,
    this.initialLocation,
    this.title = '在地图上选择位置',
  });

  final PhotoLocation? initialLocation;
  final String title;

  static Future<({double latitude, double longitude})?> open(
    BuildContext context, {
    PhotoLocation? initialLocation,
    String title = '在地图上选择位置',
  }) {
    return showModalBottomSheet<({double latitude, double longitude})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          LocationPickerSheet(initialLocation: initialLocation, title: title),
    );
  }

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  late final MapController _controller;
  late LatLng _picked;
  late String _landmarkName;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLocation;
    _picked = initial == null
        ? const LatLng(31.2400, 121.4900)
        : LatLng(initial.latitude, initial.longitude);
    _landmarkName = initial == null ? _landmarks.first.name : '已选位置';
    _controller = MapController();
  }

  @override
  Widget build(BuildContext context) {
    return GallerySheetPanel(
      title: widget.title,
      onClose: () => Navigator.pop(context),
      maxHeightFactor: 0.86,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FlutterMap(
                        mapController: _controller,
                        options: MapOptions(
                          initialCenter: _picked,
                          initialZoom: 16,
                          minZoom: 2,
                          maxZoom: 20,
                          onTap: (_, point) {
                            setState(() {
                              _picked = point;
                              _landmarkName = '自选位置';
                            });
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.dailygallery.mobile',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: _picked,
                                width: 44,
                                height: 44,
                                child: const _MapPin(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Positioned(left: 12, bottom: 12, child: _MapHint()),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: _landmarks.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final landmark = _landmarks[index];
                final active = _landmarkName == landmark.name;
                return ChoiceChip(
                  label: Text(landmark.name),
                  selected: active,
                  showCheckmark: false,
                  onSelected: (_) {
                    setState(() {
                      _landmarkName = landmark.name;
                      _picked = LatLng(landmark.lat, landmark.lng);
                    });
                    _controller.move(LatLng(landmark.lat, landmark.lng), 16);
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.place_outlined, size: 17),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${_landmarkName} · ${_picked.latitude.toStringAsFixed(5)}, ${_picked.longitude.toStringAsFixed(5)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: GalleryColors.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, (
                      latitude: _picked.latitude,
                      longitude: _picked.longitude,
                    )),
                    child: const Text('确认位置'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only map preview for the "在地图定位" action.
class PhotoLocationMapSheet extends StatelessWidget {
  const PhotoLocationMapSheet({
    super.key,
    required this.location,
    this.title = '照片位置',
  });

  final PhotoLocation location;
  final String title;

  static Future<void> open(
    BuildContext context, {
    required PhotoLocation location,
    String title = '照片位置',
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PhotoLocationMapSheet(location: location, title: title),
    );
  }

  @override
  Widget build(BuildContext context) {
    final point = LatLng(location.latitude, location.longitude);
    return GallerySheetPanel(
      title: title,
      onClose: () => Navigator.pop(context),
      maxHeightFactor: 0.7,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: 16,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.dailygallery.mobile',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 44,
                          height: 44,
                          child: const _MapPin(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}',
              style: const TextStyle(
                fontSize: 12,
                color: GalleryColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: GalleryColors.surfaceElevated,
          shape: BoxShape.circle,
          border: Border.all(color: GalleryColors.markerAccent, width: 3),
          boxShadow: GalleryShadows.float,
        ),
        child: const Icon(Icons.place, size: 17),
      ),
    );
  }
}

class _MapHint extends StatelessWidget {
  const _MapHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: GalleryColors.surfaceElevated.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(GalleryRadii.pill),
      ),
      child: const Text(
        '点击地图选择位置',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
