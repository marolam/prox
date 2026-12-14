import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:prox/screens/onboarding/quick_start_setup_screen.dart';
import 'package:prox/services/user_profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Picker extends Fake implements ImagePicker {
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile('selfie.jpg');
}

class _Profiles extends UserProfileService {
  _Profiles(super.db) : super.forTesting();
  int uploads = 0;
  final upload = Completer<String>();

  @override
  Future<String> uploadProfilePhoto({
    required String uid,
    required Object file,
  }) {
    uploads++;
    return upload.future;
  }
}

Future<void> _reachFinish(WidgetTester tester, _Profiles profiles) async {
  SharedPreferences.setMockInitialValues({});
  await tester.binding.setSurfaceSize(const Size(430, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: QuickStartSetupScreen(
        picker: _Picker(),
        profiles: profiles,
        currentUid: () => 'new-user',
      ),
      routes: {
        '/auth': (_) => const Scaffold(body: Text('Resume account checks')),
      },
    ),
  );
  await tester.enterText(find.byType(TextField).hitTestable(), 'New user');
  await tester.tap(find.text('Continue').hitTestable());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose selfie').hitTestable());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue').hitTestable());
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).hitTestable(), 'guitar');
  await tester.tap(find.text('Continue').hitTestable());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Finish explains missing input, then persists a complete profile before returning to account checks',
    (tester) async {
      final db = FakeFirebaseFirestore();
      final profiles = _Profiles(db);
      await _reachFinish(tester, profiles);
      await tester.tap(find.text('Finish').hitTestable());
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter what you can provide'), findsOneWidget);
      expect(profiles.uploads, 0);

      await db.doc('keywordModeration/hidden').set({
        'normalizedKeyword': 'tutoring',
        'hidden': true,
      });
      await tester.enterText(find.byType(TextField).hitTestable(), 'tutoring');
      profiles.upload.complete('https://example.test/selfie.jpg');
      await tester.tap(find.text('Finish').hitTestable());
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Choose another active keyword for Can Provide'),
        findsOneWidget,
      );
      expect((await db.doc('users/new-user').get()).exists, isFalse);

      await tester.enterText(find.byType(TextField).hitTestable(), 'gardening');
      await tester.tap(find.text('Finish').hitTestable());
      await tester.pumpAndSettle();
      expect(profiles.uploads, 1);
      expect(find.text('Resume account checks'), findsOneWidget);
      final saved = (await db.doc('users/new-user').get()).data()!;
      expect(saved['photoUrl'], 'https://example.test/selfie.jpg');
      expect(saved['keywords'], {
        'Searching For': ['guitar'],
        'Can Provide': ['gardening'],
      });
    },
  );

  testWidgets(
    'a stalled selfie upload returns control and a late response cannot advance setup',
    (tester) async {
      final db = FakeFirebaseFirestore();
      final profiles = _Profiles(db);
      await _reachFinish(tester, profiles);
      await tester.enterText(find.byType(TextField).hitTestable(), 'gardening');
      await tester.tap(find.text('Finish').hitTestable());
      await tester.pump();
      expect(find.text('Uploading selfie...').hitTestable(), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.textContaining('Selfie upload timed out'), findsOneWidget);
      expect(find.text('Finish').hitTestable(), findsOneWidget);
      profiles.upload.complete('https://example.test/late.jpg');
      await tester.pumpAndSettle();
      expect((await db.doc('users/new-user').get()).exists, isFalse);
      expect(
        tester
            .widget<TextField>(find.byType(TextField).hitTestable())
            .controller!
            .text,
        'gardening',
      );
    },
  );
}
