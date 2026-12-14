import 'package:flutter/material.dart';
import 'package:prox/services/login_update_check_service.dart';
import 'package:prox/services/runtime_diagnostics_service.dart';

class SettingsUpdateButton extends StatefulWidget {
  const SettingsUpdateButton({super.key, required this.service});

  final LoginUpdateCheckService service;

  @override
  State<SettingsUpdateButton> createState() => _SettingsUpdateButtonState();
}

class _SettingsUpdateButtonState extends State<SettingsUpdateButton> {
  bool _busy = false;
  String? _status;

  Future<void> _update() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = 'Checking for updates...';
    });
    try {
      final result = await widget.service
          .check(forceRefresh: true)
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final versions =
          'Installed: v${result.currentVersion}. ${result.checkFailed ? "Last known release" : "Release"}: v${result.latestVersion}.';
      if (!result.updateAvailable) {
        if (result.checkFailed) {
          _status = "Couldn't verify the latest release. Check your connection and try again.";
        } else if (!result.checksEnabled) {
          _status =
              'Installed: v${result.currentVersion}. Update checks are disabled for this device.';
        } else {
          final comparison = widget.service.compareVersions(
            result.currentVersion,
            result.latestVersion,
          );
          _status = comparison > 0
              ? '$versions Your installed build is newer. No downgrade is needed.'
              : comparison == 0
              ? '$versions You are up to date.'
              : '$versions No update is offered for this device.';
        }
        return;
      }

      setState(() => _status = '$versions Opening the update link...');
      final opened = await widget.service.openLatestUpdate(
        context,
        preferredUrl: result.downloadUrl,
        targetVersion: result.latestVersion,
      );
      if (!mounted) return;
      _status = opened
          ? '$versions Finish installing the update on your device, then reopen Prox to confirm.'
          : "$versions Couldn't open the update link. Tap Update to latest to retry.";
    } catch (error, stack) {
      RuntimeDiagnosticsService.instance.record(
        error,
        stack,
        operation: 'Update from Settings',
      );
      if (mounted)
        _status = "Couldn't complete the update check. Please try again.";
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: _busy ? null : _update,
        icon: const Icon(Icons.system_update_alt_outlined),
        label: const Text('Update to latest'),
      ),
      if (_status != null) Semantics(liveRegion: true, child: Text(_status!)),
    ],
  );
}
