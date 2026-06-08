import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'location_service.dart';

class LiveTrackingService extends ChangeNotifier {
  static final LiveTrackingService _instance = LiveTrackingService._internal();
  factory LiveTrackingService() => _instance;
  LiveTrackingService._internal();

  Timer? _trackingTimer;
  StreamSubscription<DocumentSnapshot>? _alertSubscription;
  String? _activeAlertId;
  String? _activeUserId;

  bool get isTracking => _trackingTimer != null;
  String? get activeAlertId => _activeAlertId;

  // Start periodic tracking every 10 seconds
  void startTracking({
    required String alertId,
    required String userId,
    required String userName,
    String? userPhone,
  }) {
    // If already tracking for this alert/user, don't start another timer
    if (_trackingTimer != null) {
      if (_activeAlertId == alertId) return;
      stopTracking(); // Stop existing tracking before starting new
    }

    _activeAlertId = alertId;
    _activeUserId = userId;

    print("[LiveTrackingService] Starting tracking for alert: $alertId, user: $userId");

    // Perform an initial update immediately
    _updateLocation(alertId, userId, userName, userPhone);

    // Set up a timer to run every 10 seconds
    _trackingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _updateLocation(alertId, userId, userName, userPhone);
    });

    // Listen to the alert document. If status changes to resolved, stop tracking automatically
    _alertSubscription = FirebaseFirestore.instance
        .collection('sos_alerts')
        .doc(alertId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data();
        if (data != null && data['status'] == 'resolved') {
          print("[LiveTrackingService] Alert $alertId was resolved externally. Stopping local tracking timer.");
          stopTracking();
        }
      }
    });

    notifyListeners();
  }


  // Stop periodic tracking
  Future<void> stopTracking() async {
    _alertSubscription?.cancel();
    _alertSubscription = null;

    if (_trackingTimer == null) return;

    _trackingTimer?.cancel();
    _trackingTimer = null;

    final String? userId = _activeUserId;
    final String? alertId = _activeAlertId;

    _activeAlertId = null;
    _activeUserId = null;

    print("[LiveTrackingService] Stopped tracking for user: $userId");

    // Update status in live_locations to 'resolved' when tracking stops
    if (userId != null) {
      try {
        await FirebaseFirestore.instance.collection('live_locations').doc(userId).update({
          'status': 'resolved',
          'lastUpdated': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        print("[LiveTrackingService] Error resolving live location doc: $e");
      }
    }

    notifyListeners();
  }

  // Fetch current location and write to Firestore
  Future<void> _updateLocation(
    String alertId,
    String userId,
    String userName,
    String? userPhone,
  ) async {
    try {
      Position? position = await LocationService.getCurrentLocation();
      if (position == null) {
        position = await Geolocator.getLastKnownPosition();
      }

      if (position != null) {
        final double lat = position.latitude;
        final double lon = position.longitude;
        final String mapsUrl = 'https://www.google.com/maps/search/?api=1&query=$lat,$lon';

        print("[LiveTrackingService] Location fetched: $lat, $lon. Writing to Firestore...");

        final data = {
          'alertId': alertId,
          'userId': userId,
          'userName': userName,
          'userPhone': userPhone,
          'latitude': lat,
          'longitude': lon,
          'lastUpdated': FieldValue.serverTimestamp(),
          'status': 'active',
        };

        // 1. Update the 'live_locations' document for this user
        await FirebaseFirestore.instance
            .collection('live_locations')
            .doc(userId)
            .set(data, SetOptions(merge: true));

        // 2. Also update the coordinates and maps link in the main alert document so that
        // any stream monitoring the alert gets the updated coordinates in real-time.
        await FirebaseFirestore.instance
            .collection('sos_alerts')
            .doc(alertId)
            .update({
              'latitude': lat,
              'longitude': lon,
              'mapsLink': mapsUrl,
            });

        print("[LiveTrackingService] Firestore update successful.");
      } else {
        print("[LiveTrackingService] Could not fetch position (null).");
      }
    } catch (e) {
      print("[LiveTrackingService] Error updating live location: $e");
    }
  }
}
