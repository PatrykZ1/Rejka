import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/analysis_status.dart';
import 'package:boundingbox/models/user.dart';
import 'package:boundingbox/widgets/media_location_picker.dart';
import 'package:boundingbox/widgets/snackbars.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:video_player/video_player.dart';

import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/models/media_item.dart';

class MediaDetailScreen extends StatefulWidget {
  final int mediaId;
  final bool admin;

  const MediaDetailScreen({
    super.key,
    required this.mediaId,
    required this.admin,
  });

  @override
  State<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

class _MediaDetailScreenState extends State<MediaDetailScreen> {
  late Future<MediaItem?> _mediaFuture;
  late IApiMedia _api;
  late User? user;

  VideoPlayerController? _videoController;
  String? _videoError;
  String? _initializedVideoUrl;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _api = widget.admin ? ApiAdmin() : ApiMedia();
    _mediaFuture = _fetchMedia();
  }

  Future<MediaItem?> _fetchMedia() async {
    final response = await _api.getMediaItem(widget.mediaId);
    if (response == null) {
      return null;
    }

    if (widget.admin) {
      final userResponse = await ApiAdmin().getUser(response.userId);
      if (userResponse != null) {
        user = User.fromResponse(userResponse);
      }
    }

    return MediaItem.fromResponse(response);
  }

  Future<void> _initializeVideo(String url) async {
    if (_initializedVideoUrl == url) return;

    try {
      _initializedVideoUrl = url;
      final controller = VideoPlayerController.networkUrl(Uri.parse(url))
        ..initialize().then((_) {
          if (mounted) {
            setState(() {});
          }
        });
      _videoController = controller;
    } catch (e) {
      if (mounted) {
        setState(() {
          _videoError = 'Nie udało się wczytać nagrania.';
        });
      }
    }
  }

  bool _isVideoUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final path = uri.path.toLowerCase();
      const videoExtensions = ['.mp4', '.mov', '.avi', '.mkv', '.webm'];
      return videoExtensions.any((ext) => path.endsWith(ext));
    } catch (_) {
      return false;
    }
  }

  Future<void> _deleteMedia(BuildContext context, int id) async {
    try {
      await _api.deleteMedia(id);

      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(snackBarInfo('Usunięto plik.'));
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(snackBarError('Błąd usuwania pliku.'));
      }
    }
  }

  Future<void> _downloadMedia(MediaItem item) async {
    setState(() => _downloading = true);
    try {
      final bytes = await _api.downloadMedia(item.id);
      final path = await FilePicker.saveFile(
        fileName: item.fileName,
        bytes: bytes,
      );
      if (path != null && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(snackBarInfo('Zapisano plik.'));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(snackBarError('Błąd pobierania pliku.'));
      }
    } finally {
      if (mounted) {
        setState(() => _downloading = false);
      }
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      body: FutureBuilder<MediaItem?>(
        future: _mediaFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  const Text('Błąd przy wczytywaniu danych.'),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _videoController?.dispose();
                        _videoController = null;
                        _initializedVideoUrl = null;
                        _videoError = null;
                        _mediaFuture = _fetchMedia();
                      });
                    },
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: Text('Nie znaleziono szukanego pliku.'));
          }

          if (snapshot.data == null) {
            return const Center(child: Text('Szukany plik nie istnieje.'));
          }

          return _buildMediaDetails(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildMediaDetails(BuildContext context, MediaItem item) {
    final theme = Theme.of(context);
    final isVideo = _isVideoUrl(item.url);

    String? status;
    if (item.analysisStatus == AnalysisStatus.failed) {
      status =
          'Wystąpił błąd przy odczycie rejestracji.\nNiektóre rejestracje mogły zostać nie odcztane.';
    } else if (item.analysisStatus == AnalysisStatus.pending ||
        item.analysisStatus == AnalysisStatus.processing) {
      status = 'Odczyt rejestracji w toku...';
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildMediaPreview(item, isVideo),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Plik:', style: theme.textTheme.labelSmall),
                const SizedBox(height: 4),
                Text(item.fileName, style: theme.textTheme.headlineSmall),

                const SizedBox(height: 16),

                _buildInfoSection(item),

                const SizedBox(height: 24),

                Text('Rejestracje', style: theme.textTheme.titleMedium),

                const SizedBox(height: 8),

                if (item.registrations.isNotEmpty)
                  _buildRegistrationsList(item)
                else ...[
                  const Center(child: Text('Brak wykrytych rejestracji.')),
                ],

                if (status != null) ...[
                  const SizedBox(height: 16),
                  Center(child: Text(status)),
                ],

                const SizedBox(height: 24),
                Text('Zarządzanie plikiem', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Center(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (!widget.admin) ...[
                        OutlinedButton.icon(
                          onPressed: () => context
                              .push('/media/edit/${item.id}')
                              .then(
                                (_) => setState(() {
                                  _mediaFuture = _fetchMedia();
                                }),
                              ),
                          icon: Icon(Icons.edit),
                          label: Text('Edytuj dane pliku'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _downloading
                              ? null
                              : () => _downloadMedia(item),
                          icon: _downloading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.download),
                          label: const Text('Pobierz plik'),
                        ),
                      ],
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _deleteMedia(context, item.id),
                        icon: Icon(Icons.delete),
                        label: Text('Usuń plik'),
                        style: ButtonStyle(
                          foregroundColor: WidgetStatePropertyAll(Colors.red),
                          overlayColor: WidgetStatePropertyAll(Colors.red),
                          shadowColor: WidgetStatePropertyAll(Colors.red),
                          surfaceTintColor: WidgetStatePropertyAll(Colors.red),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaPreview(MediaItem item, bool isVideo) {
    if (isVideo) {
      _initializeVideo(item.url);
      final controller = _videoController;

      if (_videoError != null) {
        return SizedBox(
          height: 250,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 12),
                Text(_videoError!),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _videoController?.dispose();
                      _videoController = null;
                      _initializedVideoUrl = null;
                      _videoError = null;
                    });

                    _initializeVideo(item.url);
                  },
                  child: const Text('Spróbuj ponownie'),
                ),
              ],
            ),
          ),
        );
      }

      if (controller == null || !controller.value.isInitialized) {
        return const AspectRatio(
          aspectRatio: 16 / 9,
          child: Center(child: CircularProgressIndicator()),
        );
      }

      return AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(controller),

            IconButton(
              iconSize: 64,
              color: Colors.white,
              icon: Icon(
                controller.value.isPlaying
                    ? Icons.pause_circle
                    : Icons.play_circle,
              ),
              onPressed: () {
                if (controller.value.isPlaying) {
                  controller.pause();
                } else {
                  controller.play();
                }
                setState(() {});
              },
            ),
          ],
        ),
      );
    }

    return Image.network(
      item.url,
      width: double.infinity,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;

        return const SizedBox(
          height: 250,
          child: Center(child: CircularProgressIndicator()),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return const SizedBox(
          height: 250,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.broken_image, size: 64),
                SizedBox(height: 16),
                Text('Nie udało się wczytać obrazu.'),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoSection(MediaItem item) {
    final formatter = DateFormat.yMMMMd('pl_PL').add_Hms();
    final latitude = item.latitude;
    final longitude = item.longitude;
    final coordinates = latitude == null || longitude == null
        ? null
        : LatLng(latitude, longitude);

    final recordedAt = item.recordedAt != null
        ? Text(formatter.format(item.recordedAt!))
        : Text('Brak podanej daty.');
    final location = coordinates != null
        ? Row(
            children: [
              Expanded(child: Center(child: Text('${coordinates.latitude}°'))),
              Expanded(child: Center(child: Text('${coordinates.longitude}°'))),
            ],
          )
        : Text('Brak położenia.');

    return Column(
      children: [
        _buildInfoTile('Położenie', location),
        if (coordinates != null) ...[
          const SizedBox(height: 8),
          MediaLocationPicker(location: coordinates),
        ],
        _buildInfoTile('Nagrano dnia', recordedAt),
        _buildInfoTile('Wgrano dnia', Text(formatter.format(item.uploadedAt))),
        _buildInfoTile(
          'Komentarz',
          Text(item.comment.isEmpty ? 'Brak komentarza.' : item.comment),
        ),
        if (widget.admin && user != null)
          _buildInfoTile(
            'Użytkownik',
            Row(
              children: [
                Expanded(child: Text(user!.username)),
                Text('ID: ${user!.id}'),
              ],
            ),
            onTap: () {
              context.push('/admin/users/${user!.id}');
            },
          ),
      ],
    );
  }

  Widget _buildInfoTile(String title, Widget widget, {void Function()? onTap}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: widget,
      onTap: onTap,
    );
  }

  Widget _buildRegistrationsList(MediaItem item) {
    return Column(
      children: item.registrations.map((registration) {
        final matchingRatings = item.ratings.where(
          (r) => r.registration == registration,
        );

        final rating = matchingRatings.isEmpty ? null : matchingRatings.first;

        return ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: () {
            context.push('/registration/contents/$registration');
          },
          title: Text(registration),
          trailing: rating != null
              ? Chip(
                  avatar: const Icon(Icons.star, color: Colors.amber, size: 18),
                  label: Text(rating.rating.toString()),
                )
              : const Text('Brak oceny.', style: TextStyle(color: Colors.grey)),
        );
      }).toList(),
    );
  }
}
