import 'dart:math';

import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/media_item.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:boundingbox/widgets/snackbars.dart';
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
  final _api = ApiMedia();

  final _name = TextEditingController();
  final _comment = TextEditingController();
  final _lat = TextEditingController();
  final _lon = TextEditingController();
  String _fileExtension = '';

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

      _fileExtension = item.fileName.split('.').last;
      _name.text = item.fileName.substring(
        0,
        item.fileName.length - (_fileExtension.length + 1),
      );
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

  Future<String?> _ask(
    String title, {
    String initial = '',
    TextInputType? type,
  }) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, keyboardType: type),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Anuluj'),
          ),
          TextButton(
            onPressed: () => context.pop(c.text.trim()),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _addRegistration() async {
    final text = (await _ask(
      'Nowa rejestracja',
    ))?.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (text == null || text.isEmpty || _registrations.contains(text)) return;
    if (!_plateRegex.hasMatch(text)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarError('Nieprawidłowy numer rejestracyjny: $text'),
        );
      }
      return;
    }
    setState(() => _registrations.add(text));
  }

  Future<int?> _pickRating(String title, {int? current}) {
    const size = 240.0;
    const center = Offset(size / 2, size / 2);
    const step = 2 * pi / 10;
    var angle = -((current ?? 1) - 1) * step;
    int selected() => ((-angle / step).round() % 10) + 1;

    return showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) {
          final theme = Theme.of(context);
          final s = selected();
          return AlertDialog(
            title: Text(title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.arrow_drop_down, size: 36),
                GestureDetector(
                  onPanUpdate: (d) {
                    final a = (d.localPosition - center).direction;
                    final b = (d.localPosition - d.delta - center).direction;
                    setDialog(() => angle += (a - b + pi) % (2 * pi) - pi);
                  },
                  onPanEnd: (_) =>
                      setDialog(() => angle = -(selected() - 1) * step),
                  child: SizedBox(
                    width: size,
                    height: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.colorScheme.secondaryContainer,
                          ),
                        ),
                        Text('$s', style: const TextStyle(fontSize: 48)),
                        for (var k = 1; k <= 10; k++)
                          Align(
                            alignment: Alignment(
                              0.8 * cos(-pi / 2 + (k - 1) * step + angle),
                              0.8 * sin(-pi / 2 + (k - 1) * step + angle),
                            ),
                            child: Text(
                              '$k',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: k == s ? FontWeight.bold : null,
                                color: k == s
                                    ? theme.colorScheme.primary
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => context.pop(0),
                child: const Text('Usuń ocenę'),
              ),
              TextButton(
                onPressed: () => context.pop(),
                child: const Text('Anuluj'),
              ),
              TextButton(
                onPressed: () => context.pop(s),
                child: const Text('OK'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _rate(String registration) async {
    final value = await _pickRating(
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
    final fileName = '${_name.text.trim()}.$_fileExtension';
    final latitude = double.tryParse(_lat.text.replaceAll(',', '.'));
    final longitude = double.tryParse(_lon.text.replaceAll(',', '.'));
    final recordedAt = _recordedAt;
    final comment = _comment.text.trim();
    final registrations = _registrations;
    final ratings = [
      for (var r in _ratings.entries)
        RegistrationRating(registration: r.key, rating: r.value.toInt()),
    ];

    try {
      await _api.editMedia(
        item.id,
        fileName: fileName,
        latitude: latitude ?? item.latitude,
        longitude: longitude ?? item.longitude,
        recordedAt: recordedAt ?? item.recordedAt,
        comment: comment,
        registrations: registrations,
        ratings: ratings,
      );

      BuildContext c = context;
      if (c.mounted) {
        ScaffoldMessenger.of(
          c,
        ).showSnackBar(snackBarInfo('Pomyślnie zedytowano plik.'));
        c.pop();
      }
    } catch (e) {
      BuildContext c = context;
      if (c.mounted) {
        ScaffoldMessenger.of(
          c,
        ).showSnackBar(snackBarError('Wystąpił błąd przy edycji pliku.'));
      }
    }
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
          : _buildForm(context),
      bottomNavigationBar: (loaded && _item != null)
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
                        onPressed: () => _confirmEdit(_item!),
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

  Widget _buildForm(BuildContext context) {
    final dateFormat = DateFormat.yMMMMd('pl_PL').add_Hms();
    final theme = Theme.of(context);

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text('Edycja danych pliku', style: theme.textTheme.titleLarge),
        ),
        const SizedBox(height: 16),
        _buildPreview(),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 16),
          child: Center(child: Text('Pogląd pliku')),
        ),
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
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.add_circle,
                      color: theme.colorScheme.primary,
                    ),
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
                      ? ActionChip(
                          avatar: const Icon(
                            Icons.star,
                            color: Colors.amber,
                            size: 18,
                          ),
                          label: const Text(''),
                          onPressed: () => _rate(reg),
                        )
                      : ActionChip(
                          avatar: const Icon(
                            Icons.star,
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

// litera wyróżnika miejsca (wszystkie poza Q) i litera wyróżnika pojazdu (bez B D I O Z Q)
const _p = '[A-PR-Z]';
const _l = '[ACEFGHJKLMNPRSTUVWXY]';
const _n = '[1-9]';
// grupy cyfr nie mogą być same z zer (np. 000)
const _d2 = r'(?!00)\d{2}';
const _d3 = r'(?!000)\d{3}';
const _d4 = r'(?!0000)\d{4}';
const _d5 = r'(?!00000)\d{5}';

final _formats = [
  // samochody (też elektryczne i wodorowe): 2 litery miejsca + 5 znaków
  '$_p{2}($_d5|$_d4$_l|$_d3$_l{2}|$_n$_l$_d3|$_n$_l{2}$_d2)',
  // 2 litery miejsca + 4 znaki (motocykle, motorowery, dodatkowe zasoby)
  '$_p{2}($_d4|$_d3$_l|$_d2$_l$_n|$_l$_d3|$_d2$_l{2}|$_l{2}$_d2)',
  // 3 litery miejsca + 4 znaki
  '$_p{3}($_l$_d3|$_d2$_l{2}|$_n$_l$_d2|$_n$_l{2}$_n|$_l{2}$_d2|$_l$_d2$_l|$_l$_n$_l{2})',
  // zmniejszone: 1 litera województwa + 3 znaki
  '$_p($_d3|$_d2$_l|$_n$_l$_n|$_l$_d2|$_n$_l{2}|$_l{2}$_n|$_l$_n$_l)',
  // zabytkowe
  '$_p{2}($_d2$_l|$_d3)',
  '$_p{3}($_n$_l|$_d2|$_l$_n)',
  // tymczasowe: litera + cyfra + 4 cyfry albo 3 cyfry i litera
  '$_p\\d($_d4|$_d3$_l)',
  // indywidualne: litera + cyfra + 3-5 znaków, z czego max 2 ostatnie to cyfry
  '$_p\\d($_p{3,5}|$_p{2,4}\\d|$_p{1,3}\\d\\d)',
];
final _plateRegex = RegExp('^(?:${_formats.join('|')})\$');
