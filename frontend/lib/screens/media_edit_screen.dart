import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/media_item.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:boundingbox/utils/registration_validator.dart';
import 'package:boundingbox/widgets/media_location_picker.dart';
import 'package:boundingbox/widgets/rating_picker.dart';
import 'package:boundingbox/widgets/snackbars.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:video_player/video_player.dart';

class MediaEditScreen extends StatefulWidget {
  final int mediaId;
  final IApiMedia api;

  const MediaEditScreen({super.key, required this.mediaId, required this.api});

  @override
  State<MediaEditScreen> createState() => _MediaEditScreenState();
}

class _MediaEditScreenState extends State<MediaEditScreen> {
  late IApiMedia _api;
  final _name = TextEditingController();
  final _comment = TextEditingController();
  final _lat = TextEditingController();
  final _lon = TextEditingController();

  MediaItem? _item;
  String _ext = '';
  bool _loading = true;
  bool _saving = false;
  bool _videoFailed = false;
  DateTime? _recordedAt;
  LatLng? _location;
  List<String> _registrations = [];
  Map<String, num> _ratings = {};
  VideoPlayerController? _video;

  @override
  void initState() {
    super.initState();
    _api = widget.api;
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _comment.dispose();
    _lat.dispose();
    _lon.dispose();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final response = await _api.getMediaItem(widget.mediaId);
      if (response == null) throw Exception('Brak pliku');
      final item = MediaItem.fromResponse(response);

      final dot = item.fileName.lastIndexOf('.');
      _ext = dot < 0 ? '' : item.fileName.substring(dot);
      _name.text = dot < 0 ? item.fileName : item.fileName.substring(0, dot);
      _comment.text = item.comment;
      _lat.text = item.latitude?.toString() ?? '';
      _lon.text = item.longitude?.toString() ?? '';
      _location = item.latitude == null || item.longitude == null
          ? null
          : LatLng(item.latitude!, item.longitude!);
      _recordedAt = item.recordedAt;
      _registrations = List.of(item.registrations);
      _ratings = {for (final r in item.ratings) r.registration: r.rating};

      _video?.dispose();
      _video = null;
      _videoFailed = false;
      if (_isVideoUrl(item.url)) {
        _video = VideoPlayerController.networkUrl(Uri.parse(item.url))
          ..initialize().catchError((_) {
            if (mounted) setState(() => _videoFailed = true);
          });
      }
      _item = item;
    } catch (e) {
      _item = null;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _snack(SnackBar snackBar) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '.'));

  void _selectLocation(LatLng location) {
    _lat.text = location.latitude.toStringAsFixed(6);
    _lon.text = location.longitude.toStringAsFixed(6);
    setState(() => _location = location);
  }

  void _onCoordinateChanged() {
    final latitude = _parse(_lat);
    final longitude = _parse(_lon);
    if (latitude != null &&
        longitude != null &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180) {
      setState(() => _location = LatLng(latitude, longitude));
    } else if (_lat.text.trim().isEmpty &&
        _lon.text.trim().isEmpty &&
        (_item?.latitude == null || _item?.longitude == null)) {
      setState(() => _location = null);
    }
  }

  Future<String?> _askPlate() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Nowa rejestracja'),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          onSubmitted: (v) => context.pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Anuluj'),
          ),
          TextButton(
            onPressed: () => context.pop(c.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _addRegistration() async {
    final text = (await _askPlate())?.toUpperCase().replaceAll(
      RegExp(r'[\s-]'),
      '',
    );
    if (text == null || text.isEmpty || _registrations.contains(text)) return;
    if (!isValidRegistration(text)) {
      _snack(snackBarError('Nieprawidłowy numer rejestracyjny: $text'));
      return;
    }
    setState(() => _registrations.add(text));
  }

  Future<void> _rate(String registration) async {
    final value = await pickRating(
      context,
      'Ocena dla $registration',
      current: _ratings[registration]?.toInt(),
    );
    if (value == null) return;
    setState(() {
      if (value == 0) {
        _ratings.remove(registration);
      } else {
        _ratings[registration] = value;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _recordedAt ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_recordedAt ?? now),
    );
    if (time == null) return;
    setState(() {
      _recordedAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _confirmEdit(MediaItem item) async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _snack(snackBarError('Nazwa pliku nie może być pusta.'));
      return;
    }

    final latitudeText = _lat.text.trim();
    final longitudeText = _lon.text.trim();
    double? latitude = item.latitude;
    double? longitude = item.longitude;
    if (latitudeText.isNotEmpty || longitudeText.isNotEmpty) {
      final parsedLatitude = _parse(_lat);
      final parsedLongitude = _parse(_lon);
      if (parsedLatitude == null ||
          parsedLongitude == null ||
          parsedLatitude < -90 ||
          parsedLatitude > 90 ||
          parsedLongitude < -180 ||
          parsedLongitude > 180) {
        _snack(
          snackBarError(
            'Podaj poprawną parę współrzędnych (szerokość: -90–90, długość: -180–180).',
          ),
        );
        return;
      }
      latitude = parsedLatitude;
      longitude = parsedLongitude;
    }

    setState(() => _saving = true);
    try {
      await _api.editMedia(
        item.id,
        fileName: '$name$_ext',
        latitude: latitude,
        longitude: longitude,
        recordedAt: _recordedAt ?? item.recordedAt,
        comment: _comment.text.trim(),
        registrations: _registrations,
        removedRegistrations: item.registrations
            .where((registration) => !_registrations.contains(registration))
            .toList(),
        ratings: [
          for (final r in _ratings.entries)
            RegistrationRating(registration: r.key, rating: r.value.toInt()),
        ],
      );
      if (!mounted) return;
      _snack(snackBarInfo('Pomyślnie zedytowano plik.'));
      context.pop();
    } catch (e) {
      _snack(snackBarError('Wystąpił błąd przy edycji pliku.'));
      if (mounted) setState(() => _saving = false);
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

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      body: _buildBody(),
      bottomNavigationBar: item == null || keyboardOpen
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.pop(),
                        child: const Text('Odrzuć zmiany'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: FilledButton(
                        onPressed: _saving ? null : () => _confirmEdit(item),
                        child: const Text('Zapisz zmiany'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_item == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Błąd przy wczytywaniu danych.'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _load,
              child: const Text('Spróbuj ponownie'),
            ),
          ],
        ),
      );
    }

    final theme = Theme.of(context);
    final dateFormat = DateFormat.yMMMMd('pl_PL').add_Hms();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Edycja danych pliku', style: theme.textTheme.titleLarge),
        const SizedBox(height: 16),
        _buildPreview(),
        const SizedBox(height: 8),
        Center(child: Text('Pogląd pliku', style: theme.textTheme.labelSmall)),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          decoration: InputDecoration(
            labelText: 'Nazwa pliku',
            suffixText: _ext,
          ),
        ),
        const SizedBox(height: 16),
        MediaLocationPicker(
          location: _location,
          onLocationSelected: _selectLocation,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _coordField(_lat, 'Szerokość'),
            const SizedBox(width: 16),
            _coordField(_lon, 'Długość'),
          ],
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Nagrano dnia'),
          subtitle: Text(
            _recordedAt == null
                ? 'Brak podanej daty.'
                : dateFormat.format(_recordedAt!),
          ),
          trailing: const Icon(Icons.edit_calendar),
          onTap: _pickDate,
        ),
        TextField(
          controller: _comment,
          maxLines: null,
          decoration: const InputDecoration(labelText: 'Komentarz'),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text('Rejestracje', style: theme.textTheme.titleMedium),
            ),
            IconButton(
              icon: Icon(Icons.add_circle, color: theme.colorScheme.primary),
              onPressed: _addRegistration,
            ),
          ],
        ),
        if (_registrations.isEmpty) const Text('Brak rejestracji.'),
        for (final reg in _registrations) _buildRegistration(reg),
      ],
    );
  }

  Widget _coordField(TextEditingController controller, String label) {
    return Expanded(
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        decoration: InputDecoration(labelText: label, suffixText: '°'),
        onChanged: (_) => _onCoordinateChanged(),
      ),
    );
  }

  Widget _buildRegistration(String reg) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: IconButton(
        icon: const Icon(Icons.remove_circle, color: Colors.red),
        onPressed: () => setState(() {
          _registrations.remove(reg);
          _ratings.remove(reg);
        }),
      ),
      title: Text(reg),
      trailing: ActionChip(
        avatar: const Icon(Icons.star, color: Colors.amber, size: 18),
        label: Text('${_ratings[reg] ?? 'Oceń'}'),
        onPressed: () => _rate(reg),
      ),
    );
  }

  Widget _buildPreview() {
    const loader = SizedBox(
      height: 250,
      child: Center(child: CircularProgressIndicator()),
    );
    const broken = SizedBox(
      height: 250,
      child: Center(child: Icon(Icons.broken_image, size: 64)),
    );
    final v = _video;

    final Widget content;
    if (v == null) {
      content = Image.network(
        _item!.url,
        width: double.infinity,
        fit: BoxFit.contain,
        loadingBuilder: (c, child, progress) =>
            progress == null ? child : loader,
        errorBuilder: (c, e, s) => broken,
      );
    } else if (_videoFailed) {
      content = broken;
    } else {
      content = ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: v,
        builder: (context, value, _) {
          if (value.hasError) return broken;
          if (!value.isInitialized) return loader;
          return AspectRatio(
            aspectRatio: value.aspectRatio,
            child: Stack(
              alignment: Alignment.center,
              children: [
                VideoPlayer(v),
                IconButton(
                  iconSize: 64,
                  color: Colors.white,
                  icon: Icon(
                    value.isPlaying ? Icons.pause_circle : Icons.play_circle,
                  ),
                  onPressed: () => value.isPlaying ? v.pause() : v.play(),
                ),
              ],
            ),
          );
        },
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.4,
        ),
        child: content,
      ),
    );
  }
}
