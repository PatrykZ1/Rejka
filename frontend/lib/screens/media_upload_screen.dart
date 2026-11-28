import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/api/models/request/media_upload_request.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/widgets/snackbars.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class MediaUploadScreen extends StatefulWidget {
  const MediaUploadScreen({super.key});

  @override
  State<MediaUploadScreen> createState() => _MediaUploadScreenState();
}

class _MediaUploadScreenState extends State<MediaUploadScreen> {
  final _comment = TextEditingController();
  String? _path;
  String? _fileName;
  bool _loading = false;

  Future<void> _pick() async {
    final result = await FilePicker.pickFile(type: FileType.media);
    if (result != null) {
      setState(() {
        _path = result.path;
        _fileName = _path?.split('/').last;
      });
    }
  }

  Future<void> _send(BuildContext context) async {
    setState(() => _loading = true);
    try {
      final request = MediaUploadRequest(
        filePath: _path!,
        recordedAt: DateTime.now(),
        comment: _comment.text.isEmpty ? null : _comment.text,
      );
      await ApiMedia().mediaUpload(request);
      if (context.mounted) {
        context.pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(snackBarInfo('Wgrano plik $_fileName.'));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(snackBarError('Błąd wgrywania pliku.'));
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Expanded(flex: 1, child: SizedBox()),
            Text('Wgraj plik', style: theme.textTheme.titleLarge),
            const SizedBox(height: 24),
            Text(
              (_fileName != null)
                  ? "Wybrany plik: $_fileName"
                  : 'Nie wybrano pliku',
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _pick, child: const Text('Wybierz plik')),
            const SizedBox(height: 16),
            TextField(
              controller: _comment,
              decoration: const InputDecoration(labelText: 'Komentarz'),
            ),
            const SizedBox(height: 16),
            _loading
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: _path == null ? null : () => _send(context),
                    child: const Text('Wyślij'),
                  ),
            const Expanded(flex: 2, child: SizedBox()),
          ],
        ),
      ),
    );
  }
}
