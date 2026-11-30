import 'dart:io';

import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/api/models/request/media_upload_request.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/exceptions/api_response_exception.dart';
import 'package:boundingbox/widgets/snackbars.dart';
import 'package:exif/exif.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_video_info/flutter_video_info.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

class MediaUploadScreen extends StatefulWidget {
  const MediaUploadScreen({super.key});

  @override
  State<MediaUploadScreen> createState() => _MediaUploadScreenState();
}

class _MediaUploadScreenState extends State<MediaUploadScreen> {
  final _comment = TextEditingController();
  PlatformFile? _file;
  String? _fileName;
  bool _loading = false;

  Future<void> _pick() async {
    final result = await FilePicker.pickFile(type: FileType.media);
    if (result != null) {
      setState(() {
        _file = result;
        _fileName = result.name;
      });
    }
  }

  Future<void> _send(BuildContext context) async {
    setState(() => _loading = true);
    try {
      final file = _file!;
      final request = MediaUploadRequest(
        file: file,
        recordedAt: await _getRecordedAt(file),
        comment: _comment.text.isEmpty ? null : _comment.text,
      );
      await ApiMedia().mediaUpload(request);
      if (context.mounted) {
        context.pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(snackBarInfo('Wgrano plik $_fileName.'));
      }
    } on ApiResponseException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarError(e.message));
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

  Future<DateTime?> _getRecordedAt(PlatformFile pickedFile) async {
    final filePath = pickedFile.path;
    if (filePath == null) {
      return null;
    }

    final file = File(filePath);
    final ext = p.extension(filePath).toLowerCase();

    try {
      if (['mp4', 'mov', '3gp', 'mkv'].contains(ext)) {
        final date = (await FlutterVideoInfo().getVideoInfo(filePath))?.date;
        final parsed = date == null ? null : DateTime.tryParse(date);
        if (parsed != null) return parsed;
      } else {
        final tags = await readExifFromFile(file);
        final raw = tags['EXIF DateTimeOriginal']?.printable;
        if (raw != null) {
          return DateTime.parse(
            raw.replaceFirst(':', '-').replaceFirst(':', '-'),
          );
        }
      }
    } catch (e) {
      return null;
    }

    return null;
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
                    onPressed: _file == null ? null : () => _send(context),
                    child: const Text('Wyślij'),
                  ),
            const Expanded(flex: 2, child: SizedBox()),
          ],
        ),
      ),
    );
  }
}
