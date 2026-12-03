import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../models/device.dart';
import '../services/auth_service.dart';
import '../services/device_service.dart';

/// A dialog in which the user gives [device] a name of their own.
///
/// Saves the name itself, so that when saving fails the dialog stays open
/// with what the user typed and says what went wrong. Closes with the
/// renamed device once it is saved, and with null when the user cancels or
/// did not change the name. A 401 logs the user out, which sends them back
/// to the login screen.
class RenameDeviceDialog extends StatefulWidget {
  const RenameDeviceDialog({
    super.key,
    required this.device,
    required this.authService,
    required this.deviceService,
  });

  /// The longest name the API accepts, in characters. Spaces around the
  /// name do not count.
  static const maxNameLength = 40;

  final Device device;
  final AuthService authService;
  final DeviceService deviceService;

  /// Shows the dialog. Completes with the renamed device, or with null when
  /// the name was not changed.
  static Future<Device?> show(
    BuildContext context, {
    required Device device,
    required AuthService authService,
    required DeviceService deviceService,
  }) {
    return showDialog<Device>(
      context: context,
      builder: (context) => RenameDeviceDialog(
        device: device,
        authService: authService,
        deviceService: deviceService,
      ),
    );
  }

  @override
  State<RenameDeviceDialog> createState() => _RenameDeviceDialogState();
}

class _RenameDeviceDialogState extends State<RenameDeviceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.device.name);

  bool _submitting = false;

  /// The server's message for the name field.
  String? _nameError;

  /// Any other failure, shown below the field.
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// The same rules as the API has, so most mistakes never leave the phone.
  String? _validate(String? value) {
    final name = (value ?? '').trim();

    if (name.isEmpty) return 'Vul een naam in.';
    // Counted like the API does: in characters, not in UTF-16 code units.
    if (name.runes.length > RenameDeviceDialog.maxNameLength) {
      return 'Een naam mag maximaal '
          '${RenameDeviceDialog.maxNameLength} tekens hebben.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) return;

    setState(() {
      _nameError = null;
      _error = null;
    });
    if (!_formKey.currentState!.validate()) return;

    final name = _name.text.trim();
    final navigator = Navigator.of(context);

    if (name == widget.device.name) {
      navigator.pop();
      return;
    }

    setState(() => _submitting = true);
    try {
      final renamed = await widget.deviceService.renameDevice(
        widget.device.id,
        name,
      );
      if (mounted) navigator.pop(renamed);
    } on UnauthenticatedException {
      if (mounted) navigator.pop();
      await widget.authService.logout();
    } on ValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _nameError = e.firstErrorFor('name') ?? e.message;
        _submitting = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        // Without a status the request never got an answer; the message
        // then says why, in Dutch (no connection, too slow).
        _error = e.statusCode == null
            ? e.message
            : 'Het is niet gelukt om de naam op te slaan. Probeer het '
                  'opnieuw.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // While saving the dialog stays: closing it then would lose the answer.
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: const Text('Naam wijzigen'),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                readOnly: _submitting,
                decoration: InputDecoration(
                  labelText: 'Naam',
                  helperText:
                      'Maximaal ${RenameDeviceDialog.maxNameLength} tekens',
                  errorText: _nameError,
                  errorMaxLines: 3,
                ),
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  // The server's verdict was about the previous name.
                  if (_nameError != null) setState(() => _nameError = null);
                },
                onFieldSubmitted: (_) => _submit(),
                validator: _validate,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Opslaan'),
          ),
        ],
      ),
    );
  }
}
