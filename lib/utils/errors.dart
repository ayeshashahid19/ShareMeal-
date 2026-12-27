import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import '../domain/workflow.dart';
import '../services/location_service.dart';

/// Turns any error into a sentence a person can act on.
String friendlyError(Object error) {
  if (error is WorkflowException) return error.message;
  if (error is LocationException) return error.message;
  if (error is TimeoutException) {
    return 'That took too long. Check your connection and try again.';
  }
  if (error is FirebaseException) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'Email or password is incorrect.',
      'email-already-in-use' => 'An account with this email already exists.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' => 'Choose a stronger password.',
      'user-disabled' => 'This account has been disabled.',
      'too-many-requests' => 'Too many attempts. Wait a while and try again.',
      'requires-recent-login' => 'Please sign in again first.',
      'network-request-failed' ||
      'unavailable' => 'No connection. Check your internet and try again.',
      'permission-denied' ||
      'unauthorized' => 'You are not allowed to do this, or it has changed.',
      'bucket-not-found' ||
      'project-not-found' ||
      'object-not-found' => 'Photo storage is not available.',
      _ => 'Something went wrong (${error.code}). Please try again.',
    };
  }
  return 'Something went wrong. Please try again.';
}
