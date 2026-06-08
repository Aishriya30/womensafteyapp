import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'sos_screen.dart';
import 'contacts_screen.dart';
import 'profile_screen.dart';
import '../services/auth_provider.dart';
import '../services/sos_service.dart';
import '../services/voice_activation_service.dart';
import '../app.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  int _tapCount = 0;
  DateTime? _lastTapTime;
  bool _isGlobalSendingSOS = false;

  final List<Widget> _tabs = const [
    SOSScreen(),
    ContactsScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // Register method call handler to trigger SOS from VolumeKeyAccessibilityService
    const MethodChannel('com.example.womensafetyapp/call').setMethodCallHandler((call) async {
      if (call.method == 'triggerSOSFromNative') {
        _triggerGlobalSOS();
      }
    });
    // Check if the app was launched from the background via Volume key trigger
    _checkNativeSOSLaunch();

    // Initialize Voice Activated SOS
    VoiceActivationService().initialize(() {
      _triggerGlobalSOS();
    }).then((success) {
      if (success) {
        VoiceActivationService().startListening();
      }
    });
  }


  @override
  void dispose() {
    const MethodChannel('com.example.womensafetyapp/call').setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _checkNativeSOSLaunch() async {
    try {
      const channel = MethodChannel('com.example.womensafetyapp/call');
      final bool trigger = await channel.invokeMethod<bool>('checkTriggerSOS') ?? false;
      if (trigger && mounted) {
        _triggerGlobalSOS();
      }
    } catch (e) {
      print("Error checking native SOS launch: $e");
    }
  }

  void _handleGlobalTap() {
    final now = DateTime.now();
    if (_lastTapTime == null || now.difference(_lastTapTime!) > const Duration(milliseconds: 600)) {
      _tapCount = 1;
    } else {
      _tapCount++;
    }
    _lastTapTime = now;

    if (_tapCount >= 3) {
      _tapCount = 0;
      _lastTapTime = null;
      _triggerGlobalSOS();
    }
  }

  Future<void> _triggerGlobalSOS() async {
    if (_isGlobalSendingSOS) return;
    setState(() {
      _isGlobalSendingSOS = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
            ),
            const SizedBox(width: 15),
            Text(
              "Triple-tap detected! Triggering SOS...",
              style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
            ),
          ],
        ),
        backgroundColor: Colors.red[800],
        duration: const Duration(seconds: 4),
      ),
    );

    try {
      final result = await SOSService.triggerSOS();
      final double lat = result['latitude'];
      final double lon = result['longitude'];
      final List<Map<String, String>> contacts = List<Map<String, String>>.from(result['contacts']);

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        _showSOSTriggeredSheet(lat, lon, contacts);
      }

      await SOSService.makePhoneCall("6379149079");
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Global SOS trigger failed: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGlobalSendingSOS = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _handleGlobalTap(),
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              const Icon(Icons.security, color: Colors.white),
              const SizedBox(width: 10),
              Text(
                "Shield Safety",
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          backgroundColor: Colors.pink,
          elevation: 0,
          actions: [
            // Logout button
            IconButton(
              tooltip: "Logout",
              icon: const Icon(Icons.logout, color: Colors.white),
              onPressed: () async {
                _showLogoutConfirmation(context);
              },
            ),
          ],
        ),
        body: _tabs[_currentIndex],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          selectedItemColor: Colors.pink,
          unselectedItemColor: Colors.grey,
          selectedLabelStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12),
          unselectedLabelStyle: GoogleFonts.poppins(fontSize: 12),
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.warning_amber_rounded),
              activeIcon: Icon(Icons.warning),
              label: 'SOS Alert',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.contact_phone_outlined),
              activeIcon: Icon(Icons.contact_phone),
              label: 'Contacts',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          "Log Out",
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: Text(
          "Are you sure you want to log out of Shield Safety?",
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text("Cancel", style: GoogleFonts.poppins(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext); // Close dialog
              await VoiceActivationService().stopListening();
              await Provider.of<AuthProvider>(context, listen: false).logout();
              if (context.mounted) {

                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const AuthGate()),
                  (route) => false,
                );
              }
            },
            child: Text("Log Out", style: GoogleFonts.poppins(color: Colors.pink, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showSOSTriggeredSheet(double lat, double lon, List<Map<String, String>> contacts) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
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
                  const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 30),
                  const SizedBox(width: 10),
                  Text(
                    "Shake SOS Triggered!",
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.red[800],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                "Your location has been stored in Firestore and shared with emergency responders. Direct call is being placed.",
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
                    itemBuilder: (listViewContext, index) {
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
                  onPressed: () => Navigator.pop(sheetContext),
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
}
