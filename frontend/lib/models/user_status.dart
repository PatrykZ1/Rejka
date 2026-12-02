import 'package:json_annotation/json_annotation.dart';

enum UserStatus {
  active,
  admin,
  blocked,
  deleted;

  static UserStatus fromString(String value) {
    return UserStatus.values.firstWhere(
          (status) => status.name.toLowerCase() == value.toLowerCase(),
      orElse: () => throw ArgumentError('Unknown UserStatus: $value'),
    );
  }
}

class UserStatusConverter implements JsonConverter<UserStatus, String> {
  const UserStatusConverter();

  @override
  UserStatus fromJson(String json) {
    return UserStatus.fromString(json);
  }

  @override
  String toJson(UserStatus object) {
    return object.name;
  }
}
