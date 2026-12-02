import 'package:json_annotation/json_annotation.dart';

enum SortingTypeMedia {
  title;

  static SortingTypeMedia fromString(String value) {
    return SortingTypeMedia.values.firstWhere(
      (status) => status.name.toLowerCase() == value.toLowerCase(),
      orElse: () => throw ArgumentError('Unknown SortingTypeMedia: $value'),
    );
  }
}

class AnalysisStatusConverter
    implements JsonConverter<SortingTypeMedia, String> {
  const AnalysisStatusConverter();

  @override
  SortingTypeMedia fromJson(String json) {
    return SortingTypeMedia.fromString(json);
  }

  @override
  String toJson(SortingTypeMedia object) {
    return object.name;
  }
}
