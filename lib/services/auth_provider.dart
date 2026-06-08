import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? _user;
  String? _userRole; // 'user' or 'admin'
  Map<String, dynamic>? _userData;
  bool _isLoading = true;

  User? get user => _user;
  String? get userRole => _userRole;
  Map<String, dynamic>? get userData => _userData;
  bool get isLoading => _isLoading;

  AuthProvider() {
    print("[AuthProvider] Constructor called. Listening to authStateChanges...");
    _auth.authStateChanges().listen((User? user) {
      print("[AuthProvider] authStateChanges emitted: user UID = ${user?.uid}");
      _handleAuthStateChange(user);
    });
  }

  Future<void> _handleAuthStateChange(User? user) async {
    _user = user;
    if (user != null) {
      await checkCurrentUserRole();
    } else {
      print("[AuthProvider] User is null (logged out). Setting loading = false.");
      _userRole = null;
      _userData = null;
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  // Safe notification to avoid triggering setState during widget build cycles
  void _safeNotifyListeners() {
    print("[AuthProvider] _safeNotifyListeners called. hasListeners = $hasListeners, isLoading = $_isLoading, role = $_userRole");
    Future.microtask(() {
      notifyListeners();
    });
  }

  // Check the role of the currently logged in user
  Future<void> checkCurrentUserRole() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      print("[AuthProvider] checkCurrentUserRole: Current user is null");
      _userRole = null;
      _userData = null;
      _isLoading = false;
      _safeNotifyListeners();
      return;
    }

    print("[AuthProvider] checkCurrentUserRole started for UID = ${currentUser.uid}");
    _isLoading = true;
    _safeNotifyListeners();

    try {
      // 1. Try to check in the users collection first
      print("[AuthProvider] Checking 'users' collection for UID = ${currentUser.uid}...");
      final userDoc = await _db.collection('users').doc(currentUser.uid).get();
      print("[AuthProvider] 'users' check returned. Exists = ${userDoc.exists}");
      if (userDoc.exists) {
        _userRole = 'user';
        _userData = userDoc.data();
        _isLoading = false;
        _safeNotifyListeners();
        return;
      }

      // 2. Try to check in the admins collection
      print("[AuthProvider] Checking 'admins' collection for UID = ${currentUser.uid}...");
      final adminDoc = await _db.collection('admins').doc(currentUser.uid).get();
      print("[AuthProvider] 'admins' check returned. Exists = ${adminDoc.exists}");
      if (adminDoc.exists) {
        _userRole = 'admin';
        _userData = adminDoc.data();
        _isLoading = false;
        _safeNotifyListeners();
        return;
      }

      // 3. User is in neither collection, sign them out
      print("[AuthProvider] User not found in either 'users' or 'admins'. Signing out...");
      await _auth.signOut();
      _userRole = null;
      _userData = null;
    } catch (e) {
      print("[AuthProvider] Error checking user role: $e");
      _userRole = null;
      _userData = null;
      try {
        await _auth.signOut();
      } catch (signOutError) {
        print("[AuthProvider] Error signing out after check failure: $signOutError");
      }
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  // USER REGISTRATION
  Future<void> registerUser({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    _isLoading = true;
    _safeNotifyListeners();

    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCredential.user!.uid;
      final userData = {
        'uid': uid,
        'name': name,
        'email': email,
        'phone': phone,
        'role': 'user',
        'createdAt': FieldValue.serverTimestamp(),
      };

      await _db.collection('users').doc(uid).set(userData);

      _user = userCredential.user;
      _userRole = 'user';
      _userData = userData;
    } catch (e) {
      _isLoading = false;
      _safeNotifyListeners();
      rethrow;
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  // USER LOGIN
  Future<void> loginUser(String email, String password) async {
    _isLoading = true;
    _safeNotifyListeners();

    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCredential.user!.uid;
      final userDoc = await _db.collection('users').doc(uid).get();
      if (!userDoc.exists) {
        await _auth.signOut();
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'This account is not registered as a regular user.',
        );
      }

      _user = userCredential.user;
      _userRole = 'user';
      _userData = userDoc.data();
    } catch (e) {
      _isLoading = false;
      _safeNotifyListeners();
      rethrow;
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  // ADMIN LOGIN
  Future<void> loginAdmin(String email, String password) async {
    _isLoading = true;
    _safeNotifyListeners();

    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCredential.user!.uid;
      final adminDoc = await _db.collection('admins').doc(uid).get();
      if (!adminDoc.exists) {
        await _auth.signOut();
        throw FirebaseAuthException(
          code: 'admin-not-found',
          message: 'Access Denied: You are not authorized as an Administrator.',
        );
      }

      _user = userCredential.user;
      _userRole = 'admin';
      _userData = adminDoc.data();
    } catch (e) {
      _isLoading = false;
      _safeNotifyListeners();
      rethrow;
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  // LOGOUT
  Future<void> logout() async {
    _isLoading = true;
    _safeNotifyListeners();
    await _auth.signOut();
    _user = null;
    _userRole = null;
    _userData = null;
    _isLoading = false;
    _safeNotifyListeners();
  }
}
