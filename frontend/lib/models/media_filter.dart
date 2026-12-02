import 'package:boundingbox/models/location_point.dart';

class MediaFilter {
  final String? sorting;
  final bool sortingDescending;
  final String? searchTitle;
  final String? searchUsername;
  final LocationPoint? locationPoint;
  final double radiusKm;
  final DateTime? recordedFrom;
  final DateTime? recordedTo;

  const MediaFilter({
    this.sorting,
    this.sortingDescending = false,
    this.searchTitle,
    this.searchUsername,
    this.locationPoint,
    this.radiusKm = 5,
    this.recordedFrom,
    this.recordedTo,
  });
}
