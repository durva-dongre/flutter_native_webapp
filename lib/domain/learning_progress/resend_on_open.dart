import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Send again" in the project sheet on Me (product team, 16 Dec) opens the
/// activity at the "Add your work" step. The Me feature cannot call the
/// classroom, so it sets this flag and goes to the classroom. The classroom
/// reads it once, when it opens, and then clears it.
final resendOnOpenProvider = StateProvider<bool>((ref) => false);
