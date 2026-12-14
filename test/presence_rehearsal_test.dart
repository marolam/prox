import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prox/screens/onboarding/presence_rehearsal_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'a newly saved profile can leave the rehearsal without claiming any practice steps',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final db = FakeFirebaseFirestore();
      final profile = db.doc('users/new-user');
      await profile.set({'displayName': 'New', 'referralTrustRequired': true});
      var completed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: PresenceRehearsalScreen(
            uid: 'new-user',
            firestore: db,
            onComplete: () => completed++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('0 of '), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Continue setup'));
      await tester.pumpAndSettle();
      expect(completed, 1);
      expect((await profile.get()).data(), {
        'displayName': 'New',
        'referralTrustRequired': true,
        'presenceRehearsalSeen': true,
      });
    },
  );

  testWidgets(
    'a failed acknowledgement stays on rehearsal and can be retried',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final db = FakeFirebaseFirestore();
      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: PresenceRehearsalScreen(
            uid: 'retry',
            firestore: db,
            onComplete: () => completed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue setup'));
      await tester.pumpAndSettle();
      expect(completed, isFalse);
      expect(
        find.textContaining('Could not confirm setup progress'),
        findsOneWidget,
      );
      await db.doc('users/retry').set({'displayName': 'Retry'});
      await tester.tap(find.text('Continue setup'));
      await tester.pumpAndSettle();
      expect(completed, isTrue);
      expect(
        (await db.doc('users/retry').get()).data()?['presenceRehearsalSeen'],
        isTrue,
      );
    },
  );
}
