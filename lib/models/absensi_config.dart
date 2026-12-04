/// Aturan jam absensi yang dipakai dashboard pembimbing (zona waktu WIB).
class AbsensiConfig {
  static const sesiMulai = Duration(hours: 7, minutes: 30);
  static const batasTepatWaktu = Duration(hours: 8, minutes: 20);
  static const sesiSelesai = Duration(hours: 9);

  static const geofenceNama = 'UNJANI Kampus Cimahi';
  static const geofenceRadiusMeter = 100;
  static const toleransiGpsMeter = 5;

  static String sesiLabel() => 'Sesi Pagi: 07:30 - 09:00 WIB';
}

/// Konversi waktu ke wall-clock WIB (UTC+7) tanpa bergantung zona perangkat.
/// Hasilnya adalah DateTime UTC yang field jam/tanggalnya sudah berupa WIB.
class Wib {
  static DateTime from(DateTime t) => t.toUtc().add(const Duration(hours: 7));
  static DateTime now() => from(DateTime.now());

  static Duration timeOfDay(DateTime wib) =>
      Duration(hours: wib.hour, minutes: wib.minute, seconds: wib.second);

  static DateTime dateOnly(DateTime wib) =>
      DateTime.utc(wib.year, wib.month, wib.day);

  /// Awal hari WIB (00:00 WIB) sebagai instan nyata, untuk query Firestore.
  static DateTime startOfDayInstant(DateTime wibDate) =>
      DateTime.utc(wibDate.year, wibDate.month, wibDate.day)
          .subtract(const Duration(hours: 7));

  static String hhmm(DateTime wib) =>
      '${wib.hour.toString().padLeft(2, '0')}:${wib.minute.toString().padLeft(2, '0')}';

  static bool isLate(DateTime wib) =>
      timeOfDay(wib) > AbsensiConfig.batasTepatWaktu;

  static int lateMinutes(DateTime wib) {
    final diff = timeOfDay(wib) - AbsensiConfig.batasTepatWaktu;
    return diff.isNegative ? 0 : diff.inMinutes;
  }

  static const hariPendek = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  static const hariPanjang = [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'
  ];
  static const bulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli',
    'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

  static String tanggalPanjang(DateTime wib) =>
      '${hariPanjang[wib.weekday - 1]}, ${wib.day} ${bulan[wib.month - 1]} ${wib.year}';
}
