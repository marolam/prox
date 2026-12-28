import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prox/services/login_update_check_service.dart';
import 'package:prox/widgets/settings_update_button.dart';

class _Updates extends LoginUpdateCheckService {
  _Updates(Future<UpdateConfigSnapshot> Function(bool) load)
    : super.forTesting(
        versionLoader: () async => '0.22.2-rc.1+37',
        configLoader: load,
      );

  final launches = <(String?, String?)>[];
  bool canOpen = true;

  @override
  Future<bool> openLatestUpdate(
    BuildContext context, {
    String? preferredUrl,
    String? targetVersion,
  }) async {
    launches.add((preferredUrl, targetVersion));
    return canOpen;
  }
}

void main() {
  Future<void> showSheet(WidgetTester tester, _Updates service) async {
    addTearDown(service.latestResult.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => SettingsUpdateButton(service: service),
              ),
              child: const Text('Build & changelog'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Build & changelog'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'checking is visible in the sheet and a newer installed build never opens a downgrade',
    (tester) async {
      final pending = Completer<UpdateConfigSnapshot>();
      final service = _Updates((force) {
        expect(force, isTrue);
        return pending.future;
      });
      await showSheet(tester, service);
      await tester.tap(find.text('Update to latest'));
      await tester.pump();
      expect(find.text('Checking for updates...'), findsOneWidget);
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
      pending.complete(
        const UpdateConfigSnapshot({
          'update_latest_version_android': '0.22.0+34',
        }),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Installed: v0.22.2-rc.1+37. Release: v0.22.0+34.'),
        findsOneWidget,
      );
      expect(find.textContaining('No downgrade'), findsOneWidget);
      expect(service.launches, isEmpty);
    },
  );

  testWidgets(
    'a failed link can retry the offered release without claiming an installation',
    (tester) async {
      const url =
          'https://github.com/marolam/prox/releases/download/v0.22.2%2B38/app-release.apk';
      const snapshot = UpdateConfigSnapshot({
        'update_latest_version_android': '0.22.2+38',
        'update_download_url': url,
      });
      final service = _Updates((_) async => snapshot)..canOpen = false;
      await showSheet(tester, service);
      await tester.tap(find.text('Update to latest'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining("Couldn't open the update link"),
        findsOneWidget,
      );
      service.canOpen = true;
      await tester.tap(find.text('Update to latest'));
      await tester.pumpAndSettle();
      expect(service.launches, [(url, '0.22.2+38'), (url, '0.22.2+38')]);
      expect(find.textContaining('Finish installing'), findsOneWidget);
    },
  );

  testWidgets('missing release information does not report up to date', (
    tester,
  ) async {
    final service = _Updates((_) async => const UpdateConfigSnapshot({}));
    await showSheet(tester, service);
    await tester.tap(find.text('Update to latest'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining("Couldn't verify the latest release"),
      findsOneWidget,
    );
    expect(service.launches, isEmpty);
  });
}
