import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

class PasscodeService {
  static const String _passcodeKey = 'user_app_passcode';
  static const String _hasPasscodeKey = 'has_app_passcode';
  
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  // Hash the passcode for security
  String _hashPasscode(String passcode) {
    var bytes = utf8.encode(passcode);
    var digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Save passcode securely
  Future<void> savePasscode(String passcode) async {
    String hashedPasscode = _hashPasscode(passcode);
    await _secureStorage.write(key: _passcodeKey, value: hashedPasscode);
    await _secureStorage.write(key: _hasPasscodeKey, value: 'true');
  }

  // Verify passcode
  Future<bool> verifyPasscode(String inputPasscode) async {
    try {
      String? storedHash = await _secureStorage.read(key: _passcodeKey);
      if (storedHash == null) return false;
      
      String inputHash = _hashPasscode(inputPasscode);
      return storedHash == inputHash;
    } catch (e) {
      return false;
    }
  }

  // Check if user has set a passcode
  Future<bool> hasPasscode() async {
    String? hasPasscode = await _secureStorage.read(key: _hasPasscodeKey);
    return hasPasscode == 'true';
  }

  // Delete passcode (for reset/logout)
  Future<void> deletePasscode() async {
    await _secureStorage.delete(key: _passcodeKey);
    await _secureStorage.delete(key: _hasPasscodeKey);
  }

  // Update passcode
  Future<void> updatePasscode(String newPasscode) async {
    await savePasscode(newPasscode);
  }
}
