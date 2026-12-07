import 'package:json_annotation/json_annotation.dart';

enum AnalysisStatus {
  notRequested,
  pending,
  processing,
  completed,
  failed;

  static AnalysisStatus fromString(String value) {
    return AnalysisStatus.values.firstWhere(
      (status) => status.name.toLowerCase() == value.toLowerCase(),
      orElse: () => throw ArgumentError('Unknown AnalysisStatus: $value'),
    );
  }
}

class AnalysisStatusConverter implements JsonConverter<AnalysisStatus, String> {
  const AnalysisStatusConverter();

  @override
  AnalysisStatus fromJson(String json) {
    return AnalysisStatus.fromString(json);
  }

  @override
  String toJson(AnalysisStatus object) {
    return object.name;
  }
}
