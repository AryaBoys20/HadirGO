import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceModel {
  final String id;
  final String uidPkl;
  final String namaPkl;
  final DateTime timestamp;

  AttendanceModel({
    required this.id,
    required this.uidPkl,
    required this.namaPkl,
    required this.timestamp,
  });

  factory AttendanceModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    final rawTimestamp = data['timestamp'];
    DateTime timestamp;
    if (rawTimestamp is Timestamp) {
      timestamp = rawTimestamp.toDate();
    } else if (rawTimestamp is DateTime) {
      timestamp = rawTimestamp;
    } else if (rawTimestamp is String) {
      timestamp = DateTime.tryParse(rawTimestamp) ?? DateTime.now();
    } else {
      timestamp = DateTime.now();
    }
    return AttendanceModel(
      id: doc.id,
      uidPkl: (data['uidPkl'] ?? '').toString(),
      namaPkl: (data['namaPkl'] ?? '').toString(),
      timestamp: timestamp,
    );
  }
}
