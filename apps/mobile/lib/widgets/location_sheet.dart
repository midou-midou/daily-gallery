import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class LocationSheet extends StatefulWidget {
  const LocationSheet._({required this.initial, required this.editable});

  final LatLng? initial;
  final bool editable;

  static Future<LatLng?> open(
    BuildContext context, {
    LatLng? initial,
    bool editable = true,
  }) => showModalBottomSheet<LatLng>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => LocationSheet._(initial: initial, editable: editable),
  );

  @override
  State<LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<LocationSheet> {
  LatLng? _point;

  @override
  void initState() {
    super.initState();
    _point = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final point = _point;
    return GallerySheetPanel(
      title: widget.editable ? '地图选点' : '在地图定位',
      onClose: () => Navigator.pop(context),
      child: Column(
        children: [
          Expanded(
            child: FlutterMap(
              options: MapOptions(
                initialCenter: widget.initial ?? const LatLng(20, 0),
                initialZoom: widget.initial == null ? 2 : 16,
                onTap: widget.editable
                    ? (_, position) => setState(() => _point = position)
                    : null,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.dailygallery.mobile',
                ),
                if (point != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        child: const Icon(
                          Icons.location_on,
                          color: GalleryColors.danger,
                          size: 36,
                        ),
                      ),
                    ],
                  ),
                const SimpleAttributionWidget(
                  source: Text('© OpenStreetMap contributors'),
                ),
              ],
            ),
          ),
          if (widget.editable)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    point == null
                        ? '点击地图选择要共享的位置。'
                        : '${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}',
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: point == null
                        ? null
                        : () => Navigator.pop(context, point),
                    child: const Text('确认位置'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
