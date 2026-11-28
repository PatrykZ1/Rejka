import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/media_item.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';

class MediaEditScreen extends StatefulWidget {
  final int mediaId;

  const MediaEditScreen({super.key, required this.mediaId});

  @override
  State<MediaEditScreen> createState() => _MediaEditScreenState();
}

class _MediaEditScreenState extends State<MediaEditScreen> {
  final _name = TextEditingController();
  final _comment = TextEditingController();
  final _lat = TextEditingController();
  final _lon = TextEditingController();

  MediaItem? _item;
  bool _loading = true;
  DateTime? _recordedAt;
  List<String> _registrations = [];
  Map<String, num> _ratings = {};
  VideoPlayerController? _video;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final response = await ApiMedia().getMediaItem(widget.mediaId);
      if (response == null) throw Exception('Brak pliku');
      final item = MediaItem.fromResponse(response);

      _name.text = item.fileName;
      _comment.text = item.comment;
      _lat.text = item.latitude?.toString() ?? '';
      _lon.text = item.longitude?.toString() ?? '';
      _recordedAt = item.recordedAt;
      _registrations = List.of(item.registrations);
      _ratings = {for (final r in item.ratings) r.registration: r.rating};

      final ext = item.url.split('.').last.toLowerCase();
      if (['mp4', 'mov', 'avi', 'mkv', 'webm'].contains(ext)) {
        _video?.dispose();
        _video = VideoPlayerController.networkUrl(Uri.parse(item.url))
          ..initialize().then((_) => mounted ? setState(() {}) : null);
      }
      _item = item;
    } catch (e) {
      _item = null;
    }
    if (mounted) setState(() => _loading = false);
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

  // Prosty dialog z jednym polem tekstowym (używany do rejestracji i ocen)
  Future<String?> _ask(
      String title, {
        String initial = '',
        TextInputType? type,
      }) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, keyboardType: type),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Anuluj'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _addRegistration() async {
    final text = (await _ask('Nowa rejestracja'))?.toUpperCase();
    if (text == null || text.isEmpty || _registrations.contains(text)) return;
    setState(() => _registrations.add(text));
  }

  Future<void> _rate(String registration) async {
    final text = await _ask(
      'Ocena dla $registration',
      initial: _ratings[registration]?.toString() ?? '',
      type: TextInputType.number,
    );
    if (text == null) return;
    final value = num.tryParse(text);
    setState(() {
      // pusta ocena = usunięcie oceny
      if (value == null) {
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

  void _confirmEdit() {
    // Wszystkie dane, które można edytować (też te niezmienione)
    final fileName = _name.text.trim();
    final latitude = double.tryParse(_lat.text.replaceAll(',', '.'));
    final longitude = double.tryParse(_lon.text.replaceAll(',', '.'));
    final recordedAt = _recordedAt;
    final comment = _comment.text.trim();
    final registrations = _registrations;
    final ratings = _ratings; // rejestracja -> ocena

    debugPrint(
      'id: ${widget.mediaId}, nazwa: $fileName, położenie: $latitude, $longitude, '
          'nagrano: $recordedAt, komentarz: $comment, '
          'rejestracje: $registrations, oceny: $ratings',
    );

    // TODO: wysłanie danych do API i context.pop()
  }

  @override
  Widget build(BuildContext context) {
    final loaded = !_loading && _item != null;

    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _item == null
          ? Center(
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
      )
          : _buildForm(),
      bottomNavigationBar: loaded
          ? SafeArea(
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
                  onPressed: _confirmEdit,
                  child: const Text('Zapisz zmiany'),
                ),
              ),
            ],
          ),
        ),
      )
          : null,
    );
  }

  Widget _buildForm() {
    final dateFormat = DateFormat.yMMMMd('pl_PL').add_Hms();

    return ListView(
      children: [
        _buildPreview(),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nazwa pliku'),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _lat,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Szerokość geograficzna',
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _lon,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Długość geograficzna',
                      ),
                    ),
                  ),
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
                    child: Text(
                      'Rejestracje',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle, color: Colors.green),
                    onPressed: _addRegistration,
                  ),
                ],
              ),
              if (_registrations.isEmpty) const Text('Brak rejestracji.'),
              for (final reg in _registrations)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: IconButton(
                    icon: const Icon(Icons.remove_circle, color: Colors.red),
                    onPressed: () => setState(() {
                      _registrations.remove(reg);
                      _ratings.remove(reg);
                    }),
                  ),
                  title: Text(reg),
                  trailing: _ratings[reg] == null
                      ? IconButton(
                    icon: const Icon(Icons.stars, color: Colors.amber),
                    onPressed: () => _rate(reg),
                  )
                      : ActionChip(
                    avatar: const Icon(
                      Icons.stars,
                      color: Colors.amber,
                      size: 18,
                    ),
                    label: Text(_ratings[reg].toString()),
                    onPressed: () => _rate(reg),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // Tylko podgląd, bez edycji pliku
  Widget _buildPreview() {
    final v = _video;
    if (v == null) {
      return Image.network(
        _item!.url,
        width: double.infinity,
        fit: BoxFit.contain,
        errorBuilder: (c, e, s) => const SizedBox(
          height: 250,
          child: Center(child: Icon(Icons.broken_image, size: 64)),
        ),
      );
    }

    if (!v.value.isInitialized) {
      return const AspectRatio(
        aspectRatio: 16 / 9,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return AspectRatio(
      aspectRatio: v.value.aspectRatio,
      child: Stack(
        alignment: Alignment.center,
        children: [
          VideoPlayer(v),
          IconButton(
            iconSize: 64,
            color: Colors.white,
            icon: Icon(
              v.value.isPlaying ? Icons.pause_circle : Icons.play_circle,
            ),
            onPressed: () {
              v.value.isPlaying ? v.pause() : v.play();
              setState(() {});
            },
          ),
        ],
      ),
    );
  }
}