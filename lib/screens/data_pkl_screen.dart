import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'tambah_pkl_screen.dart';

class DataPklScreen extends StatefulWidget {
  const DataPklScreen({super.key});

  @override
  State<DataPklScreen> createState() => _DataPklScreenState();
}

class _DataPklScreenState extends State<DataPklScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Data Peserta PKL'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.darkText,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TambahPklScreen()),
        ),
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Tambah Peserta'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
            child: TextField(
              controller: _searchController,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Cari nama atau asal sekolah',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('role', isEqualTo: 'pkl')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Data belum dapat dimuat',
                    message:
                        'Periksa koneksi internet dan aturan akses Firestore.',
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primaryGreen),
                  );
                }

                final docs = snapshot.data?.docs ?? [];
                final filtered = docs.where((doc) {
                  final data = doc.data();
                  final nama = (data['nama'] ?? data['name'] ?? '')
                      .toString()
                      .toLowerCase();
                  final sekolah =
                      (data['asalSekolah'] ?? '').toString().toLowerCase();
                  return nama.contains(_query) || sekolah.contains(_query);
                }).toList()
                  ..sort((a, b) {
                    final an =
                        (a.data()['nama'] ?? a.data()['name'] ?? '').toString();
                    final bn =
                        (b.data()['nama'] ?? b.data()['name'] ?? '').toString();
                    return an.toLowerCase().compareTo(bn.toLowerCase());
                  });

                if (filtered.isEmpty) {
                  return _EmptyState(
                    icon: Icons.groups_2_outlined,
                    title: _query.isEmpty
                        ? 'Belum ada peserta PKL'
                        : 'Peserta tidak ditemukan',
                    message: _query.isEmpty
                        ? 'Tambahkan peserta PKL agar data mereka muncul di sini.'
                        : 'Coba gunakan kata kunci nama atau sekolah yang berbeda.',
                    action: _query.isEmpty
                        ? TextButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const TambahPklScreen()),
                            ),
                            icon: const Icon(Icons.add),
                            label: const Text('Tambah peserta pertama'),
                          )
                        : null,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 100),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final data = filtered[index].data();
                    final nama = (data['nama'] ?? data['name'] ?? 'Peserta PKL')
                        .toString();
                    final sekolah = (data['asalSekolah'] ?? '-').toString();
                    final email = (data['email'] ?? '').toString();
                    final initials = nama.trim().isEmpty
                        ? 'P'
                        : nama
                            .trim()
                            .split(RegExp(r'\s+'))
                            .take(2)
                            .map((e) => e[0])
                            .join()
                            .toUpperCase();

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: AppShadow.soft,
                        border: Border.all(
                            color:
                                AppColors.forestGreen.withValues(alpha: .06)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: AppColors.lightGreen,
                            child: Text(
                              initials,
                              style: const TextStyle(
                                color: AppColors.forestGreen,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  nama,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.darkText,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  sekolah,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.secondaryText,
                                    fontSize: 12,
                                  ),
                                ),
                                if (email.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.secondaryText,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.lightGreen,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'PKL',
                              style: TextStyle(
                                color: AppColors.forestGreen,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: AppColors.lightGreen,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primaryGreen, size: 34),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.secondaryText, fontSize: 12)),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      ),
    );
  }
}
