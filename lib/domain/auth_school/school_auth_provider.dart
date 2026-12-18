import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'school_auth_repository.dart';
import 'school_login_flow.dart';
import '../../core/network/http_client_provider.dart';
import '../../core/cache/local_cache_provider.dart';

final schoolAuthRepositoryProvider = FutureProvider<SchoolAuthRepository>((
  ref,
) async {
  final localCache = await ref.read(localCacheProvider.future);
  return SchoolAuthRepository(
    ref.read(httpClientProvider),
    localCache,
    ref.read(secureTokenStoreProvider),
  );
});

/// The state of one school sign-in. It is not `autoDispose`, because the
/// screens are pushed one over another. `SchoolEntryScreen` resets it when a
/// new sign-in starts, and a finished sign-in resets it again.
final schoolLoginFlowProvider =
    StateNotifierProvider<SchoolLoginFlowNotifier, SchoolLoginFlowState>(
      (ref) => SchoolLoginFlowNotifier(ref),
    );