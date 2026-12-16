import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game_telemetry.dart';

Future<void> showGameTelemetry(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _TelemetryDialog(),
);

class _TelemetryDialog extends StatefulWidget {
  const _TelemetryDialog();

  @override
  State<_TelemetryDialog> createState() => _TelemetryDialogState();
}

class _TelemetryDialogState extends State<_TelemetryDialog> {
  String? _json;
  String? _status;
  bool _working = false;

  Future<void> _export() async {
    setState(() {
      _working = true;
      _status = null;
    });
    try {
      final json = await LocalGameTelemetry.instance.exportJson();
      if (!mounted) return;
      setState(() => _json = json);
      try {
        await Clipboard.setData(ClipboardData(text: json));
        if (mounted) setState(() => _status = 'JSON copied.');
      } on Exception {
        if (mounted) {
          setState(() => _status = 'Select and copy the JSON below.');
        }
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'Game data could not be exported.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear saved sessions?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _working = true);
    try {
      await LocalGameTelemetry.instance.clear();
      if (mounted) {
        setState(() {
          _json = null;
          _status = 'Saved sessions cleared.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Saved sessions could not be cleared.');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Game data'),
    scrollable: true,
    content: SizedBox(
      width: 470,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Adventure and puzzle games save anonymous play events on this device. You can copy or clear the saved sessions here.',
          ),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(liveRegion: true, child: Text(_status!)),
            ),
          if (_json != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                height: 155,
                child: SingleChildScrollView(
                  child: SelectableText(
                    _json!,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _working ? null : _clear,
        child: const Text('Clear data'),
      ),
      TextButton(
        onPressed: _working ? null : _export,
        child: const Text('Copy JSON'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  );
}
