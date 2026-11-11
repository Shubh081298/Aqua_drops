import 'package:cloud_firestore/cloud_firestore.dart';
import '../app_constants.dart';

enum UserRole {
  superAdmin,
  owner;

  factory UserRole.fromString(String value) {
    return switch (value) {
      AppConstants.roleSuperAdmin => UserRole.superAdmin,
      AppConstants.roleOwner      => UserRole.owner,
      _                           => UserRole.owner, // safe fallback
    };
  }

  String get value => switch (this) {
    UserRole.superAdmin => AppConstants.roleSuperAdmin,
    UserRole.owner      => AppConstants.roleOwner,
  };

  bool get isSuperAdmin => this == UserRole.superAdmin;
  bool get isOwner      => this == UserRole.owner;
}

class UserModel {
  const UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.phone,
    this.language = 'en',
  });

  final String   uid;
  final String   name;
  final String   email;
  final UserRole role;
  final String   status;
  final String?  phone;
  final String   language;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isActive => status == AppConstants.statusActive;

  factory UserModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data()!;
    return UserModel(
      uid:       doc.id,
      name:      d['name']     as String? ?? '',
      email:     d['email']    as String? ?? '',
      role:      UserRole.fromString(d['role'] as String? ?? AppConstants.roleOwner),
      status:    d['status']   as String? ?? AppConstants.statusActive,
      phone:     d['phone']    as String?,
      language:  d['language'] as String? ?? 'en',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'name':      name,
    'email':     email,
    'role':      role.value,
    'status':    status,
    'phone':     phone,
    'language':  language,
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
