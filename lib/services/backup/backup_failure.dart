/// Everything that can go wrong with a backup, apart from `DatabaseFailure`.
/// No value carries a detail. Nothing in the diary has changed after any of
/// them.
enum BackupFailure implements Exception {
  /// The new password has fewer than `minBackupPasswordLength` characters.
  passwordTooShort,

  /// The file is complete and unchanged, but this password does not open it.
  wrongPassword,

  /// The file has changed since it was made, or its content breaks a rule of
  /// the diary.
  damaged,

  /// The end of the file is missing.
  truncated,

  /// A newer app version made the file.
  newerVersion,

  /// The file does not start like a backup of this app.
  notABackup,

  /// The file asks for more or less key stretching than this app accepts.
  settingsOutOfRange,

  /// The file is larger than this app accepts, or the diary would make such a
  /// file.
  tooLarge,

  /// The phone has too little free memory for the key stretching right now.
  outOfMemory,

  /// The diary on the phone breaks a rule, so the file could not be restored.
  /// No file was made.
  diaryNotReadable,
}
