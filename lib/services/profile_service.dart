import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/widgets.dart' show debugPrint;
import 'design_service.dart';

/// Service layer for profile-related Firebase operations:
/// - display name updates
/// - profile picture upload / removal (Firebase Storage)
class ProfileService {
  ProfileService._();

  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Storage path for a user's profile picture.
  static String _avatarPath(String uid) => 'users/$uid/profile.jpg';

  // ---------------------------------------------------------------------------
  // Display name
  // ---------------------------------------------------------------------------

  /// Update the display name on the Firebase Auth user profile.
  static Future<void> updateDisplayName(String name) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('No signed-in user');
    debugPrint('[ProfileService] Updating display name → "$name"');
    await user.updateDisplayName(name);
    await user.reload();

    // Sync to Firestore.
    try {
      await _db.collection('users').doc(user.uid).set({
        'displayName': name,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[ProfileService] Firestore sync failed: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Profile picture
  // ---------------------------------------------------------------------------

  /// Upload [imageBytes] as the user's profile picture.
  ///
  /// Stores it under `users/<uid>/profile.jpg` in Firebase Storage and sets
  /// the resulting download URL as the Firebase Auth `photoURL`.
  ///
  /// Returns the public download URL.
  static Future<String> uploadProfilePicture(Uint8List imageBytes) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('No signed-in user');
    final previousUrl = user.photoURL;

    final ref = _storage.ref().child(_avatarPath(user.uid));
    debugPrint(
      '[ProfileService] Uploading profile picture (${imageBytes.length} bytes)…',
    );

    await ref.putData(imageBytes, SettableMetadata(contentType: 'image/jpeg'));

    final url = await ref.getDownloadURL();
    debugPrint('[ProfileService] Download URL: $url');
    if (previousUrl != null && previousUrl != url) {
      DesignService.evictImageBytes(previousUrl);
    }
    DesignService.cacheImageBytes(url, imageBytes);

    await user.updatePhotoURL(url);
    await user.reload();

    // Sync to Firestore.
    try {
      await _db.collection('users').doc(user.uid).set({
        'photoURL': url,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[ProfileService] Firestore sync failed: $e');
    }

    return url;
  }

  /// Remove the current profile picture from Storage and clear the Auth
  /// `photoURL`.
  static Future<void> removeProfilePicture() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('No signed-in user');
    final previousUrl = user.photoURL;

    try {
      await _storage.ref().child(_avatarPath(user.uid)).delete();
      debugPrint('[ProfileService] Profile picture deleted from Storage');
    } on FirebaseException catch (e) {
      // Ignore "object-not-found" – nothing to delete.
      if (e.code != 'object-not-found') rethrow;
    }

    await user.updatePhotoURL(null);
    await user.reload();
    DesignService.evictImageBytes(previousUrl);

    // Sync to Firestore.
    try {
      await _db.collection('users').doc(user.uid).set({
        'photoURL': null,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[ProfileService] Firestore sync failed: $e');
    }
  }
}
