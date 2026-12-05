import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import '../widgets/photo_image.dart';

/// Full-screen photo with its author, expiry and location editing.
class PhotoDetailScreen extends StatefulWidget {
  const PhotoDetailScreen({
    super.key,
    required this.space,
    required this.photoId,
  });

  final Space space;
  final String photoId;

  @override
  State<PhotoDetailScreen> createState() => _PhotoDetailScreenState();
}

class _PhotoDetailScreenState extends State<PhotoDetailScreen> {
  Photo? _photo;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final photo = await GalleryScope.of(context).api.client
          .photo(widget.space.id, widget.photoId);
      if (mounted) setState(() => _photo = photo);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _editLocation() async {
    final photo = _photo;
    if (photo == null ||
        photo.author.id != GalleryScope.of(context).auth.userId)
      return;
    final lat = TextEditingController(
      text: photo.location?.latitude.toString() ?? '',
    );
    final lng = TextEditingController(
      text: photo.location?.longitude.toString() ?? '',
    );
    final result = await showModalBottomSheet<({double lat, double lng})?>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Place', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('Coordinates are shown only where you add them.'),
            const SizedBox(height: 16),
            TextField(
              controller: lat,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Latitude'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: lng,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Longitude'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                final latitude = double.tryParse(lat.text);
                final longitude = double.tryParse(lng.text);
                if (latitude == null || longitude == null) return;
                Navigator.pop(context, (lat: latitude, lng: longitude));
              },
              child: const Text('Save place'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    try {
      final updated = await GalleryScope.of(context).api.client.patchLocation(
        widget.space.id,
        photo.id,
        expectedVersion: photo.version,
        latitude: result.lat,
        longitude: result.lng,
        source: 'manual',
      );
      if (mounted) setState(() => _photo = updated);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save the place: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(photo?.author.displayName ?? 'Photo')),
      body: _error != null
          ? Center(child: Text('This photo is no longer available.'))
          : photo == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Hero(
                  tag: 'photo-${photo.id}',
                  child: AspectRatio(
                    aspectRatio: photo.width / photo.height,
                    child: PhotoImage(
                      spaceId: photo.spaceId,
                      photoId: photo.id,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Shared ${_formatDate(photo.publishedAt)}',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Disappears ${_formatDate(photo.expiresAt)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.hintColor,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              photo.location == null
                                  ? 'No place attached'
                                  : '${photo.location!.latitude.toStringAsFixed(4)}, ${photo.location!.longitude.toStringAsFixed(4)}',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          if (photo.author.id ==
                              GalleryScope.of(context).auth.userId)
                            TextButton.icon(
                              onPressed: _editLocation,
                              icon: const Icon(Icons.place_outlined, size: 18),
                              label: Text(
                                photo.location == null
                                    ? 'Add place'
                                    : 'Change place',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}
