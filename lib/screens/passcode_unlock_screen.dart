import 'package:flutter/material.dart';
import 'package:passcode_screen/circle.dart';
import 'package:passcode_screen/keyboard.dart';
import 'package:passcode_screen/passcode_screen.dart';
import 'package:local_auth/local_auth.dart';
import '../services/passcode_service.dart';
import '../services/auth_service.dart';
import 'auth_screen.dart';
import 'dart:async';

class PasscodeUnlockScreen extends StatefulWidget {
  final VoidCallback? onUnlocked;

  PasscodeUnlockScreen({this.onUnlocked});

  @override
  _PasscodeUnlockScreenState createState() => _PasscodeUnlockScreenState();
}

class _PasscodeUnlockScreenState extends State<PasscodeUnlockScreen> {
  final PasscodeService _passcodeService = PasscodeService();
  final AuthService _authService = AuthService();
  final LocalAuthentication _localAuth = LocalAuthentication();
  final StreamController<bool> _verificationNotifier = StreamController<bool>.broadcast();
  
  int _failedAttempts = 0;
  bool _isBlocked = false;
  DateTime? _blockUntil;

  @override
  void initState() {
    super.initState();
    _tryBiometricAuth();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => false, // Prevent back navigation
      child: Scaffold(
        backgroundColor: Color(0xFF667eea),
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF667eea),
                Color(0xFF764ba2),
              ],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                SizedBox(height: 80),
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.white.withOpacity(0.2),
                  child: Icon(
                    Icons.lock,
                    size: 50,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 24),
                Text(
                  'Enter Passcode',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Enter your 4-digit passcode to unlock',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white70,
                  ),
                ),
                if (_failedAttempts > 0)
                  Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.8),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _isBlocked 
                            ? 'Too many failed attempts. Try again later.'
                            : 'Incorrect passcode. ${3 - _failedAttempts} attempts remaining.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                SizedBox(height: 40),
                if (!_isBlocked)
                  Expanded(
                    child: PasscodeScreen(
                      title: Text(''),
                      passwordEnteredCallback: _onPasscodeEntered,
                      cancelButton: SizedBox.shrink(),
                      deleteButton: Text(
                        'Delete',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                        ),
                      ),
                      shouldTriggerVerification: _verificationNotifier.stream,
                      backgroundColor: Colors.transparent,
                      passwordDigits: 4,
                      bottomWidget: Column(
                        children: [
                          TextButton.icon(
                            onPressed: _tryBiometricAuth,
                            icon: Icon(Icons.fingerprint, color: Colors.white),
                            label: Text(
                              'Use Biometrics',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                          SizedBox(height: 16),
                          TextButton(
                            onPressed: _showLogoutConfirmation,
                            child: Text(
                              'Sign Out',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      circleUIConfig: CircleUIConfig(
                        borderColor: Colors.white,
                        fillColor: Colors.white,
                        circleSize: 20,
                        borderWidth: 2,
                      ),
                      keyboardUIConfig: KeyboardUIConfig(
                        digitTextStyle: TextStyle(
                          fontSize: 30,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                        primaryColor: Colors.white,
                        digitFillColor: Colors.transparent,
                      ),
                    ),
                  ),
                if (_isBlocked)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.timer,
                            size: 64,
                            color: Colors.white70,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'App Locked',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Too many incorrect attempts.\nTry again in 30 minutes.',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.white70,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: _showLogoutConfirmation,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Color(0xFF667eea),
                            ),
                            child: Text('Sign Out'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _tryBiometricAuth() async {
    try {
      final bool canCheckBiometrics = await _localAuth.canCheckBiometrics;
      final bool isDeviceSupported = await _localAuth.isDeviceSupported();

      if (!canCheckBiometrics || !isDeviceSupported) return;

      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Use biometrics to unlock Document Vault',
        options: AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );

      if (didAuthenticate) {
        _onUnlockSuccess();
      }
    } catch (e) {
      // Biometric auth failed, continue with passcode
    }
  }

  void _onPasscodeEntered(String enteredPasscode) async {
    if (_isBlocked) return;

    bool isCorrect = await _passcodeService.verifyPasscode(enteredPasscode);
    
    if (isCorrect) {
      _onUnlockSuccess();
    } else {
      _failedAttempts++;
      _verificationNotifier.add(false);

      if (_failedAttempts >= 3) {
        setState(() {
          _isBlocked = true;
          _blockUntil = DateTime.now().add(Duration(minutes: 30));
        });

        // Auto-unblock after 30 minutes
        Timer(Duration(minutes: 30), () {
          if (mounted) {
            setState(() {
              _isBlocked = false;
              _failedAttempts = 0;
            });
          }
        });
      } else {
        setState(() {});
      }
    }
  }

  void _onUnlockSuccess() {
    setState(() {
      _failedAttempts = 0;
      _isBlocked = false;
    });

    if (widget.onUnlocked != null) {
      widget.onUnlocked!();
    } else {
      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
    }
  }

  void _showLogoutConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Sign Out'),
        content: Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _authService.signOut();
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => AuthScreen()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _verificationNotifier.close();
    super.dispose();
  }
}
