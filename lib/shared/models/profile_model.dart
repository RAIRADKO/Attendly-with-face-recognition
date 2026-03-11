/// Model representing a user profile from the `profiles` table.
class ProfileModel {
  final String id;
  final String fullName;
  final String employeeId;
  final String role;
  final String? department;
  final String? avatarUrl;
  final List<double>? faceEmbedding;
  final bool isActive;
  final DateTime? createdAt;

  ProfileModel({
    required this.id,
    required this.fullName,
    required this.employeeId,
    this.role = 'employee',
    this.department,
    this.avatarUrl,
    this.faceEmbedding,
    this.isActive = true,
    this.createdAt,
  });

  bool get isAdmin => role == 'admin';
  bool get hasFaceRegistered =>
      faceEmbedding != null && faceEmbedding!.isNotEmpty;

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      employeeId: json['employee_id'] as String,
      role: json['role'] as String? ?? 'employee',
      department: json['department'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      faceEmbedding: json['face_embedding'] != null
          ? List<double>.from(
              (json['face_embedding'] as List).map((e) => (e as num).toDouble()),
            )
          : null,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'employee_id': employeeId,
      'role': role,
      'department': department,
      'avatar_url': avatarUrl,
      'face_embedding': faceEmbedding,
      'is_active': isActive,
    };
  }

  ProfileModel copyWith({
    String? fullName,
    String? employeeId,
    String? role,
    String? department,
    String? avatarUrl,
    List<double>? faceEmbedding,
    bool? isActive,
  }) {
    return ProfileModel(
      id: id,
      fullName: fullName ?? this.fullName,
      employeeId: employeeId ?? this.employeeId,
      role: role ?? this.role,
      department: department ?? this.department,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      faceEmbedding: faceEmbedding ?? this.faceEmbedding,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }
}
