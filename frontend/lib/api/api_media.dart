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

  Future<void> deleteMedia(int mediaId) async {
    try {
      await _api.delete('$apiUrlMediaContent/$mediaId');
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

  Future<DateTime?> _getRecordedAt(String filePath) async {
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
}
