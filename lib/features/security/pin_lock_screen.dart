import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/pin_hash.dart';
import '../../core/widgets/app_ui.dart';

/// Full-screen 4-digit PIN gate shown on cold start / resume when a PIN is set.
class PinLockScreen extends StatefulWidget {
  final String pinHash;
  final VoidCallback onUnlocked;

  const PinLockScreen({
    super.key,
    required this.pinHash,
    required this.onUnlocked,
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _entered = '';
  String? _error;

  void _press(String digit) {
    if (_entered.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      _entered += digit;
      _error = null;
    });
    if (_entered.length == 4) {
      if (PinHash.verify(_entered, widget.pinHash)) {
        HapticFeedback.mediumImpact();
        widget.onUnlocked();
      } else {
        HapticFeedback.heavyImpact();
        setState(() {
          _entered = '';
          _error = 'Incorrect PIN. Try again.';
        });
      }
    }
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline, size: 40, color: colors.primary),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    'Enter PIN',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    'Unlock MoneyFlow to view your finances.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpace.lg),
                  _PinDots(length: _entered.length),
                  const SizedBox(height: AppSpace.sm),
                  SizedBox(
                    height: 22,
                    child: _error == null
                        ? null
                        : Text(
                            _error!,
                            style: TextStyle(color: colors.error, fontSize: 13),
                          ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  _PinKeypad(onDigit: _press, onBackspace: _backspace),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinDots extends StatelessWidget {
  final int length;
  const _PinDots({required this.length});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: '$length of 4 digits entered',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 4; i++)
            Container(
              width: 16,
              height: 16,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < length ? colors.primary : Colors.transparent,
                border: Border.all(
                  color: i < length ? colors.primary : colors.outline,
                  width: 2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PinKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  const _PinKeypad({required this.onDigit, required this.onBackspace});

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final d in row) _key(context, d, () => onDigit(d)),
              ],
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const SizedBox(width: 64, height: 64),
            _key(context, '0', () => onDigit('0')),
            SizedBox(
              width: 64,
              height: 64,
              child: IconButton(
                tooltip: 'Delete digit',
                onPressed: onBackspace,
                icon: const Icon(Icons.backspace_outlined),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _key(BuildContext context, String label, VoidCallback onTap) {
    return SizedBox(
      width: 64,
      height: 64,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
        ),
        onPressed: onTap,
        child: Text(
          label,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// Dialog for creating a new 4-digit PIN (with confirmation) or verifying an
/// existing PIN before changing or disabling it.
Future<String?> showPinSetupDialog(
  BuildContext context, {
  String? currentPinHash,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PinSetupDialog(currentPinHash: currentPinHash),
  );
}

class _PinSetupDialog extends StatefulWidget {
  final String? currentPinHash;
  const _PinSetupDialog({this.currentPinHash});

  @override
  State<_PinSetupDialog> createState() => _PinSetupDialogState();
}

class _PinSetupDialogState extends State<_PinSetupDialog> {
  final _ctrl = TextEditingController();
  late String _step = widget.currentPinHash != null ? 'verify' : 'enter';
  String? _firstPin;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _ctrl.text.trim();
    if (!PinHash.isValidFormat(value)) {
      setState(() => _error = 'Enter exactly 4 digits.');
      return;
    }
    if (_step == 'verify') {
      if (!PinHash.verify(value, widget.currentPinHash!)) {
        setState(() => _error = 'Incorrect current PIN.');
        return;
      }
      _ctrl.clear();
      setState(() {
        _step = 'enter';
        _error = null;
      });
      return;
    }
    if (_step == 'enter') {
      _firstPin = value;
      _ctrl.clear();
      setState(() {
        _step = 'confirm';
        _error = null;
      });
      return;
    }
    if (value != _firstPin) {
      _ctrl.clear();
      setState(() {
        _step = 'enter';
        _firstPin = null;
        _error = 'PINs did not match. Start again.';
      });
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      'verify' => 'Enter current PIN',
      'confirm' => 'Confirm new PIN',
      _ => 'Set 4-digit PIN',
    };
    return AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Stored locally as a salted hash. If you forget it, clearing app data is required to reset access.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              autofocus: true,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: '4-digit PIN',
                errorText: _error,
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(_step == 'confirm' ? 'Save PIN' : 'Next'),
        ),
      ],
    );
  }
}

/// Prompts for the current PIN before turning app lock off. Returns `true`
/// only when the entered PIN matches [pinHash].
Future<bool> showVerifyPinDialog(BuildContext context, String pinHash) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _VerifyPinDialog(pinHash: pinHash),
  );
  return result == true;
}

class _VerifyPinDialog extends StatefulWidget {
  final String pinHash;
  const _VerifyPinDialog({required this.pinHash});

  @override
  State<_VerifyPinDialog> createState() => _VerifyPinDialogState();
}

class _VerifyPinDialogState extends State<_VerifyPinDialog> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _check() {
    final value = _ctrl.text.trim();
    if (!PinHash.verify(value, widget.pinHash)) {
      setState(() => _error = 'Incorrect PIN.');
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Disable app PIN?'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        obscureText: true,
        maxLength: 4,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: 'Current 4-digit PIN',
          errorText: _error,
        ),
        onSubmitted: (_) => _check(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _check, child: const Text('Turn off')),
      ],
    );
  }
}
