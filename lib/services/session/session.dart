/// The only part of the session that screens may import. What it offers is
/// fixed by `test/services/session/role_access_test.dart`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/services/session/session_controller.dart';
import 'package:regula/services/session/session_types.dart';

// What screens need from the vault. They do not import it themselves.
export 'package:regula/services/key_vault/key_vault.dart'
    show
        ChangeDone,
        ChangeMustWait,
        ChangeNotAccepted,
        VaultChange,
        WrongCurrentPin;
export 'package:regula/services/key_vault/secure_store.dart'
    show BiometricOutcome, BiometricPromptText, BiometricState;
export 'package:regula/services/session/lock_timeout.dart'
    show LockTimeout, lockTimeoutProvider;
export 'package:regula/services/session/session_types.dart';

// The controller itself stays out of reach: it knows the vault and the files.

final sessionProvider = Provider<SessionState>(
  (ref) => ref.watch(sessionControllerProvider),
);

final lockControlsProvider = Provider<LockControls>(
  (ref) => ref.watch(sessionControllerProvider.notifier),
);

final lifecycleControlsProvider = Provider<LifecycleControls>(
  (ref) => ref.watch(sessionControllerProvider.notifier),
);

final privacyControlsProvider = Provider<PrivacyControls>(
  (ref) => ref.watch(sessionControllerProvider.notifier),
);

/// The open diary. Every provider that reads a diary watches this one and
/// lists it in its `dependencies`.
///
/// It has a value only below `SessionScope`, which makes a new container for
/// each opening. So no value of one diary, not even the "previous value" of an
/// `AsyncValue`, can be seen in the other.
final diaryProvider = Provider<RegulaDatabase>(
  (ref) => throw StateError('No diary is open here.'),
  dependencies: const [],
);
