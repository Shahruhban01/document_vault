import 'package:flutter/material.dart';
import 'package:passcode_screen/circle.dart';
import 'package:passcode_screen/keyboard.dart';
import 'package:passcode_screen/passcode_screen.dart';
import '../services/passcode_service.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';
import 'dart:async';

class PasscodeSetupScreen extends StatefulWidget {
  final bool isFirstTime;
  final bool isUpdate;

  PasscodeSetupScreen({
    this.isFirstTime = true,
    this.isUpdate = false,
  });

  @override
  _PasscodeSetupScreenState createState() => _PasscodeSetupScreenState();
}

class _PasscodeSetupScreenState extends State<PasscodeSetupScreen> {
  final PasscodeService _passcodeService = PasscodeService();
  final StreamController<bool> _verificationNotifier = StreamController<bool>.broadcast();
  
  String? _firstPasscode;
  bool _isConfirming = false;
  String _title = 'Set App Passcode';
  String _subtitle = 'Create a 4-digit passcode to secure your app';

  @override
  void initState() {
    super.initState();
    if (widget.isUpdate) {
      _title = 'Update App Passcode';
      _subtitle = 'Create a new 4-digit passcode';
    }
  }

  @override
  Widget build(BuildContext context) {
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
        child: SafeArea(
          child: Column(
            children: [
              if (!widget.isFirstTime)
                Padding(
                  padding: EdgeInsets.only(left: 16, top: 16),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              SizedBox(height: widget.isFirstTime ? 60 : 20),
              Icon(
                Icons.security,
                size: 80,
                color: Colors.white,
              ),
              SizedBox(height: 24),
              Text(
                _title,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 8),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  _isConfirming 
                      ? 'Confirm your 4-digit passcode'
                      : _subtitle,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white70,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(height: 40),
              Expanded(
                child: PasscodeScreen(
                  title: Text(''),
                  passwordEnteredCallback: _onPasscodeEntered,
                  cancelButton: widget.isFirstTime 
                      ? SizedBox.shrink()
                      : Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white,
                          ),
                        ),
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
                  bottomWidget: widget.isFirstTime 
                      ? null
                      : TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'Cancel Setup',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                          ),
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
            ],
          ),
        ),
      ),
    );
  }

  void _onPasscodeEntered(String enteredPasscode) async {
    if (!_isConfirming) {
      // First passcode entry
      _firstPasscode = enteredPasscode;
      setState(() {
        _isConfirming = true;
        _title = 'Confirm Passcode';
      });
      _verificationNotifier.add(true); // Clear the input
    } else {
      // Confirmation entry
      if (_firstPasscode == enteredPasscode) {
        // Passcodes match, save it
        try {
          await _passcodeService.savePasscode(enteredPasscode);
          _verificationNotifier.add(true);

          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Passcode set successfully!'),
              backgroundColor: Colors.green,
            ),
          );

          // Navigate based on context
          if (widget.isFirstTime) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => HomeScreen()),
              (route) => false,
            );
          } else {
            Navigator.pop(context, true);
          }
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error setting passcode: $e'),
              backgroundColor: Colors.red,
            ),
          );
          _verificationNotifier.add(false);
        }
      } else {
        // Passcodes don't match
        _verificationNotifier.add(false);
        
        // Reset to first entry
        setState(() {
          _isConfirming = false;
          _firstPasscode = null;
          _title = widget.isUpdate ? 'Update App Passcode' : 'Set App Passcode';
        });

        // Show error message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Passcodes do not match. Try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _verificationNotifier.close();
    super.dispose();
  }
}
