class SessionUser {
  const SessionUser({this.id, required this.email, this.name, this.role = 'customer'});

  final int? id;
  final String email;
  final String? name;
  final String role;

  bool get isStaff => role == 'admin' || role == 'finance';

  factory SessionUser.fromJson(Map<String, dynamic> j) => SessionUser(
        id: (j['id'] as num?)?.toInt(),
        email: j['email'] as String,
        name: j['name'] as String?,
        role: (j['role'] ?? 'customer') as String,
      );

  Map<String, dynamic> toJson() => {'id': id, 'email': email, 'name': name, 'role': role};
}
