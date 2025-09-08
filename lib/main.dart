import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'screens/splash_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'widgets/secure_app_wrapper.dart';
import 'widgets/passcode_wrapper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp();
  
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Document Vault',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        primaryColor: Color(0xFF667eea),
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: SecureAppWrapper(
        child: AuthStateHandler(),
      ),
    );
  }
}

// This widget handles the authentication state properly
class AuthStateHandler extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Show splash while determining auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return SplashScreen();
        }
        
        // User is signed in - show passcode wrapper
        if (snapshot.hasData && snapshot.data != null) {
          return PasscodeWrapper(child: HomeScreen());
        }
        
        // User is not signed in - show auth screen
        return AuthScreen();
      },
    );
  }
}
