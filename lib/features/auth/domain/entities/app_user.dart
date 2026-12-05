import 'user_role.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.birthDate,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final DateTime? birthDate;

  /// Edad calculada a partir de la fecha de nacimiento (si existe).
  int? ageAt(DateTime now) {
    final birth = birthDate;
    if (birth == null) return null;
    var age = now.year - birth.year;
    final hadBirthday = now.month > birth.month ||
        (now.month == birth.month && now.day >= birth.day);
    if (!hadBirthday) age--;
    return age;
  }

  AppUser copyWith({String? name}) => AppUser(
        id: id,
        name: name ?? this.name,
        email: email,
        role: role,
        birthDate: birthDate,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role.name,
        'birthDate': birthDate?.toIso8601String(),
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: '${json['id']}',
        name: '${json['name']}',
        email: '${json['email']}',
        role: UserRole.fromName(json['role']),
        birthDate: json['birthDate'] is String
            ? DateTime.tryParse(json['birthDate'] as String)
            : null,
      );
}
