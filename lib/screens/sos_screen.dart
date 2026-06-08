import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/sos_service.dart';
import '../services/voice_activation_service.dart';
import '../services/live_tracking_service.dart';
import 'live_map_screen.dart';

class SOSScreen extends StatefulWidget {
  const SOSScreen({super.key});

  @override
  State<SOSScreen> createState() => _SOSScreenState();
}

class _SOSScreenState extends State<SOSScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _pulseController;
  bool _isSendingSOS = false;
  bool _isAccessibilityEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _checkAccessibilityStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAccessibilityStatus();
    }
  }

  Future<void> _checkAccessibilityStatus() async {
    try {
      const channel = MethodChannel('com.example.womensafetyapp/call');
      final bool enabled = await channel.invokeMethod<bool>('isAccessibilityServiceEnabled') ?? false;
      if (mounted) {
        setState(() {
          _isAccessibilityEnabled = enabled;
        });
      }
    } catch (e) {
      print("Error checking accessibility status: $e");
    }
  }

  Future<void> _requestAccessibilitySettings() async {
    try {
      const channel = MethodChannel('com.example.womensafetyapp/call');
      await channel.invokeMethod('openAccessibilitySettings');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Could not open settings: $e")),
      );
    }
  }

  Widget _buildAccessibilityBanner() {
    if (_isAccessibilityEnabled) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green[200]!),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Volume Key Trigger is Active. You can trigger SOS from lock screen/background.",
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: Colors.green[800],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.amber[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.amber[300]!),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.amber[800]),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Volume Key Trigger is Inactive",
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.amber[900],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              "To trigger SOS when the app is closed, you must enable the service in settings.",
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: Colors.amber[800],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: ElevatedButton(
                onPressed: _requestAccessibilitySettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber[800],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: Text(
                  "Enable in Settings",
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildVoiceActivationBanner() {
    return ListenableBuilder(
      listenable: VoiceActivationService(),
      builder: (context, child) {
        final voiceService = VoiceActivationService();
        final bool isListening = voiceService.isListening;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isListening ? Colors.pink[50] : Colors.blueGrey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isListening ? Colors.pink[200]! : Colors.blueGrey[200]!),
          ),
          child: Row(
            children: [
              Icon(
                isListening ? Icons.mic : Icons.mic_off,
                color: isListening ? Colors.pink : Colors.blueGrey,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isListening ? "Voice Activated SOS is Active" : "Voice Activated SOS is Inactive",
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: isListening ? Colors.pink[900] : Colors.blueGrey[900],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      isListening
                          ? "Listening for: 'Help Me', 'Emergency', 'Save Me', 'SOS'"
                          : "Voice command triggering is currently inactive.",
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: isListening ? Colors.pink[700] : Colors.blueGrey[700],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLiveMapButton() {
    return ListenableBuilder(
      listenable: LiveTrackingService(),
      builder: (context, child) {
        final trackingService = LiveTrackingService();
        final bool isTracking = trackingService.isTracking;
        final String? alertId = trackingService.activeAlertId;

        if (!isTracking || alertId == null) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 8),
          child: ElevatedButton.icon(
            onPressed: () {
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LiveMapScreen(
                      alertId: alertId,
                      userId: user.uid,
                      isAdmin: false,
                    ),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.pink,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 2,
            ),
            icon: const Icon(Icons.map, size: 18, color: Colors.white),
            label: Text(
              "View Live Safety Map",
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        );
      },
    );
  }


  // Trigger SOS alert
  Future<void> _handleSOS() async {
    setState(() => _isSendingSOS = true);
    
    try {
      final result = await SOSService.triggerSOS();
      final double lat = result['latitude'];
      final double lon = result['longitude'];
      final List<Map<String, String>> contacts = List<Map<String, String>>.from(result['contacts']);
      
      setState(() => _isSendingSOS = false);

      // Show alert success bottom sheet
      _showSOSSuccessSheet(lat, lon, contacts);

      // Dial the emergency contact immediately
      await SOSService.makePhoneCall("6379149079");

    } catch (e) {
      setState(() => _isSendingSOS = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error triggering SOS: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Show Bottom Sheet after SOS is triggered
  void _showSOSSuccessSheet(double lat, double lon, List<Map<String, String>> contacts) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 50,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.green, size: 30),
                  const SizedBox(width: 10),
                  Text(
                    "SOS Alert Logged!",
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                "Your location has been stored in Firestore and shared with emergency responders.",
                style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 14),
              ),
              const SizedBox(height: 16),
              
              // Coordinates Display
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on, color: Colors.red),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Current Location",
                          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        Text(
                          "Lat: ${lat.toStringAsFixed(5)}, Lon: ${lon.toStringAsFixed(5)}",
                          style: GoogleFonts.poppins(fontSize: 13),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              
              // Contacts List and Quick Send SMS Option
              Text(
                "Send Location SMS to Contacts",
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
              const SizedBox(height: 10),
              if (contacts.isEmpty)
                Text(
                  "No emergency contacts saved. Please go to the 'Contacts' tab to add trusted contacts.",
                  style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 13),
                )
              else
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: contacts.length,
                    itemBuilder: (context, index) {
                      final contact = contacts[index];
                      final String name = contact['name'] ?? '';
                      final String phone = contact['phone'] ?? '';
                      
                      return Container(
                        width: 140,
                        margin: const EdgeInsets.only(right: 12, bottom: 8, top: 4),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.pink.withOpacity(0.15)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.pink.withOpacity(0.04),
                              blurRadius: 5,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: Colors.pink[50],
                              child: Text(
                                name.isNotEmpty ? name[0].toUpperCase() : "?",
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.pink,
                                ),
                              ),
                            ),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => SOSService.sendEmergencySMS(phone, lat, lon),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.pink,
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              icon: const Icon(Icons.message, size: 12, color: Colors.white),
                              label: Text(
                                "Send SMS",
                                style: GoogleFonts.poppins(fontSize: 10, color: Colors.white),
                              ),
                            )
                          ],
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 20),
              
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: BorderSide(color: Colors.grey[400]!),
                  ),
                  child: Text(
                    "Dismiss",
                    style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.pink[50]!, Colors.white],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Status/Instruction header
              Text(
                "EMERGENCY HELP",
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: Colors.red[800],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Are you in danger?",
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[900],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Pressing the SOS button triggers a phone call to the Police, uploads your GPS coordinates, and alerts your emergency contacts.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),
              _buildAccessibilityBanner(),
              const SizedBox(height: 12),
              _buildVoiceActivationBanner(),
              const SizedBox(height: 12),
              _buildLiveMapButton(),
              const SizedBox(height: 20),

  
              // Pulsing SOS Button
              Stack(
                alignment: Alignment.center,
                children: [
                  // Pulse Animation Ring 1
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Container(
                        width: 180 + (_pulseController.value * 100),
                        height: 180 + (_pulseController.value * 100),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.red.withOpacity(0.2 * (1.0 - _pulseController.value)),
                        ),
                      );
                    },
                  ),
                  // Pulse Animation Ring 2
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Container(
                        width: 220 + (_pulseController.value * 60),
                        height: 220 + (_pulseController.value * 60),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.red.withOpacity(0.1 * (1.0 - _pulseController.value)),
                        ),
                      );
                    },
                  ),
                  // Main Button Action
                  GestureDetector(
                    onTap: _isSendingSOS ? null : _handleSOS,
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE53935), Color(0xFFD81B60)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.withOpacity(0.4),
                            blurRadius: 20,
                            spreadRadius: 5,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Center(
                        child: _isSendingSOS
                            ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 4)
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.notifications_active, color: Colors.white, size: 40),
                                  const SizedBox(height: 8),
                                  Text(
                                    "SOS",
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  Text(
                                    "TAP TO SEND",
                                    style: GoogleFonts.poppins(
                                      color: Colors.white70,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
  
              const SizedBox(height: 50),
  
              // Quick Call Police bar
              InkWell(
                onTap: () => SOSService.makePhoneCall("100"),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.red.withOpacity(0.2)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.local_police, color: Colors.red),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Direct Police Call",
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Colors.grey[800],
                              ),
                            ),
                            Text(
                              "Press to dial '100' directly",
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.grey),
                    ],
                  ),
                ),
              ),
  
              const SizedBox(height: 20),
              
              // Location sharing indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.gps_fixed, size: 16, color: Colors.pink[300]),
                  const SizedBox(width: 8),
                  Text(
                    "GPS location tracking active",
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[500],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
