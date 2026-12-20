import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get the currently logged-in user.
  User? get currentUser => _auth.currentUser;

  // Listen for authentication changes.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Register a new user.
  Future<UserCredential> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    // Save the user's display name.
    await credential.user?.updateDisplayName(name.trim());

    return credential;
  }

  // Log in an existing user.
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Log out the current user.
  Future<void> logout() async {
    await _auth.signOut();
  }
}