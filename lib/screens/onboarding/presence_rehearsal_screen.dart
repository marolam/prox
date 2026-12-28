import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:prox/services/runtime_diagnostics_service.dart';
import 'package:prox/widgets/progress_checklist_screen.dart';
import 'package:prox/screens/review/checklist_content.dart';

class PresenceRehearsalScreen extends StatefulWidget {
  const PresenceRehearsalScreen({
    super.key,
    required this.uid,
    required this.onComplete,
    this.firestore,
  });
  final String uid;
  final VoidCallback onComplete;
  final FirebaseFirestore? firestore;

  @override
  State<PresenceRehearsalScreen> createState() => _PresenceRehearsalState();
}

class _PresenceRehearsalState extends State<PresenceRehearsalScreen> {
  bool _saving = false;

  Future<void> _continue() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await (widget.firestore ?? FirebaseFirestore.instance)
          .doc('users/${widget.uid}')
          .update({'presenceRehearsalSeen': true})
          .timeout(const Duration(seconds: 12));
    } catch (error, stack) {
      RuntimeDiagnosticsService.instance.record(
        error,
        stack,
        operation: 'Acknowledge presence rehearsal',
      );
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not confirm setup progress. Check your connection and try again.',
          ),
        ),
      );
      return;
    }
    if (mounted) widget.onComplete();
  }

  @override
  Widget build(BuildContext context) => ProgressChecklistScreen(
    title: 'Presence rehearsal',
    storageKey: 'presence.${widget.uid}',
    introduction: 'These are practice steps for later. Continue setup when you are ready.',
    steps: presenceRehearsalSteps,
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.all(16),
      child: FilledButton(
        onPressed: _saving ? null : _continue,
        child: Text(_saving ? 'Saving...' : 'Continue setup'),
      ),
    ),
  );
}
