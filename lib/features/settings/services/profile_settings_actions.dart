import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/auth/auth_provider.dart';
import '../../../domain/profile/active_profile_model.dart';
import '../../../domain/progress/progress_provider.dart';
import '../../../domain/learner/learner_state_model.dart';
import '../../../domain/learner/learner_state_provider.dart';
import '../../../domain/profile/profile_provider.dart';

class ProfileSettingsSnapshot {
  const ProfileSettingsSnapshot({this.activeProfile, this.learnerState});

  final ActiveProfileModel? activeProfile;
  final LearnerStateModel? learnerState;
}

class ProfileSettingsActions {
  const ProfileSettingsActions();

  /// Sends the change to the Worker, then keeps the answer on the phone. Throws
  /// if the Worker refuses: nothing changes on the phone then.
  Future<void> save(WidgetRef ref, {String? name, String? language}) async {
    final saved = await ref
        .read(progressRepositoryProvider)
        .updateProfile(name: name, language: language);
    await (await ref.read(
      magicLinkRepositoryProvider.future,
    )).saveProfile(saved);
    await (await ref.read(
      learnerStateRepositoryProvider.future,
    )).applyProfile(saved);
    // The app language follows the active profile; Home and Me follow the state.
    ref.invalidate(learnerStateDataProvider(saved.studentId));
    ref.invalidate(activeProfileProvider);
  }

  Future<ProfileSettingsSnapshot> load(WidgetRef ref) async {
    final repository = await ref.read(profileRepositoryProvider.future);
    final activeProfile = await repository.readActiveProfile();
    if (activeProfile == null) {
      return const ProfileSettingsSnapshot();
    }

    final learnerStateRepository = await ref.read(
      learnerStateRepositoryProvider.future,
    );
    final learnerState =
        await learnerStateRepository.readCached(activeProfile.learnerId) ??
        await learnerStateRepository.fetchState(
          learnerId: activeProfile.learnerId,
        );

    return ProfileSettingsSnapshot(
      activeProfile: activeProfile,
      learnerState: learnerState,
    );
  }
}
