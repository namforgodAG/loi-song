import 'package:flutter/foundation.dart';

/// Vai trò cơ bản trong hội thánh.
enum UserRole {
  member('Thành viên', 'Đọc sách, tham gia nhóm nhỏ và cầu thay'),
  leader('Trưởng nhóm', 'Quản lý bài học, thảo luận và lời cầu thay của nhóm'),
  admin('Quản trị viên', 'Quản lý toàn bộ thư viện, nhóm nhỏ và phân quyền');

  const UserRole(this.label, this.description);
  final String label;
  final String description;

  bool get canModerate => this == UserRole.leader || this == UserRole.admin;
}

/// Phương thức đăng nhập đơn giản.
enum AuthProviderType {
  google('Google'),
  apple('Apple'),
  email('Email');

  const AuthProviderType(this.label);
  final String label;
}

@immutable
class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.email,
    required this.role,
    required this.provider,
    required this.groupIds,
  });

  final String id;
  final String displayName;
  final String email;
  final UserRole role;
  final AuthProviderType provider;
  final List<String> groupIds;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }

  UserProfile copyWith({
    String? displayName,
    String? email,
    UserRole? role,
    AuthProviderType? provider,
    List<String>? groupIds,
  }) {
    return UserProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      role: role ?? this.role,
      provider: provider ?? this.provider,
      groupIds: groupIds ?? this.groupIds,
    );
  }
}

extension on String {
  String get characters => this;
  String get first => isEmpty ? '' : this[0];
}
