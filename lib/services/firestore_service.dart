import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/contact_model.dart';
import '../models/sos_alert_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ==================== EMERGENCY CONTACTS ====================

  // Add a contact to the root 'emergency_contacts' collection
  Future<DocumentReference> addContact({
    required String userId,
    required String name,
    required String phone,
    required String relation,
  }) async {
    final contact = ContactModel(
      id: '',
      userId: userId,
      name: name,
      phone: phone,
      relation: relation,
      createdAt: DateTime.now(),
    );

    return await _db.collection('emergency_contacts').add(contact.toFirestore());
  }

  // Update an existing contact
  Future<void> updateContact({
    required String contactId,
    required String name,
    required String phone,
    required String relation,
  }) async {
    await _db.collection('emergency_contacts').doc(contactId).update({
      'name': name,
      'phone': phone,
      'relation': relation,
    });
  }

  // Delete a contact
  Future<void> deleteContact(String contactId) async {
    await _db.collection('emergency_contacts').doc(contactId).delete();
  }

  // Get stream of user's emergency contacts (Sorted in-memory to prevent composite index requirement)
  Stream<List<ContactModel>> getUserContactsStream(String userId) {
    return _db
        .collection('emergency_contacts')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => ContactModel.fromFirestore(doc))
              .toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }

  // Retrieve contacts once (helper for SOS messaging)
  Future<List<ContactModel>> getUserContactsList(String userId) async {
    final snapshot = await _db
        .collection('emergency_contacts')
        .where('userId', isEqualTo: userId)
        .get();

    final list = snapshot.docs.map((doc) => ContactModel.fromFirestore(doc)).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  // ==================== SOS ALERTS ====================

  // Save emergency SOS alert in Firestore
  Future<DocumentReference> createSOSAlert({
    required String userId,
    required String userName,
    String? userPhone,
    required double latitude,
    required double longitude,
    required String mapsLink,
    required String status,
  }) async {
    final alert = SOSAlertModel(
      id: '',
      userId: userId,
      userName: userName,
      userPhone: userPhone,
      latitude: latitude,
      longitude: longitude,
      mapsLink: mapsLink,
      timestamp: DateTime.now(),
      status: status,
    );

    return await _db.collection('sos_alerts').add(alert.toFirestore());
  }

  // Stream of all SOS alerts (for Police Panel / Admin Dashboard) sorted by timestamp descending
  Stream<List<SOSAlertModel>> getAllSOSAlertsStream() {
    return _db
        .collection('sos_alerts')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => SOSAlertModel.fromFirestore(doc))
            .toList());
  }

  // Update status of an SOS alert (e.g., resolve alert)
  Future<void> updateAlertStatus(String alertId, String status) async {
    await _db.collection('sos_alerts').doc(alertId).update({
      'status': status,
      'resolvedAt': FieldValue.serverTimestamp(),
    });
  }
}
