class UserModel {
  final String uid;
  final String nama;
  final String email;
  final String role;
  final String asalSekolah;

  UserModel({
    required this.uid,
    required this.nama,
    required this.email,
    required this.role,
    required this.asalSekolah,
  });

  factory UserModel.fromFirestore(Map<String, dynamic> data, String uid) {
    return UserModel(
      uid: uid,
      nama: (data['nama'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      role: (data['role'] ?? 'pkl').toString(),
      asalSekolah: (data['asalSekolah'] ?? '-').toString(),
    );
  }
}
