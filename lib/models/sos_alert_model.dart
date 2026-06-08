import 'package:cloud_firestore/cloud_firestore.dart';

class SOSAlertModel {
  final String id;
  final String userId;
  final String userName;
  final String? userPhone;
  final double latitude;
  final double longitude;
  final String mapsLink;
  final DateTime timestamp;
  final String status;

  SOSAlertModel({
    required this.id,
    required this.userId,
    required this.userName,
    this.userPhone,
    required this.latitude,
    required this.longitude,
    required this.mapsLink,
    required this.timestamp,
    required this.status,
  });

  factory SOSAlertModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SOSAlertModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? 'Anonymous',
      userPhone: data['userPhone'],
      latitude: (data['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (data['longitude'] as num?)?.toDouble() ?? 0.0,
      mapsLink: data['mapsLink'] ?? '',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status'] ?? 'active',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userName': userName,
      'userPhone': userPhone,
      'latitude': latitude,
      'longitude': longitude,
      'mapsLink': mapsLink,
      'timestamp': FieldValue.serverTimestamp(),
      'status': status,
    };
  }
}

