/// Form validators. Each returns an error message, or null when valid.
class Validators {
  const Validators._();

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
  static final _phone = RegExp(r'^\+?[0-9][0-9 \-]{7,16}$');

  static String? required(String? v, [String field = 'This field']) =>
      (v ?? '').trim().isEmpty ? '$field is required' : null;

  static String? Function(String?) length(
    String field, {
    int min = 0,
    required int max,
  }) => (v) {
    final n = (v ?? '').trim().length;
    if (min > 0 && n == 0) return '$field is required';
    if (n < min) return '$field needs at least $min characters';
    return n > max ? '$field can have at most $max characters' : null;
  };

  static String? email(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Email is required';
    return _email.hasMatch(t) ? null : 'Enter a valid email address';
  }

  static String? password(String? v) {
    final t = v ?? '';
    if (t.isEmpty) return 'Password is required';
    if (t.length < 8) return 'Use at least 8 characters';
    if (!t.contains(RegExp('[A-Za-z]')) || !t.contains(RegExp('[0-9]'))) {
      return 'Use both letters and numbers';
    }
    return null;
  }

  static String? phone(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Phone number is required';
    return _phone.hasMatch(t) ? null : 'Enter a valid phone number';
  }

  static String? quantity(String? v, {int max = 100000, String unit = ''}) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Quantity is required';
    final n = int.tryParse(t);
    if (n == null) return 'Enter a whole number';
    if (n <= 0) return 'Quantity must be more than zero';
    return n > max ? 'Maximum is $max $unit'.trim() : null;
  }

  /// Checks the three donation times together.
  static String? donationTimes({
    required DateTime prepared,
    required DateTime expires,
    required DateTime deadline,
    required DateTime now,
  }) {
    if (prepared.isAfter(now)) {
      return 'Preparation time cannot be in the future';
    }
    if (!deadline.isAfter(now)) return 'Pickup deadline must be in the future';
    if (!expires.isAfter(prepared)) return 'Expiry must be after preparation';
    if (deadline.isAfter(expires)) {
      return 'Pickup deadline must be before the food expires';
    }
    return null;
  }
}
