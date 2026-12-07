import 'package:boundingbox/models/location_point.dart';

class RegistrationFilter {
  final RegistrationSortingType sorting;
  final bool sortingDescending;
  final String? searchNumber;
  final LocationPoint? locationPoint;
  final double radiusKm;
  final DateTime? recordedFrom;
  final DateTime? recordedTo;
  final int? rating;

  const RegistrationFilter({
    this.sorting = RegistrationSortingType.number,
    this.sortingDescending = false,
    this.searchNumber,
    this.locationPoint,
    this.radiusKm = 5,
    this.recordedFrom,
    this.recordedTo,
    this.rating,
  });
}

enum RegistrationSortingType {
  number,
  recordedAt,
  rating;

  static RegistrationSortingType fromString(String value) {
    final Map<String, RegistrationSortingType> map = {
      "NUMBER": number,
      "RECORDED_AT": recordedAt,
      "RATING": rating,
    };

    return map[value] ?? RegistrationSortingType.number;
  }

  @override
  String toString() {
    final Map<RegistrationSortingType, String> map = {
      number: "NUMBER",
      recordedAt: "RECORDED_AT",
      rating: "RATING",
    };
    return map[this] ?? "NUMBER";
  }

  toDisplayString() {
    final Map<RegistrationSortingType, String> map = {
      number: "Numer",
      recordedAt: "Nagrano dnia",
      rating: "Ocena",
    };
    return map[this] ?? "Numer";
  }
}
