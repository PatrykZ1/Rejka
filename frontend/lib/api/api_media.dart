import 'dart:typed_data';

import 'package:boundingbox/api/models/request/media_item_edit_request.dart';
import 'package:boundingbox/api/models/request/media_upload_request.dart';
import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:boundingbox/api/models/response/paginated_media_response.dart';
import 'package:boundingbox/api/models/response/registration_rating_response.dart';
import 'package:boundingbox/api/urls.dart';
import 'package:boundingbox/exceptions/api_response_exception.dart';
import 'package:boundingbox/models/media_filter.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:dio/dio.dart';

import 'api_core.dart';

abstract interface class IApiMedia {
  Future<void> mediaUpload(MediaUploadRequest request);
  Future<MediaItemResponse?> getMediaItem(int id);
  Future<PaginatedMediaResponse?> getPagedMedia({
    required int page,
    required int pageSize,
    required MediaFilter filter,
  });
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
  });
  Future<void> deleteMedia(int mediaId);
  Future<Uint8List> downloadMedia(int mediaId);
}

class ApiMedia implements IApiMedia {
  // Mock instance used for tests only
  static ApiMedia? mockInstance;

  // Factory constructor for mock tests
  factory ApiMedia() {
    return mockInstance ?? ApiMedia._internal();
  }
  ApiMedia._internal();

  final ApiCore _api = ApiCore();

  @override
  Future<void> mediaUpload(MediaUploadRequest request) async {
    try {
      final formData = await request.toFormData();
      await _api.post(apiUrlMediaUpload, data: formData);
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

  @override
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

  @override
  Future<PaginatedMediaResponse?> getPagedMedia({
    required int page,
    required int pageSize,
    required MediaFilter filter,
  }) async {
    try {
      final Map<String, dynamic> queryParameters = _withoutNullValues({
        "page": page,
        "pageSize": pageSize,
        "sorting": filter.sorting.toString(),
        "sortingDescending": filter.sortingDescending,
        "searchTitle": filter.searchTitle,
        "latitude": filter.locationPoint?.latitude,
        "longitude": filter.locationPoint?.longitude,
        "radiusKm": filter.radiusKm,
        "recordedFrom": filter.recordedFrom?.toUtc().toIso8601String(),
        "recordedTo": filter.recordedTo?.toUtc().toIso8601String(),
      });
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
    try {
      final request = MediaItemEditRequest(
        fileName: fileName,
        latitude: latitude,
        longitude: longitude,
        recordedAt: recordedAt,
        comment: comment,
        registrations: registrations,
        removedRegistrations: removedRegistrations,
        ratings: [
          for (var r in ratings)
            RegistrationRatingResponse(
              registration: r.registration,
              rating: r.rating,
            ),
        ],
      );
      await _api.patch('$apiUrlMediaContent/$mediaId', data: request);
    } on DioException catch (e) {
      switch (e.response?.statusCode) {
        case 400:
          {
            throw ApiResponseException(
              'Brakujące lub niepoprawne dane żądania.',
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

  @override
  Future<Uint8List> downloadMedia(int mediaId) async {
    try {
      final response = await _api.get(
        '$apiUrlMediaContent/$mediaId/download',
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data);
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

  static Map<String, dynamic> _withoutNullValues(Map<String, dynamic> values) =>
      {
        for (final entry in values.entries)
          if (entry.value != null) entry.key: entry.value,
      };
}
