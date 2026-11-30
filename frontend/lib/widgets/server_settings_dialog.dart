import 'package:flutter/material.dart';

import '../api_service.dart';
import '../l10n/app_strings.dart';

class ServerSettingsDialog extends StatefulWidget {
  const ServerSettingsDialog({super.key, required this.api});

  final ApiService api;

  static Future<bool?> show(BuildContext context, {required ApiService api}) {
    return showDialog<bool>(
      context: context,
      builder: (_) => ServerSettingsDialog(api: api),
    );
  }

  @override
  State<ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<ServerSettingsDialog> {
  late final TextEditingController _urlController;
  bool _testing = false;
  bool? _testOk;
  String? _statusText;

  static const _presets = <Map<String, String>>[
    {'label': 'Cloud (Azure)', 'url': ApiService.cloudUrl},
    {'label': 'USB / ADB', 'url': 'http://127.0.0.1:8000'},
    {'label': 'Wi-Fi LAN', 'url': 'http://192.168.1.7:8000'},
    {'label': 'Emulator', 'url': 'http://10.0.2.2:8000'},
  ];

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.api.baseUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    final s = context.l10n;
    final target = _urlController.text.trim();
    if (target.isEmpty) {
      setState(() {
        _testOk = false;
        _statusText = s.enterServerUrlError;
      });
      return;
    }

    setState(() {
      _testing = true;
      _testOk = null;
      _statusText = s.testingConnection;
    });

    final probe = ApiService(baseUrl: target);
    try {
      final data = await probe.health();
      if (mounted) {
        setState(() {
          _testOk = true;
          _statusText =
              'Connected · ${data['classes_count'] ?? 36} classes (${data['model_version'] ?? 'v2'})';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _testOk = false;
          _statusText = error.toString();
        });
      }
    } finally {
      probe.close();
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final s = context.l10n;
    return AlertDialog(
      title: Text(s.serverSettingsTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.serverSettingsDesc,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final preset in _presets)
                  ActionChip(
                    label: Text(preset['label']!),
                    onPressed: () {
                      setState(() {
                        _urlController.text = preset['url']!;
                        _testOk = null;
                        _statusText = null;
                      });
                    },
                  ),
                ActionChip(
                  label: Text(s.autoDetect),
                  onPressed: () {
                    widget.api.resetAutoDiscovery();
                    Navigator.of(context).pop(true);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                key: const Key('serverUrlField'),
                controller: _urlController,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: s.backendApiUrl,
                  hintText: 'http://127.0.0.1:8000',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('testConnectionButton'),
              onPressed: _testing ? null : _testConnection,
              icon: _testing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_find),
              label: Text(s.testConnection),
            ),
            if (_statusText != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _testOk == true
                      ? colors.primaryContainer
                      : _testOk == false
                          ? colors.errorContainer
                          : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _statusText!,
                  style: TextStyle(
                    fontSize: 12,
                    color: _testOk == true
                        ? colors.onPrimaryContainer
                        : _testOk == false
                            ? colors.onErrorContainer
                            : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          key: const Key('saveServerSettingsButton'),
          onPressed: () {
            final url = _urlController.text.trim();
            if (url.isNotEmpty) {
              widget.api.setBaseUrl(url);
            }
            Navigator.of(context).pop(true);
          },
          child: Text(s.saveAndReconnect),
        ),
      ],
    );
  }
}
