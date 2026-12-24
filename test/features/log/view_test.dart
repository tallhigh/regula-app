import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/log/log_data.dart';
import 'package:regula/features/log/log_view.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

final _actions = LogActions(
  onDay: (_) {},
  onClose: () {},
  onReadAgain: () {},
  onDiscardDraft: () {},
  onLog: (_) {},
  onLabel: (_, _) {},
  onNoSymptoms: (_) {},
  onEditLabels: () {},
  onTake: (_) {},
  onTaken: (_) {},
  onOpenMedication: () {},
  onTyping: (_) {},
  onSuggestion: (_) {},
  onTypingTime: () {},
  onAddTyping: () {},
  onSave: () {},
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('long texts fit on a small phone', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final diary = TestDiary();
    addTearDown(diary.close);
    await addLogDesign(diary);
    await diary.changeTrackingTopics({...TrackingTopic.values});
    final stored = await readStoredDay(diary, designDay);
    final form = stored.form.copyWith(
      typing: () => const MedicationEntry(
        name: '',
        dose: null,
        kind: MedicationKind.supplement,
        minuteOfDay: null,
      ),
    );
    final text = TextEditingController();
    addTearDown(text.dispose);
    for (final locale in const [Locale('en'), Locale('ar')]) {
      for (final scale in [1.0, 2.0]) {
        for (final isRead in [true, false]) {
          await expectNoOverflow(
            tester,
            LogView(
              day: designDay,
              today: designDay,
              format: RegionalFormat(language: locale),
              stored: isRead ? stored : null,
              form: isRead ? form : null,
              readFailed: !isRead,
              isSlow: false,
              isWaiting: false,
              saveFailed: true,
              isFuture: false,
              draftIsBack: true,
              nameMissing: true,
              note: text,
              medicationName: text,
              medicationDose: text,
              actions: _actions,
            ),
            locale: locale,
            size: const Size(320, 568),
            textScale: scale,
          );
        }
      }
    }
  });

  test('what the user wrote is in no text of an object', () {
    const word = 'secret';
    const entry = MedicationEntry(
      name: word,
      dose: word,
      kind: MedicationKind.medication,
      minuteOfDay: 1,
    );
    final log = DayLog(day: designDay, note: word);
    final form = LogForm(
      log: log,
      labels: const {},
      medications: const [entry],
    );
    final stored = StoredDay(
      day: designDay,
      periods: const [],
      form: LogForm(
        log: DayLog(day: designDay),
        labels: const {},
        medications: const [],
      ),
      labels: const [],
      usedMedications: const [],
      hasRecord: false,
    );
    final changes = LogChanges.between(stored, form);
    expect(changes.encode(stored), contains(word));
    expect('$entry $form $changes $log', isNot(contains(word)));
  });
}
