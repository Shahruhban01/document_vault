import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecureAppWrapper extends StatefulWidget {
  final Widget child;
  
  SecureAppWrapper({required this.child});

  @override
  _SecureAppWrapperState createState() => _SecureAppWrapperState();
}

class _SecureAppWrapperState extends State<SecureAppWrapper> 
    with WidgetsBindingObserver {
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _isAuthenticated = false;
  bool _biometricEnabled = false;
  bool _isAuthenticating = false;
  DateTime? _lastPausedTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBiometricPreference();
  }

  Future<void> _loadBiometricPreference() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      bool enabled = prefs.getBool('biometric_enabled') ?? false;
      
      setState(() {
        _biometricEnabled = enabled;
      });

      if (enabled) {
        await _authenticate();
      } else {
        setState(() {
          _isAuthenticated = true;
        });
      }
    } catch (e) {
      print('Error loading biometric preference: $e');
      setState(() {
        _isAuthenticated = true; // Fail safely
      });
    }
  }

  Future<void> _authenticate() async {
    if (_isAuthenticating || !_biometricEnabled) return;
    
    setState(() {
      _isAuthenticating = true;
    });

    try {
      // Check if biometric is available
      final bool canCheckBiometrics = await _localAuth.canCheckBiometrics;
      final bool isDeviceSupported = await _localAuth.isDeviceSupported();
      
      if (!canCheckBiometrics && !isDeviceSupported) {
        setState(() {
          _isAuthenticated = true;
          _isAuthenticating = false;
        });
        return;
      }

      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Please authenticate to access Document Vault',
        options: AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );

      setState(() {
        _isAuthenticated = didAuthenticate;
        _isAuthenticating = false;
      });

      if (!didAuthenticate) {
        _showAuthFailedDialog();
      }
    } catch (e) {
      print('Biometric authentication error: $e');
      setState(() {
        _isAuthenticated = false;
        _isAuthenticating = false;
      });
      _showAuthErrorDialog(e.toString());
    }
  }

  void _showAuthFailedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.security, color: Colors.red),
            SizedBox(width: 8),
            Text('Authentication Required'),
          ],
        ),
        content: Text('You need to authenticate to access the app.'),
        actions: [
          ElevatedButton(
            onPressed: _authenticate,
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF667eea),
              foregroundColor: Colors.white,
            ),
            child: Text('Try Again'),
          ),
        ],
      ),
    );
  }

  void _showAuthErrorDialog(String error) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text('Authentication Error'),
        content: Text('Error: $error\n\nThe app will continue without biometric authentication.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _isAuthenticated = true;
              });
            },
            child: Text('Continue'),
          ),
        ],
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_biometricEnabled) return;

    switch (state) {
      case AppLifecycleState.paused:
        _lastPausedTime = DateTime.now();
        setState(() {
          _isAuthenticated = false;
        });
        break;
        
      case AppLifecycleState.resumed:
        if (_lastPausedTime != null) {
          final difference = DateTime.now().difference(_lastPausedTime!);
          // Only authenticate if app was paused for more than 1 second
          // This prevents authentication loops
          if (difference.inSeconds > 1) {
            _authenticate();
          } else {
            setState(() {
              _isAuthenticated = true;
            });
          }
        } else {
          _authenticate();
        }
        break;
        
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAuthenticated) {
      return Scaffold(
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
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Icon(
                    Icons.fingerprint,
                    size: 60,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 40),
                Text(
                  'Document Vault',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 16),
                Text(
                  _isAuthenticating ? 'Authenticating...' : 'Locked',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white70,
                  ),
                ),
                SizedBox(height: 40),
                if (_isAuthenticating)
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: _authenticate,
                    icon: Icon(Icons.fingerprint),
                    label: Text('Unlock'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Color(0xFF667eea),
                      padding: EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return widget.child;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
