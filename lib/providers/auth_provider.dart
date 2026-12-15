import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import '../services/api_service.dart';

/// Authentication state.
///
/// The JWT lives in platform secure storage (Keychain/Keystore), never in
/// SharedPreferences. Only non-sensitive profile fields are kept in prefs.
/// Logout removes *only* auth keys — wishlist/cart/compare data survives.
class AuthProvider with ChangeNotifier {
  AuthProvider({ApiService? apiService, FlutterSecureStorage? storage})
      : _api = apiService ?? ApiService.instance,
        _storage = storage ?? const FlutterSecureStorage() {
    loadSession();
  }

  final ApiService _api;
  final FlutterSecureStorage _storage;

  static const _tokenKey = 'auth_token';
  static const _userIdKey = 'user_id';
  static const _fullNameKey = 'user_full_name';
  static const _emailKey = 'user_email';
  static const _profilePicKey = 'user_profile_pic';
  static const _roleKey = 'user_role';
  static const _loyaltyKey = 'user_loyalty_points';
  static const _referralKey = 'user_referral_code';

  String? _token;
  String? _userId;
  String? _fullName;
  String? _email;
  String? _profilePicUrl;
  String? _role;
  int _loyaltyPoints = 0;
  String? _referralCode;
  bool _isLoading = false;
  String? _errorMessage;

  String? get token => _token;
  String? get userId => _userId;
  String? get fullName => _fullName;
  String? get email => _email;
  String? get profilePicUrl => _profilePicUrl;
  String? get role => _role;
  int get loyaltyPoints => _loyaltyPoints;
  String? get referralCode => _referralCode;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;
  bool get isAdmin => _role == 'admin';
  bool get isSupplier => _role == 'supplier' || _role == 'admin';

  static bool _isTokenExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final exp = payload['exp'];
      if (exp is num) {
        return DateTime.now().millisecondsSinceEpoch >= exp * 1000;
      }
      return false;
    } catch (_) {
      return false; // opaque token: let the server decide
    }
  }

  void _applyAuthResponse(Map<String, dynamic> data) {
    _token = data['token']?.toString();
    final user = data['user'];
    if (user is Map<String, dynamic>) {
      _userId = user['id']?.toString();
      _fullName = user['fullName']?.toString();
      _email = user['email']?.toString();
      _profilePicUrl = user['profilePicUrl']?.toString();
      _role = user['role']?.toString() ?? 'buyer';
      _loyaltyPoints = (user['loyaltyPoints'] as num?)?.toInt() ?? _loyaltyPoints;
      _referralCode = user['referralCode']?.toString() ?? _referralCode;
    }
  }

  Future<void> _persistSession() async {
    if (_token != null) {
      await _storage.write(key: _tokenKey, value: _token);
    }
    final prefs = await SharedPreferences.getInstance();
    if (_userId != null) await prefs.setString(_userIdKey, _userId!);
    if (_fullName != null) await prefs.setString(_fullNameKey, _fullName!);
    if (_email != null) await prefs.setString(_emailKey, _email!);
    if (_profilePicUrl != null) {
      await prefs.setString(_profilePicKey, _profilePicUrl!);
    }
    if (_role != null) await prefs.setString(_roleKey, _role!);
    await prefs.setInt(_loyaltyKey, _loyaltyPoints);
    if (_referralCode != null) await prefs.setString(_referralKey, _referralCode!);
  }

  Future<void> _clearSession() async {
    await _storage.delete(key: _tokenKey);
    final prefs = await SharedPreferences.getInstance();
    for (final key in [_userIdKey, _fullNameKey, _emailKey, _profilePicKey, _roleKey, _loyaltyKey, _referralKey]) {
      await prefs.remove(key);
    }
  }

  /// Restore a saved session (called on startup). Expired tokens are dropped.
  Future<void> loadSession() async {
    try {
      final savedToken = await _storage.read(key: _tokenKey);
      final prefs = await SharedPreferences.getInstance();
      _token = savedToken;
      _userId = prefs.getString(_userIdKey);
      _fullName = prefs.getString(_fullNameKey);
      _email = prefs.getString(_emailKey);
      _profilePicUrl = prefs.getString(_profilePicKey);
      _role = prefs.getString(_roleKey);
      _loyaltyPoints = prefs.getInt(_loyaltyKey) ?? 0;
      _referralCode = prefs.getString(_referralKey);
      if (_token != null && _isTokenExpired(_token!)) {
        await _clearSession();
        _token = null;
        _userId = null;
        _fullName = null;
        _email = null;
        _profilePicUrl = null;
        _role = null;
        _loyaltyPoints = 0;
        _referralCode = null;
      }
    } catch (e) {
      debugPrint('Error loading session: $e');
    } finally {
      notifyListeners();
    }
  }

  /// Backwards-compatible alias.
  Future<void> loadToken() => loadSession();

  Future<bool> _run(Future<Map<String, dynamic>> Function() action, String failurePrefix) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final data = await action();
      _applyAuthResponse(data);
      await _persistSession();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = '$failurePrefix: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String confirmPassword,
    required String fullName,
    String role = 'buyer',
    String? referralCode,
  }) {
    return _run(
      () => _api.register(
        referralCode: referralCode,
        fullName: fullName,
        email: email,
        password: password,
        confirmPassword: confirmPassword,
        role: role,
      ),
      'Registration failed',
    );
  }

  Future<bool> login(String email, String password) {
    return _run(() => _api.login(email, password), 'Login failed');
  }

  /// Requests a password-reset code. Returns the server response map, which
  /// in development also carries `devResetToken` for local testing.
  Future<Map<String, dynamic>> forgotPassword(String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      return await _api.forgotPassword(email);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return const {};
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resetPassword(String token, String password, String confirmPassword) {
    return _run(() => _api.resetPassword(token, password, confirmPassword), 'Password reset failed');
  }

  /// Re-fetch the profile from the server (name, role, addresses).
  Future<User?> refreshProfile() async {
    if (!isAuthenticated) return null;
    try {
      final user = await _api.fetchProfile(_token!);
      _userId = user.id;
      _fullName = user.fullName;
      _email = user.email;
      _profilePicUrl = user.profilePicUrl;
      _role = user.role;
      _loyaltyPoints = user.loyaltyPoints;
      _referralCode = user.referralCode;
      await _persistSession();
      notifyListeners();
      return user;
    } catch (e) {
      debugPrint('refreshProfile failed: $e');
      return null;
    }
  }

  Future<bool> updateFullName(String fullName) async {
    if (!isAuthenticated) return false;
    try {
      final user = await _api.updateProfile(_token!, fullName: fullName);
      _fullName = user.fullName;
      await _persistSession();
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    _token = null;
    _userId = null;
    _fullName = null;
    _email = null;
    _profilePicUrl = null;
    _role = null;
    _loyaltyPoints = 0;
    _referralCode = null;
    _errorMessage = null;
    await _clearSession();
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
