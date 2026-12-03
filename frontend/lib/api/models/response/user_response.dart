import 'package:boundingbox/models/user_status.dart';
import 'package:json_annotation/json_annotation.dart';

part 'user_response.g.dart';

@JsonSerializable()
class UserResponse {
  final int id;
  final String username;
  final String email;
  @UserStatusConverter()
  final UserStatus state;
  final DateTime createdAt;
  final DateTime? deletedAt;

  UserResponse({
    required this.id,
    required this.username,
    required this.email,
    required this.state,
    required this.createdAt,
    this.deletedAt,
  });

  factory UserResponse.fromJson(Map<String, dynamic> json) =>
      _$UserResponseFromJson(json);
  Map<String, dynamic> toJson() => _$UserResponseToJson(this);
}
