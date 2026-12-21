import 'package:boundingbox/api/models/response/registration_rating_response.dart';
import 'package:json_annotation/json_annotation.dart';

part 'media_item_edit_request.g.dart';

@JsonSerializable()
class MediaItemEditRequest {
  final String fileName;
  final double? latitude;
  final double? longitude;
  final DateTime? recordedAt;
  final String? comment;
  final List<String> registrations;
  final List<String> removedRegistrations;
  final List<RegistrationRatingResponse> ratings;

  MediaItemEditRequest({
    required this.fileName,
    this.latitude,
    this.longitude,
    this.recordedAt,
    this.comment,
    required this.registrations,
    required this.removedRegistrations,
    required this.ratings,
  });

  factory MediaItemEditRequest.fromJson(Map<String, dynamic> json) =>
      _$MediaItemEditRequestFromJson(json);
  Map<String, dynamic> toJson() => _$MediaItemEditRequestToJson(this);
}
