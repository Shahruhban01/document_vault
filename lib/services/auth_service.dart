import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Email/Password Sign Up
  Future<UserCredential?> signUpWithEmail(String email, String password, String fullName) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      if (result.user != null) {
        await _createUserDocument(result.user!, fullName);
      }
      return result;
    } on FirebaseAuthException catch (e) {
      print('FirebaseAuthException: ${e.code} - ${e.message}');
      throw _handleAuthException(e);
    } catch (e) {
      print('General Exception: $e');
      throw Exception('Failed to create account: ${e.toString()}');
    }
  }

  // Email/Password Sign In
  Future<UserCredential?> signInWithEmail(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result;
    } on FirebaseAuthException catch (e) {
      print('FirebaseAuthException: ${e.code} - ${e.message}');
      throw _handleAuthException(e);
    } catch (e) {
      print('General Exception: $e');
      throw Exception('Failed to sign in: ${e.toString()}');
    }
  }

  // Google Sign In with better error handling
  Future<UserCredential?> signInWithGoogle() async {
    try {
      // Sign out from any previous Google sessions
      await _googleSignIn.signOut();
      
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw Exception('Google sign in was cancelled');
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      
      if (googleAuth.accessToken == null || googleAuth.idToken == null) {
        throw Exception('Failed to get Google authentication tokens');
      }

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      UserCredential result = await _auth.signInWithCredential(credential);
      
      if (result.user != null) {
        await _createUserDocument(result.user!, googleUser.displayName ?? 'Google User');
      }
      
      return result;
    } on FirebaseAuthException catch (e) {
      print('FirebaseAuthException: ${e.code} - ${e.message}');
      throw _handleAuthException(e);
    } catch (e) {
      print('Google Sign In Exception: $e');
      throw Exception('Google sign in failed: ${e.toString()}');
    }
  }

  // Create user document with error handling
  Future<void> _createUserDocument(User user, String fullName) async {
    try {
      DocumentReference userRef = _firestore.collection('users').doc(user.uid);
      
      // Check if document exists first
      DocumentSnapshot userDoc = await userRef.get();
      
      Map<String, dynamic> userData = {
        'uid': user.uid,
        'email': user.email,
        'fullName': fullName,
        'documentsCount': 0,
        'storageUsed': 0,
      };

      if (!userDoc.exists) {
        userData['createdAt'] = FieldValue.serverTimestamp();
        await userRef.set(userData);
      } else {
        // Update existing document
        userData['lastLoginAt'] = FieldValue.serverTimestamp();
        await userRef.update(userData);
      }
    } catch (e) {
      print('Error creating user document: $e');
      // Don't throw here - user is authenticated even if document creation fails
    }
  }

  // Handle authentication exceptions
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No user found with this email address.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'The password provided is too weak.';
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      case 'too-many-requests':
        return 'Too many requests. Try again later.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled.';
      default:
        return 'Authentication failed: ${e.message}';
    }
  }

  // Sign Out
  Future<void> signOut() async {
    try {
      await Future.wait([
        _googleSignIn.signOut(),
        _auth.signOut(),
      ]);
    } catch (e) {
      print('Error signing out: $e');
      throw Exception('Failed to sign out');
    }
  }
}
