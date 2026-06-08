import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';

class VoiceActivationService extends ChangeNotifier {
  static final VoiceActivationService _instance = VoiceActivationService._internal();
  factory VoiceActivationService() => _instance;
  VoiceActivationService._internal();

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _isInitialized = false;
  String _lastWords = '';
  VoidCallback? _onTriggerSOS;

  bool get isListening => _isListening;
  String get lastWords => _lastWords;
  bool get isInitialized => _isInitialized;

  final List<String> _emergencyCommands = [
    "help me",
    "emergency",
    "save me",
    "sos"
  ];

  Future<bool> initialize(VoidCallback onTriggerSOS) async {
    _onTriggerSOS = onTriggerSOS;
    if (_isInitialized) {
      print("[VoiceActivationService] Already initialized.");
      return true;
    }

    try {
      // Request microphone permission
      var status = await Permission.microphone.status;
      if (status.isDenied) {
        status = await Permission.microphone.request();
      }

      if (!status.isGranted) {
        print("[VoiceActivationService] Microphone permission denied.");
        return false;
      }

      _isInitialized = await _speech.initialize(
        onStatus: (status) {
          print("[VoiceActivationService] Status: $status");
          if (status == 'done' || status == 'notListening') {
            _isListening = false;
            notifyListeners();
            // Automatically restart listening for continuous operation
            if (_isInitialized) {
              _startListening();
            }
          }
        },
        onError: (errorNotification) {
          print("[VoiceActivationService] Error: ${errorNotification.errorMsg}");
          _isListening = false;
          notifyListeners();
          // Automatically restart listening on error (e.g. timeout)
          if (_isInitialized) {
            Future.delayed(const Duration(seconds: 1), () {
              _startListening();
            });
          }
        },
      );
      print("[VoiceActivationService] Initialization result: $_isInitialized");
      return _isInitialized;
    } catch (e) {
      print("[VoiceActivationService] Error during initialization: $e");
      return false;
    }
  }

  Future<void> startListening() async {
    if (!_isInitialized) {
      print("[VoiceActivationService] Cannot start, not initialized.");
      return;
    }
    await _startListening();
  }

  Future<void> _startListening() async {
    if (_isListening) return;

    try {
      _isListening = true;
      notifyListeners();
      await _speech.listen(
        onResult: (result) {
          _lastWords = result.recognizedWords.toLowerCase();
          print("[VoiceActivationService] Recognized: $_lastWords");
          notifyListeners();
          
          // Check for emergency commands
          for (var command in _emergencyCommands) {
            if (_lastWords.contains(command)) {
              print("[VoiceActivationService] Predefined command detected: '$command'. Triggering SOS!");
              _triggerSOS();
              break;
            }
          }
        },
        listenOptions: stt.SpeechListenOptions(
          cancelOnError: false,
          partialResults: true,
          listenFor: const Duration(minutes: 10),
          pauseFor: const Duration(seconds: 10),
        ),
      );
    } catch (e) {
      print("[VoiceActivationService] Error starting listen: $e");
      _isListening = false;
      notifyListeners();
    }
  }

  Future<void> stopListening() async {
    if (!_isListening) return;
    _isListening = false;
    await _speech.stop();
    notifyListeners();
  }

  void _triggerSOS() {
    if (_onTriggerSOS != null) {
      _onTriggerSOS!();
    }
  }
}
