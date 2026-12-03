import 'package:boundingbox/models/location_point.dart';

class MediaFilter {
  final MediaSortingType sorting;
  final bool sortingDescending;
  final String? searchTitle;
  final String? searchUsername;
  final LocationPoint? locationPoint;
  final double radiusKm;
  final DateTime? recordedFrom;
  final DateTime? recordedTo;

  const MediaFilter({
    this.sorting = MediaSortingType.title,
    this.sortingDescending = false,
    this.searchTitle,
    this.searchUsername,
    this.locationPoint,
    this.radiusKm = 5,
    this.recordedFrom,
    this.recordedTo,
  });
}

enum MediaSortingType {
  title,
  recordedAt,
  rating;

  static MediaSortingType fromString(String value) {
    final Map<String, MediaSortingType> map = {
      "TITLE": title,
      "RECORDED_AT": recordedAt,
      "RATING": rating,
    };

    return map[value] ?? MediaSortingType.title;
  }

  @override
  String toString() {
    final Map<MediaSortingType, String> map = {
      title: "TITLE",
      recordedAt: "RECORDED_AT",
      rating: "RATING",
    };
    return map[this] ?? "TITLE";
  }

  toDisplayString() {
    final Map<MediaSortingType, String> map = {
      title: "Tytuł",
      recordedAt: "Nagrano dnia",
      rating: "Ocena",
    };
    return map[this] ?? "Tytuł";
  }
}
