/// Build-time switches, passed with --dart-define.
class AppConfig {
  const AppConfig._();

  static const appName = 'ShareMeal';

  /// Runs against the local Firebase emulators instead of a real project.
  static const useEmulators = bool.fromEnvironment('USE_EMULATORS');

  /// 10.0.2.2 is how the Android emulator reaches this computer.
  static const emulatorHost = String.fromEnvironment(
    'EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );

  /// Verified deliveries needed for the second certificate; the first one needs
  /// a single delivery (see CertificateKind). Also enforced in
  /// firestore.rules, so change both together.
  static const certificateTarget = 50;

  /// Identifies the app to OpenStreetMap, as its tile policy requires.
  static const mapUserAgent = 'com.sharemeal.sharemeal';
}
