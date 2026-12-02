import 'package:boundingbox/api/models/response/user_response.dart';
import 'package:boundingbox/models/user_status.dart';

class User {
  final int id;
  final String username;
  final String email;
  final UserStatus state;
  final DateTime createdAt;
  final DateTime? deletedAt;

  const User({
    required this.id,
    required this.username,
    required this.email,
    required this.state,
    required this.createdAt,
    this.deletedAt,
  });
  User.fromResponse(UserResponse response)
      : id = response.id,
        username = response.username,
        email = response.email,
        state = response.state,
        createdAt = response.createdAt,
        deletedAt = response.deletedAt;
}