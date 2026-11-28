import 'dart:io';

import 'package:boundingbox/api/models/request/media_upload_request.dart';
import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:boundingbox/api/models/response/paginated_media_response.dart';
import 'package:boundingbox/api/urls.dart';
import 'package:boundingbox/exceptions/api_response_exception.dart';
import 'package:boundingbox/models/media_filter.dart';
import 'package:dio/dio.dart';
import 'package:exif/exif.dart';
import 'package:flutter_video_info/flutter_video_info.dart';
import 'package:path/path.dart' as p;

import 'api_core.dart';

class ApiMedia {
  // Mock instance used for tests only
  static ApiMedia? mockInstance;

  // Factory constructor for mock tests
  factory ApiMedia() {
    return mockInstance ?? ApiMedia._internal();
  }
  ApiMedia._internal();

  final ApiCore _api = ApiCore();

  Future<void> mediaUpload(MediaUploadRequest request) async {
    try {
      final recordedAt = await _getRecordedAt(request.filePath);
      final Map<String, dynamic> queryParameters = {"RecordedAt": recordedAt};
      _api.post(
        apiUrlMediaUpload,
        data: await request.toFormData(),
        queryParameters: queryParameters,
      );
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 400:
          {
            throw ApiResponseException(
              'Nieprawidłowe lub błędne dane żądania.',
            );
          }
        case 401:
          {
            throw ApiResponseException('Brak uprawnień.');
          }
        case 415:
          {
            throw ApiResponseException('Niepoprawny format pliku.');
          }
        default:
          {
            throw ApiResponseException('Nieznany błąd.');
          }
      }
    }
  }

  Future<MediaItemResponse?> getMediaItem(int id) async {
    try {
      final response = await _api.get('$apiUrlMediaContent/$id');
      final mediaItemResponse = MediaItemResponse.fromJson(response.data);
      return mediaItemResponse;
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 401:
          {
            throw ApiResponseException('Brak uprawnień.');
          }
        case 403:
          {
            throw ApiResponseException('Brak uprawnień.');
          }
        case 404:
          {
            throw ApiResponseException('Nie znaleziono pliku.');
          }
        default:
          {
            throw ApiResponseException('Nieznany błąd.');
          }
      }
    }
  }

  Future<PaginatedMediaResponse?> getPagedMedia({
    required int page,
    required int pageSize,
    required MediaFilter filter,
  }) async {
    try {
      final Map<String, dynamic> queryParameters = {
        "page": page,
        "pageSize": pageSize,
      };
      final response = await _api.get(
        apiUrlMediaContent,
        queryParameters: queryParameters,
      );
      final paginatedMediaResponse = PaginatedMediaResponse.fromJson(
        response.data,
      );

      return paginatedMediaResponse;
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 400:
          {
            throw ApiResponseException(
              'Brakujące lub nieprawidłowe dane żądania.',
            );
          }
        case 401:
          {
            throw ApiResponseException('Brak uprawnień.');
          }
        default:
          {
            throw ApiResponseException('Nieznany błąd.');
          }
      }
    }
  }

  Future<DateTime?> _getRecordedAt(String filePath) async {
    final file = File(filePath);
    final extension = p.extension(filePath).toLowerCase();

    DateTime? recordedAt;

    try {
      if (['.jpg', '.jpeg', '.heic', '.png', '.webp'].contains(extension)) {
        final bytes = await file.readAsBytes();
        final exifData = await readExifFromBytes(bytes);

        final dateTag =
            exifData['EXIF DateTimeOriginal'] ?? exifData['Image DateTime'];

        if (dateTag != null) {
          recordedAt = _parseExifDate(dateTag.toString());
        }
      } else if (['.mp4', '.mov', '.3gp', '.mkv'].contains(extension)) {
        final videoInfo = await FlutterVideoInfo().getVideoInfo(filePath);

        if (videoInfo?.date != null) {
          recordedAt = DateTime.tryParse(videoInfo!.date!);
        }
      }
    } catch (_) {
      return null;
    }

    return recordedAt;
  }

  DateTime? _parseExifDate(String value) {
    try {
      // EXIF format: yyyy:MM:dd HH:mm:ss
      final normalized = value.replaceFirstMapped(
        RegExp(r'^(\d{4}):(\d{2}):(\d{2})'),
        (match) => '${match[1]}-${match[2]}-${match[3]}',
      );

      return DateTime.tryParse(normalized);
    } catch (_) {
      return null;
    }
  }
}
