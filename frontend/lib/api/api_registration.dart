import 'package:boundingbox/api/models/response/location_point_response.dart';
import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:boundingbox/api/models/response/paginated_registration_response.dart';
import 'package:boundingbox/api/models/response/registration_item_response.dart';
import 'package:boundingbox/api/models/response/registration_rating_response.dart';
import 'package:boundingbox/api/urls.dart';
import 'package:boundingbox/exceptions/api_response_exception.dart';
import 'package:boundingbox/models/analysis_status.dart';
import 'package:boundingbox/models/registration_filter.dart';
import 'package:dio/dio.dart';

import 'api_core.dart';

class ApiRegistration {
  // Mock instance used for tests only
  static ApiRegistration? mockInstance;

  // Factory constructor for mock tests
  factory ApiRegistration() {
    return mockInstance ?? ApiRegistration._internal();
  }
  ApiRegistration._internal();

  final ApiCore _api = ApiCore();

  Future<RegistrationItemResponse?> getRegistrationItem(String number) async {
    try {
      final response = await _api.get('$apiUrlRegistrationContent/$number');
      return RegistrationItemResponse.fromJson(response.data);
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
        case 404:
          {
            throw ApiResponseException('Nie znaleziono rejestracji.');
          }
        default:
          {
            throw ApiResponseException('Nieznany błąd.');
          }
      }
    }
  }

  Future<PaginatedRegistrationResponse?> getPagedRegistrations({
    required int page,
    required int pageSize,
    required RegistrationFilter filter,
  }) async {
    try {
      final Map<String, dynamic> queryParameters = _withoutNullValues({
        "page": page,
        "pageSize": pageSize,
        "sorting": filter.sorting.toString(),
        "sortingDescending": filter.sortingDescending,
        "searchNumber": filter.searchNumber,
        "latitude": filter.locationPoint?.latitude,
        "longitude": filter.locationPoint?.longitude,
        "radiusKm": filter.radiusKm,
        "recordedFrom": filter.recordedFrom?.toUtc().toIso8601String(),
        "recordedTo": filter.recordedTo?.toUtc().toIso8601String(),
        "rating": filter.rating,
      });
      final response = await _api.get(
        apiUrlRegistrationContent,
        queryParameters: queryParameters,
      );
      return PaginatedRegistrationResponse.fromJson(response.data);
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

  static Map<String, dynamic> _withoutNullValues(Map<String, dynamic> values) =>
      {
        for (final entry in values.entries)
          if (entry.value != null) entry.key: entry.value,
      };
}
