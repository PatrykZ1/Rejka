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
      final formData = await request.toFormData();
      await _api.post(
        apiUrlMediaUpload,
        data: formData,
        options: Options(
          sendTimeout: const Duration(minutes: 15),
          receiveTimeout: const Duration(minutes: 15),
        ),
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
        case 409:
          {
            throw ApiResponseException('Przekroczono limit miejsca na media.');
          }
        case 413:
          {
            throw ApiResponseException('Plik przekracza maksymalny rozmiar 400 MB.');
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

  Future<void> editMedia(
    int mediaId, {
    required String fileName,
    double? latitude,
    double? longitude,
    DateTime? recordedAt,
    String? comment,
    required List<String> registrations,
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
}
