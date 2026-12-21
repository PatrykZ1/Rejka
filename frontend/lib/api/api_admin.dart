import 'dart:convert';
import 'dart:typed_data';

import 'package:boundingbox/api/api_core.dart';
import 'package:boundingbox/api/api_media.dart';
import 'package:boundingbox/api/models/request/media_upload_request.dart';
import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:boundingbox/api/models/response/paginated_media_response.dart';
import 'package:boundingbox/api/models/response/paginated_user_response.dart';
import 'package:boundingbox/exceptions/api_response_exception.dart';
import 'package:boundingbox/models/admin_stats_export.dart';
import 'package:boundingbox/models/media_filter.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:boundingbox/models/user_filter.dart';
import 'package:boundingbox/models/user_status.dart';
import 'package:dio/dio.dart';

import 'models/response/user_response.dart';

class ApiAdmin implements IApiMedia {
  static ApiAdmin? mockInstance;

  factory ApiAdmin() => mockInstance ?? ApiAdmin._internal();
  ApiAdmin._internal();

  final ApiCore _api = ApiCore();

  @override
  Future<MediaItemResponse?> getMediaItem(int id) async {
    try {
      final response = await _api.get('/admin/media/$id');
      return MediaItemResponse.fromJson(response.data);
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

  @override
  Future<PaginatedMediaResponse?> getPagedMedia({
    required int page,
    required int pageSize,
    required MediaFilter filter,
  }) async {
    try {
      final response = await _api.get(
        '/admin/media',
        queryParameters: _withoutNullValues({
          'page': page,
          'pageSize': pageSize,
          'sorting': filter.sorting,
          'sortingDescending': filter.sortingDescending,
          'searchTitle': filter.searchTitle,
          'searchUsername': filter.searchUsername,
          'latitude': filter.locationPoint?.latitude,
          'longitude': filter.locationPoint?.longitude,
          'radiusKm': filter.radiusKm,
          'recordedFrom': filter.recordedFrom?.toUtc().toIso8601String(),
          'recordedTo': filter.recordedTo?.toUtc().toIso8601String(),
        }),
      );
      return PaginatedMediaResponse.fromJson(response.data);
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
        case 403:
          {
            throw ApiResponseException('Brak uprawnień.');
          }
        case 404:
          {
            throw ApiResponseException('Nie znaleziono strony.');
          }
        default:
          {
            throw ApiResponseException('Nieznany błąd.');
          }
      }
    }
  }

  @override
  Future<void> deleteMedia(int mediaId) async {
    try {
      await _api.delete('/admin/media/$mediaId');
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

  Future<PaginatedUserResponse?> getPagedUsers({
    required int page,
    int pageSize = 20,
    required UserFilter filter,
  }) async {
    try {
      final response = await _api.get(
        '/admin/users',
        queryParameters: _withoutNullValues({
          'page': page,
          'pageSize': pageSize,
          'sorting': filter.sorting.toString(),
          'sortingDescending': filter.sortingDescending,
          'searchUsername': filter.searchUsername,
          'email': filter.email,
          'state': filter.state,
          'createdFrom': filter.createdFrom?.toUtc().toIso8601String(),
          'createdTo': filter.createdTo?.toUtc().toIso8601String(),
        }),
      );
      return PaginatedUserResponse.fromJson(response.data);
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
        case 403:
          {
            throw ApiResponseException('Brak uprawnień.');
          }
        case 404:
          {
            throw ApiResponseException('Nie znaleziono strony.');
          }
        default:
          {
            throw ApiResponseException('Nieznany błąd.');
          }
      }
    }
  }

  Future<UserResponse?> getUser(int userId) async {
    try {
      final response = await _api.get('/admin/users/$userId');
      return UserResponse.fromJson(response.data);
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
            throw ApiResponseException('Nie znaleziono strony.');
          }
        default:
          {
            throw ApiResponseException('Nieznany błąd.');
          }
      }
    }
  }

  Future<void> updateUserState(int userId, UserStatus newState) async {
    try {
      await _api.patch(
        '/admin/users/$userId/state',
        data: {'newState': newState.toString()},
      );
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
        case 403:
          {
            throw ApiResponseException('Brak uprawnień.');
          }
        case 404:
          {
            throw ApiResponseException('Nie znaleziono strony.');
          }
        default:
          {
            throw ApiResponseException('Nieznany błąd.');
          }
      }
    }
  }

  Future<AdminStatsExport> getStats() async {
    try {
      final response = await _api.get('/admin/stats');
      final data = Map<String, dynamic>.from(response.data as Map);
      final fileUrl = data['statsFileUrl'] as String;
      final uri = Uri.parse(fileUrl);
      if (uri.scheme != 'https' && uri.scheme != 'http') {
        throw const FormatException('Nieprawidłowy adres eksportu statystyk.');
      }

      final Response<String> csvResponse;
      try {
        csvResponse = await Dio().get<String>(
          fileUrl,
          options: Options(responseType: ResponseType.plain),
        );
      } on DioException catch (error) {
        final statusCode = error.response?.statusCode;
        throw ApiResponseException(
          statusCode == null
              ? 'Nie udało się pobrać pliku CSV ze statystykami.'
              : 'Nie udało się pobrać pliku CSV ze statystykami '
                    '(HTTP $statusCode).',
        );
      }
      return AdminStatsExport(
        fileUrl: fileUrl,
        values: _parseCsv(csvResponse.data ?? ''),
      );
    } on DioException catch (error) {
      throw _toApiException(error);
    } on FormatException catch (error) {
      throw ApiResponseException(error.message);
    }
  }

  static Map<String, String> _parseCsv(String csv) {
    final lines = const LineSplitter().convert(csv);
    final values = <String, String>{};
    for (final line in lines.skip(1)) {
      if (line.isEmpty) continue;
      final separator = line.indexOf(',');
      if (separator <= 0) {
        throw const FormatException('Nieprawidłowy plik CSV ze statystykami.');
      }
      values[line.substring(0, separator)] = line.substring(separator + 1);
    }
    if (values.isEmpty) {
      throw const FormatException('Plik CSV ze statystykami jest pusty.');
    }
    return values;
  }

  static Map<String, dynamic> _withoutNullValues(Map<String, dynamic> values) =>
      {
        for (final entry in values.entries)
          if (entry.value != null) entry.key: entry.value,
      };

  static ApiResponseException _toApiException(DioException error) {
    final statusCode = error.response?.statusCode;
    final body = error.response?.data;
    if (body is Map && body['message'] is String) {
      return ApiResponseException(body['message'] as String);
    }
    return ApiResponseException(switch (statusCode) {
      401 => 'Sesja wygasła. Zaloguj się ponownie.',
      403 => 'Ta sekcja jest dostępna tylko dla administratora.',
      404 => 'Nie znaleziono żądanego elementu.',
      400 => 'Serwer odrzucił nieprawidłowe parametry.',
      _ => 'Nie udało się połączyć z usługą administratora.',
    });
  }

  // --- Compatibility functions ---

  // This override is for compatibility only -- should not be ever invoked
  @override
  Future<void> mediaUpload(MediaUploadRequest request) {
    throw UnimplementedError();
  }

  // This override is for compatibility only -- should not be ever invoked
  @override
  Future<void> editMedia(
    int mediaId, {
    required String fileName,
    double? latitude,
    double? longitude,
    DateTime? recordedAt,
    String? comment,
    required List<String> registrations,
    required List<String> removedRegistrations,
    required List<RegistrationRating> ratings,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<Uint8List> downloadMedia(int mediaId) async {
    throw UnimplementedError();
  }
}
