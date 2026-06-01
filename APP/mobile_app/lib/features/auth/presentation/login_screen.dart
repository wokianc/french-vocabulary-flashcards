import 'package:flutter/material.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({required this.controller, super.key});

  final SessionAppController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _serverUrl = TextEditingController();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _credential = TextEditingController();
  bool _registerMode = false;
  String? _localMessage;

  @override
  void dispose() {
    _serverUrl.dispose();
    _username.dispose();
    _displayName.dispose();
    _credential.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final canSubmit = !controller.busy && controller.connection != null;
        final canRegister = controller.canRegisterOnCurrentServer;
        final message = _localMessage ?? controller.message;

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
              children: <Widget>[
                const SizedBox(height: AppSpacing.largeGap),
                Text(
                  'French Vocabulary',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                AppStatusPill(
                  label: controller.statusText,
                  tone: _toneFor(controller.statusSeverity),
                ),
                if (message != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sectionGap),
                  _MessageBanner(message: message),
                ],
                const SizedBox(height: AppSpacing.largeGap),
                _ServerPanel(
                  controller: controller,
                  serverUrlController: _serverUrl,
                  onConnect: _connectManual,
                ),
                const SizedBox(height: AppSpacing.largeGap),
                TextField(
                  key: const ValueKey<String>('login-username-field'),
                  controller: _username,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Username'),
                ),
                if (_registerMode) ...<Widget>[
                  const SizedBox(height: AppSpacing.sectionGap),
                  TextField(
                    key: const ValueKey<String>('login-display-name-field'),
                    controller: _displayName,
                    textInputAction: TextInputAction.next,
                    decoration:
                        const InputDecoration(labelText: 'Display name'),
                  ),
                ],
                const SizedBox(height: AppSpacing.sectionGap),
                TextField(
                  key: const ValueKey<String>('login-password-field'),
                  controller: _credential,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(labelText: 'Password'),
                  onSubmitted: (_) => _submit(canSubmit, canRegister),
                ),
                const SizedBox(height: AppSpacing.largeGap),
                AppActionButton(
                  key: const ValueKey<String>('login-submit-button'),
                  label: _registerMode ? 'Register' : 'Login',
                  icon: _registerMode ? Icons.person_add_alt : Icons.login,
                  onPressed: canSubmit && (!_registerMode || canRegister)
                      ? () => _submit(canSubmit, canRegister)
                      : null,
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                TextButton(
                  key: const ValueKey<String>('login-toggle-register-button'),
                  onPressed: canRegister
                      ? () => setState(() {
                            _registerMode = !_registerMode;
                            _localMessage = null;
                          })
                      : null,
                  child: Text(
                    _registerMode ? 'Use existing account' : 'Create account',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submit(bool canSubmit, bool canRegister) async {
    if (!canSubmit || (_registerMode && !canRegister)) {
      return;
    }
    final username = _username.text.trim();
    final secretText = _credential.text;
    if (username.isEmpty) {
      _setLocalMessage('Enter username.');
      return;
    }
    if (_registerMode && _displayName.text.trim().isEmpty) {
      _setLocalMessage('Enter display name.');
      return;
    }
    if (secretText.isEmpty) {
      _setLocalMessage('Enter password.');
      return;
    }
    _setLocalMessage(null);
    if (_registerMode) {
      await widget.controller.register(
        username: username,
        displayName: _displayName.text.trim(),
        password: secretText,
      );
    } else {
      await widget.controller.login(username: username, password: secretText);
    }
    if (!mounted) {
      return;
    }
    if (widget.controller.isAuthenticated) {
      _credential.clear();
    }
  }

  Future<void> _connectManual() async {
    final input = _serverUrl.text.trim();
    if (input.isEmpty) {
      _setLocalMessage('Enter a server URL.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _setLocalMessage(null);
    await widget.controller.connectManual(input);
  }

  void _setLocalMessage(String? message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _localMessage = message;
    });
  }
}

class _ServerPanel extends StatelessWidget {
  const _ServerPanel({
    required this.controller,
    required this.serverUrlController,
    required this.onConnect,
  });

  final SessionAppController controller;
  final TextEditingController serverUrlController;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final connection = controller.connection;
    final connectedUrl = connection?.uri.toString();

    return AppSectionSurface(
      backgroundColor: AppColors.deepNavySurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Server',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              AppIconButton(
                semanticLabel: 'Search for local server',
                icon: Icons.wifi_find_outlined,
                onPressed: controller.busy ? null : controller.discoverServer,
              ),
            ],
          ),
          if (connectedUrl != null) ...<Widget>[
            const SizedBox(height: AppSpacing.gapSmall),
            Text(
              connectedUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          TextField(
            key: const ValueKey<String>('login-server-url-field'),
            controller: serverUrlController,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Manual server URL',
              hintText: 'http://192.168.x.x:8765',
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          AppActionButton(
            key: const ValueKey<String>('login-connect-button'),
            label: 'Connect',
            icon: Icons.link,
            tone: AppActionButtonTone.secondary,
            onPressed: controller.busy ? null : onConnect,
          ),
        ],
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(AppRadii.medium),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.dangerText,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

AppStatusTone _toneFor(AppStatusSeverity severity) {
  return switch (severity) {
    AppStatusSeverity.neutral => AppStatusTone.neutral,
    AppStatusSeverity.success => AppStatusTone.success,
    AppStatusSeverity.warning => AppStatusTone.warning,
    AppStatusSeverity.danger => AppStatusTone.danger,
  };
}
