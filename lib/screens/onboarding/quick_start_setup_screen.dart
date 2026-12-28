import "dart:async";

import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/material.dart";
import "package:image_picker/image_picker.dart";

import "package:prox/services/image_picker_guard.dart";
import "package:prox/services/ui_telemetry_service.dart";
import "package:prox/services/user_profile_service.dart";
import "package:prox/services/first_use_service.dart";
import "package:prox/widgets/first_use_guidance.dart";

class QuickStartSetupScreen extends StatefulWidget {
  const QuickStartSetupScreen({
    super.key,
    this.picker,
    this.profiles,
    this.currentUid,
  });

  final ImagePicker? picker;
  final UserProfileService? profiles;
  final String? Function()? currentUid;

  @override
  State<QuickStartSetupScreen> createState() => _QuickStartSetupScreenState();
}

class _QuickStartSetupScreenState extends State<QuickStartSetupScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _searching = TextEditingController();
  final TextEditingController _providing = TextEditingController();

  XFile? _photo;
  ({String uid, String url})? _uploaded;
  int _step = 0;
  String? _saveStatus;
  bool get _saving => _saveStatus != null;
  String? get _uid => widget.currentUid == null
      ? FirebaseAuth.instance.currentUser?.uid
      : widget.currentUid!();

  @override
  void dispose() {
    _name.dispose();
    _searching.dispose();
    _providing.dispose();
    super.dispose();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickSelfie() async {
    if (!ImagePickerGuard.tryAcquire()) {
      _message("The image picker is already open.");
      return;
    }
    try {
      final picker = widget.picker ?? ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1400,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _photo = picked;
        _uploaded = null;
      });
    } catch (error) {
      if (mounted) _message("Could not select the selfie: $error");
    } finally {
      ImagePickerGuard.release();
    }
  }

  bool _validateCurrentStep() {
    final message = switch (_step) {
      0 when _name.text.trim().isEmpty => "Enter your name to continue.",
      1 when _photo == null => "Choose a selfie to continue.",
      2 when _searching.text.trim().isEmpty =>
        "Enter what you are looking for.",
      3 when _providing.text.trim().isEmpty =>
        "Enter what you can provide before finishing.",
      _ => null,
    };
    if (message == null) return true;
    _message(message);
    UiTelemetryService.instance.log(
      "quick_setup_step_blocked",
      meta: {"step": "$_step"},
    );
    return false;
  }

  void _next() {
    if (!_validateCurrentStep()) return;
    if (_step < 3) {
      UiTelemetryService.instance.log(
        "quick_setup_step_completed",
        meta: {"step": _step.toString()},
      );
      setState(() => _step += 1);
    }
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step -= 1);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_validateCurrentStep()) return;

    final uid = _uid;
    if (uid == null || uid.isEmpty) {
      _message("Sign in again before saving your profile.");
      return;
    }

    setState(() => _saveStatus = "Saving profile...");
    UiTelemetryService.instance.log("quick_setup_submit_start");
    try {
      final photoFile = _photo;
      if (photoFile == null) {
        throw StateError("Please select a selfie photo.");
      }

      final profiles = widget.profiles ?? UserProfileService.instance;
      var photoUrl = _uploaded?.uid == uid ? _uploaded?.url : null;
      if (photoUrl == null) {
        setState(() => _saveStatus = "Uploading selfie...");
        photoUrl = await profiles
            .uploadProfilePhoto(uid: uid, file: photoFile)
            .timeout(
              const Duration(seconds: 30),
              onTimeout: () => throw TimeoutException(
                "Selfie upload timed out. Check your connection and try again.",
              ),
            );
        if (!mounted) return;
        if (photoUrl.trim().isEmpty)
          throw StateError("Selfie upload returned no photo.");
        _uploaded = (uid: uid, url: photoUrl);
        setState(() => _saveStatus = "Saving profile...");
      }
      if (_uid != uid)
        throw StateError("Your account changed. Reopen profile setup.");

      final searchingText = _searching.text.trim();
      final providingText = _providing.text.trim();

      await profiles.upsertProfile(
        uid: uid,
        displayName: _name.text.trim(),
        photoUrl: photoUrl,
        searchingText: searchingText,
        providingText: providingText,
        searchingFor: <String>[searchingText],
        canProvide: <String>[providingText],
      );

      if (!mounted || _uid != uid) return;
      await saveFirstUse(
        context,
        () =>
            FirstUseService.forUser(uid)
                .markComplete(['profile', 'keywords'])
                .timeout(const Duration(seconds: 5)),
      );
      if (!mounted || _uid != uid) return;
      UiTelemetryService.instance.log("quick_setup_submit_success");
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamedAndRemoveUntil("/auth", (route) => false);
    } catch (e) {
      UiTelemetryService.instance.log(
        "quick_setup_submit_failed",
        meta: {"error": e.toString()},
      );
      if (!mounted) return;
      final reason = e is StateError
          ? e.message
          : e is TimeoutException
          ? e.message
          : e.toString();
      _message("Quick setup failed: $reason");
    } finally {
      if (mounted) setState(() => _saveStatus = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text("Quick setup")),
      body: Stepper(
        currentStep: _step,
        onStepContinue: _step == 3 ? _save : _next,
        onStepCancel: _back,
        controlsBuilder: (context, details) {
          final bool last = _step == 3;
          return Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: _saving ? null : details.onStepContinue,
                child: Text(_saveStatus ?? (last ? "Finish" : "Continue")),
              ),
              if (_step > 0)
                OutlinedButton(
                  onPressed: _saving ? null : details.onStepCancel,
                  child: const Text("Back"),
                ),
            ],
          );
        },
        steps: [
          Step(
            title: const Text("Name"),
            isActive: _step >= 0,
            content: TextField(
              controller: _name,
              enabled: !_saving,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: "Your name",
                hintText: "How people will see you in Prox",
              ),
            ),
          ),
          Step(
            title: const Text("Selfie"),
            isActive: _step >= 1,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_photo != null)
                  Text(
                    "Selected: ${_photo!.name}",
                    style: theme.textTheme.bodySmall,
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickSelfie,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(
                    _photo == null ? "Choose selfie" : "Change selfie",
                  ),
                ),
              ],
            ),
          ),
          Step(
            title: const Text("Searching for"),
            isActive: _step >= 2,
            content: TextField(
              controller: _searching,
              enabled: !_saving,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: "What do you want right now?",
                hintText: "Example: car jump, moving help, coffee meetup",
              ),
            ),
          ),
          Step(
            title: const Text("Can provide"),
            isActive: _step >= 3,
            content: TextField(
              controller: _providing,
              enabled: !_saving,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: "What can you provide right now?",
                hintText: "Example: rideshare, tutoring, handyman help",
              ),
            ),
          ),
        ],
      ),
    );
  }
}
