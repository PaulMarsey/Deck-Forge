import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells the time. Overridden in tests so "now" is whatever they need.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
