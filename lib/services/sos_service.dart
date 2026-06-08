import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:permission_handler/permission_handler.dart';
import 'location_service.dart';
import 'firestore_service.dart';
import 'live_tracking_service.dart';

class SOSService {
  static final FirestoreService _firestoreService = FirestoreService();
  static const MethodChannel _callChannel = MethodChannel('com.example.womensafetyapp/call');

  // Call emergency number using direct caller package, falling back to URL launcher
  static Future<void> makePhoneCall(String phoneNumber) async {
    try {
      // Request phone permission at runtime first
      var status = await Permission.phone.status;
      if (!status.isGranted) {
        status = await Permission.phone.request();
      }

      if (status.isGranted) {
        // Try custom direct call targeting default dialer package to bypass chooser
        final bool? success = await _callChannel.invokeMethod<bool>(
          'makeDirectCall',
          {'number': phoneNumber},
        );
        if (success == true) {
          print("Custom direct call to $phoneNumber initiated successfully.");
          return;
        }

        // Fallback to flutter_phone_direct_caller
        bool? res = await FlutterPhoneDirectCaller.callNumber(phoneNumber);
        if (res == true) {
          print("Direct call to $phoneNumber initiated successfully.");
          return;
        }
      } else {
        print("Phone permission not granted. Falling back to url_launcher.");
      }
    } catch (e) {
      print("Direct call failed: $e. Falling back to url_launcher.");
    }

    // Fallback: URL Launcher
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phoneNumber,
    );
    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      } else {
        await launchUrl(Uri.parse('tel:$phoneNumber'));
      }
    } catch (e) {
      print("Error calling $phoneNumber with url_launcher: $e");
      try {
        await launchUrl(Uri.parse('tel:$phoneNumber'));
      } catch (ex) {
        throw 'Could not launch call to $phoneNumber';
      }
    }
  }

  // Send SMS to emergency contacts
  static Future<void> sendEmergencySMS(String phoneNumber, double latitude, double longitude) async {
    final String mapsUrl = 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
    final String messageBody = 'EMERGENCY! I need help! My live location: $mapsUrl';
    
    final Uri smsUri = Uri(
      scheme: 'sms',
      path: phoneNumber,
      queryParameters: <String, String>{
        'body': messageBody,
      },
    );
    
    try {
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
      } else {
        final String encodedMsg = Uri.encodeComponent(messageBody);
        await launchUrl(Uri.parse('sms:$phoneNumber?body=$encodedMsg'));
      }
    } catch (e) {
      print("Error sending SMS to $phoneNumber: $e");
      try {
        final String encodedMsg = Uri.encodeComponent(messageBody);
        await launchUrl(Uri.parse('sms:$phoneNumber?body=$encodedMsg'));
      } catch (ex) {
        throw 'Could not launch SMS to $phoneNumber';
      }
    }
  }

  // Core SOS triggering function
  static Future<Map<String, dynamic>> triggerSOS() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("User not logged in");
    }

    // 1. Fetch location coordinates using Geolocator via LocationService
    Position? position;
    try {
      position = await LocationService.getCurrentLocation();
    } catch (e) {
      print("Failed to fetch GPS coordinates: $e");
      // Try to get last known as fallback
      position = await Geolocator.getLastKnownPosition();
    }

    final double lat = position?.latitude ?? 0.0;
    final double lon = position?.longitude ?? 0.0;
    final String mapsUrl = 'https://www.google.com/maps/search/?api=1&query=$lat,$lon';

    // 2. Fetch user name and phone number from Firestore users collection
    String userName = "User";
    String? userPhone;

    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (userDoc.exists) {
        final data = userDoc.data();
        if (data != null) {
          userName = data['name'] ?? 'User';
          userPhone = data['phone'];
        }
      }
    } catch (e) {
      print("Error fetching user profile from Firestore: $e");
    }

    // Fallbacks if Firestore lookup fails or values are empty
    if (userName == "User") {
      userName = user.displayName ?? user.email?.split('@')[0] ?? "User";
    }
    if (userPhone == null || userPhone.isEmpty) {
      userPhone = user.phoneNumber;
    }

    // 3. Immediately store the emergency alert in 'sos_alerts' collection in Firestore
    final alertRef = await _firestoreService.createSOSAlert(
      userId: user.uid,
      userName: userName,
      userPhone: userPhone,
      latitude: lat,
      longitude: lon,
      mapsLink: mapsUrl,
      status: 'active', // default status
    );

    // Start live location tracking
    LiveTrackingService().startTracking(
      alertId: alertRef.id,
      userId: user.uid,
      userName: userName,
      userPhone: userPhone,
    );

    // 4. Fetch user's saved emergency contacts
    final contacts = await _firestoreService.getUserContactsList(user.uid);
    final List<Map<String, String>> contactsList = contacts.map((c) {
      return {
        'name': c.name,
        'phone': c.phone,
      };
    }).toList();

    return {
      'latitude': lat,
      'longitude': lon,
      'contacts': contactsList,
      'alertId': alertRef.id,
    };
  }
}
