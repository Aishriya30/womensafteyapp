import 'dart:async';
import 'dart:math' as Math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/sos_service.dart';
import '../services/firestore_service.dart';

class LiveMapScreen extends StatefulWidget {
  final String alertId;
  final String userId;
  final bool isAdmin;

  const LiveMapScreen({
    super.key,
    required this.alertId,
    required this.userId,
    required this.isAdmin,
  });

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final MapController _mapController = MapController();
  final FirestoreService _firestoreService = FirestoreService();

  LatLng? _userPosition;
  bool _isFirstLoad = true;
  String _selectedDestinationName = '';
  double _nearestDistanceKm = 0.0;

  // Track map state markers and polylines
  final List<Marker> _markers = [];
  final List<Polyline> _polylines = [];

  // Helper to calculate distance in km (Haversine formula)
  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    var p = 0.017453292519943295; // Math.PI / 180
    var c = Math.cos;
    var a = 0.5 -
        c((lat2 - lat1) * p) / 2 +
        c(lat1 * p) * c(lat2 * p) * (1 - c((lon2 - lon1) * p)) / 2;
    return 12742 * Math.asin(Math.sqrt(a)); // 2 * R; R = 6371 km
  }

  // Generate mock nearby places based on user location
  List<Map<String, dynamic>> _getNearbyPlaces(double userLat, double userLng) {
    return [
      {
        'id': 'police_1',
        'name': 'District Police Headquarters',
        'type': 'police',
        'latitude': userLat + 0.0035,
        'longitude': userLng - 0.0042,
        'phone': '100',
      },
      {
        'id': 'police_2',
        'name': 'Sector-4 Police Post',
        'type': 'police',
        'latitude': userLat - 0.0028,
        'longitude': userLng + 0.0031,
        'phone': '100',
      },
      {
        'id': 'hospital_1',
        'name': 'Metro Emergency Hospital',
        'type': 'hospital',
        'latitude': userLat + 0.0051,
        'longitude': userLng + 0.0048,
        'phone': '108',
      },
      {
        'id': 'hospital_2',
        'name': 'City Care Medical Center',
        'type': 'hospital',
        'latitude': userLat - 0.0045,
        'longitude': userLng - 0.0052,
        'phone': '108',
      },
    ];
  }

  // Generate intermediate route coordinates for a turn-by-turn appearance
  List<LatLng> _generateRoutePoints(LatLng start, LatLng end) {
    // Create a mock grid-like path (simulating streets)
    double midLat = start.latitude + (end.latitude - start.latitude) * 0.65;
    double midLng = start.longitude + (end.longitude - start.longitude) * 0.35;

    return [
      start,
      LatLng(midLat, start.longitude),
      LatLng(midLat, midLng),
      LatLng(end.latitude, midLng),
      end,
    ];
  }

  // Show place details dialog
  void _showPlaceDetails(String name, String phone, double distanceKm) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              phone == '100' ? Icons.local_police : Icons.local_hospital,
              color: phone == '100' ? Colors.blue : Colors.red,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name,
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Text(
          "This safety point is ${(distanceKm * 1000).toStringAsFixed(0)}m away.\n\nPhone: $phone",
          style: GoogleFonts.poppins(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text("Close", style: GoogleFonts.poppins(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              SOSService.makePhoneCall(phone);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.pink,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.phone),
            label: Text("Call Now", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // Update map markers and polyline
  void _updateMapElements(double userLat, double userLng) {
    final userLatLng = LatLng(userLat, userLng);
    _userPosition = userLatLng;

    // 1. Clear previous elements
    _markers.clear();
    _polylines.clear();

    // 2. Add User Marker (Special Pink/Red styling)
    _markers.add(
      Marker(
        point: userLatLng,
        width: 80,
        height: 80,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(
                color: Colors.pink.withOpacity(0.3),
                shape: BoxShape.circle,
              ),
            ),
            Container(
              width: 25,
              height: 25,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            const Icon(
              Icons.my_location,
              color: Colors.pink,
              size: 22,
            ),
          ],
        ),
      ),
    );

    // 3. Get nearby places
    final places = _getNearbyPlaces(userLat, userLng);
    Map<String, dynamic>? closestPlace;
    double minDistance = double.infinity;

    for (var place in places) {
      final double lat = place['latitude'];
      final double lng = place['longitude'];
      final String type = place['type'];
      final String name = place['name'];
      final String phone = place['phone'];

      final distance = _calculateDistance(userLat, userLng, lat, lng);
      if (distance < minDistance) {
        minDistance = distance;
        closestPlace = place;
      }

      _markers.add(
        Marker(
          point: LatLng(lat, lng),
          width: 60,
          height: 60,
          child: GestureDetector(
            onTap: () => _showPlaceDetails(name, phone, distance),
            child: Icon(
              type == 'police' ? Icons.local_police : Icons.local_hospital,
              color: type == 'police' ? Colors.blue[700] : Colors.red[700],
              size: 36,
            ),
          ),
        ),
      );
    }

    // 4. If we found a closest place, draw route polyline to it
    if (closestPlace != null) {
      _selectedDestinationName = closestPlace['name'];
      _nearestDistanceKm = minDistance;

      final destinationLatLng = LatLng(closestPlace['latitude'], closestPlace['longitude']);
      final routePoints = _generateRoutePoints(userLatLng, destinationLatLng);

      _polylines.add(
        Polyline(
          points: routePoints,
          color: Colors.pink[400]!,
          strokeWidth: 6.0,
          borderColor: Colors.pink[700]!,
          borderStrokeWidth: 1.5,
        ),
      );
    }

    // 5. Recenter camera on first load
    if (_isFirstLoad) {
      _isFirstLoad = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _recenterCamera();
      });
    }
  }

  // Recenter camera on the user
  void _recenterCamera() {
    if (_userPosition == null) return;
    _mapController.move(_userPosition!, 15.0);
  }

  // Resolve alert directly (Admin only)
  Future<void> _resolveAlert() async {
    try {
      await _firestoreService.updateAlertStatus(widget.alertId, 'resolved');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Emergency Alert marked as RESOLVED. Tracking stopped."),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context); // Close map screen
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to resolve alert: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          widget.isAdmin ? "Emergency Live Tracking" : "Live Map & Safe Route",
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.pink.withOpacity(0.95),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('sos_alerts').doc(widget.alertId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}", style: GoogleFonts.poppins()));
          }

          if (snapshot.connectionState == ConnectionState.waiting && _isFirstLoad) {
            return const Center(child: CircularProgressIndicator(color: Colors.pink));
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(child: Text("Alert no longer active.", style: GoogleFonts.poppins()));
          }

          final alertData = snapshot.data!.data() as Map<String, dynamic>;
          final double userLat = (alertData['latitude'] as num).toDouble();
          final double userLng = (alertData['longitude'] as num).toDouble();
          final String status = alertData['status'] ?? 'active';

          // If resolved and user is viewing, show alert and close or show resolved state
          if (status == 'resolved' && !widget.isAdmin) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Responders resolved this emergency. Stay safe!"),
                  backgroundColor: Colors.green,
                ),
              );
              Navigator.pop(context);
            });
            return const SizedBox();
          }

          // Trigger map update logic
          _updateMapElements(userLat, userLng);

          return Stack(
            children: [
              // Google Maps View
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: LatLng(userLat, userLng),
                  initialZoom: 15.0,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}',
                    userAgentPackageName: 'com.example.womensafetyapp',
                  ),
                  PolylineLayer(
                    polylines: _polylines,
                  ),
                  MarkerLayer(
                    markers: _markers,
                  ),
                ],
              ),

              // Floating Action Buttons (Recenter)
              Positioned(
                right: 16,
                bottom: 230,
                child: FloatingActionButton(
                  onPressed: _recenterCamera,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.pink,
                  mini: true,
                  child: const Icon(Icons.my_location),
                ),
              ),

              // Bottom Overlay Details Card
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Alert Status Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.red,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "SOS ACTIVE - LIVE",
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red[800],
                                  fontSize: 12,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            "Updates every 10s",
                            style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[500]),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // User details
                      Text(
                        alertData['userName'] ?? 'User',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[900],
                        ),
                      ),
                      Text(
                        "Phone: ${alertData['userPhone'] ?? 'N/A'}",
                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600]),
                      ),
                      const Divider(height: 20),

                      // Safest Route Recommendation
                      Row(
                        children: [
                          Icon(Icons.directions_run, color: Colors.pink[400], size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[800]),
                                children: [
                                  const TextSpan(text: "Safest route suggested to: "),
                                  TextSpan(
                                    text: _selectedDestinationName,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  TextSpan(
                                    text: " (${(_nearestDistanceKm * 1000).toStringAsFixed(0)}m away)",
                                    style: TextStyle(color: Colors.pink[600], fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Actions Block
                      Row(
                        children: [
                          // Admin Resolve Button
                          if (widget.isAdmin)
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _resolveAlert,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green[600],
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: const Icon(Icons.check, size: 16),
                                label: Text(
                                  "Resolve",
                                  style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                              ),
                            )
                          else ...[
                            // User Quick Call Help
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => SOSService.makePhoneCall("100"),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red[700],
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: const Icon(Icons.local_police, size: 16),
                                label: Text(
                                  "Call Police",
                                  style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final url = Uri.parse(
                                      'google.navigation:q=$userLat,$userLng&mode=d');
                                  if (await canLaunchUrl(url)) {
                                    await launchUrl(url);
                                  } else {
                                    final fallbackUrl = Uri.parse(
                                        'https://www.google.com/maps/search/?api=1&query=$userLat,$userLng');
                                    await launchUrl(fallbackUrl);
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  side: BorderSide(color: Colors.pink[400]!),
                                  foregroundColor: Colors.pink[700],
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: const Icon(Icons.navigation, size: 16),
                                label: Text(
                                  "Navigate",
                                  style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ]
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
