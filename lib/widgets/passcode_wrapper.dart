import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/passcode_service.dart';
import '../screens/passcode_unlock_screen.dart';
import '../screens/passcode_setup_screen.dart';

class PasscodeWrapper extends StatefulWidget {
  final Widget child;

  PasscodeWrapper({required this.child});

  @override
  _PasscodeWrapperState createState() => _PasscodeWrapperState();
}

class _PasscodeWrapperState extends State<PasscodeWrapper> 
    with WidgetsBindingObserver {
  final PasscodeService _passcodeService = PasscodeService();
  bool _isUnlocked = false;
  bool _hasPasscode = false;
  bool _isLoading = true;
  DateTime? _lastPausedTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPasscodeStatus();
  }

  Future<void> _checkPasscodeStatus() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      
      if (user != null) {
        // User is authenticated, check if they have a passcode
        bool hasPasscode = await _passcodeService.hasPasscode();
        
        setState(() {
          _hasPasscode = hasPasscode;
          _isUnlocked = !hasPasscode; // If no passcode, app is unlocked
          _isLoading = false;
        });
      } else {
        // No user, shouldn't reach here but handle gracefully
        setState(() {
          _isLoading = false;
          _isUnlocked = true;
        });
      }
    } catch (e) {
      print('Error checking passcode status: $e');
      setState(() {
        _isLoading = false;
        _isUnlocked = true; // Fail safely
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_hasPasscode) return;

    switch (state) {
      case AppLifecycleState.paused:
        _lastPausedTime = DateTime.now();
        setState(() {
          _isUnlocked = false;
        });
        break;
        
      case AppLifecycleState.resumed:
        if (_lastPausedTime != null) {
          final difference = DateTime.now().difference(_lastPausedTime!);
          // Lock if app was paused for more than 30 seconds
          if (difference.inSeconds > 30) {
            setState(() {
              _isUnlocked = false;
            });
          } else {
            setState(() {
              _isUnlocked = true;
            });
          }
        }
        break;
        
      default:
        break;
    }
  }

  void _onUnlocked() {
    setState(() {
      _isUnlocked = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF667eea),
          ),
        ),
      );
    }

    User? user = FirebaseAuth.instance.currentUser;
    
    // If user is not logged in, this shouldn't happen but handle gracefully
    if (user == null) {
      return widget.child;
    }

    // If user doesn't have a passcode, they need to set one
    if (!_hasPasscode) {
      return PasscodeSetupScreen(isFirstTime: true);
    }

    // If user has passcode but app is locked, show unlock screen
    if (!_isUnlocked) {
      return PasscodeUnlockScreen(onUnlocked: _onUnlocked);
    }

    // App is unlocked, show normal content
    return widget.child;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
