import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/file_protection.dart';

/// How far the introduction has come on this device.
enum OnboardingProgress {
  /// The file has not been read. Nothing may be decided from this.
  unread,

  /// There is no file: a new installation, or the file is lost.
  unstarted,

  // The step to show. Stored by name.
  intro,
  topics,
  lastPeriod,
  lock,

  /// Also if the file cannot be read or understood: a second introduction in a
  /// diary that is in use could change it.
  done;

  bool get isStep => index >= intro.index && index <= lock.index;
}

/// Kept once for the device and never in a diary, see `docs/onboarding.md`.
///
/// The file holds the name of a step and nothing else. What the user chose in
/// that step is in the encrypted diary.
final onboardingProvider =
    NotifierProvider<OnboardingStore, OnboardingProgress>(OnboardingStore.new);

class OnboardingStore extends Notifier<OnboardingProgress> {
  Directory? _folder;
  Future<void> _last = Future.value();

  File get _file => File('${_folder!.path}/onboarding');

  @override
  OnboardingProgress build() => OnboardingProgress.unread;

  /// Called by the session at the start, before any PIN. The session can start
  /// again, and what this one knows is then newer than the file.
  void load(Directory appData) {
    if (state != OnboardingProgress.unread) return;
    _folder = Directory('${appData.path}/settings');
    state = _read();
  }

  OnboardingProgress _read() {
    try {
      final stored = OnboardingProgress.values
          .asNameMap()[_file.readAsStringSync()];
      return stored != null && stored.isStep ? stored : OnboardingProgress.done;
    } on PathNotFoundException {
      return OnboardingProgress.unstarted;
    } on FileSystemException {
      return OnboardingProgress.done;
    }
  }

  /// Stores the step to show. False if that failed, the old one then stays.
  /// Once the introduction is done, there is no way back into it.
  Future<bool> moveTo(OnboardingProgress step) {
    assert(step.isStep);
    return _inOrder(() async {
      if (state == OnboardingProgress.done || !await _write(step)) return false;
      if (ref.mounted) state = step;
      return true;
    });
  }

  /// Ends the introduction, whether or not this can be stored.
  ///
  /// If it cannot, the file is removed: the next start then looks at the diary
  /// instead of going on at an old step. False if that failed too. The diary is
  /// closed to the introduction all the same, see `lib/app/onboarding.dart`.
  Future<bool> finish() {
    if (state == OnboardingProgress.unread) return Future.value(false);
    state = OnboardingProgress.done;
    return _inOrder(
      () async => await _write(OnboardingProgress.done) || await _delete(),
    );
  }

  Future<bool> _delete() async {
    try {
      await _file.delete();
      return true;
    } on PathNotFoundException {
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// Ends it until the app starts again, without storing anything.
  void skipForNow() => state = OnboardingProgress.done;

  Future<T> _inOrder<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<bool> _write(OnboardingProgress progress) async {
    final folder = _folder;
    if (folder == null) return false;
    try {
      await folder.create(recursive: true);
      await protectDirectory(folder);
      // Renamed, so the file never holds half a name.
      final draft = File('${_file.path}.new');
      await draft.writeAsString(progress.name, flush: true);
      await draft.rename(_file.path);
      return true;
    } on FileSystemException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
