import 'dart:async';

import 'package:flutter/material.dart';
import 'package:french_vocab_mobile/features/auth/presentation/login_screen.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    required this.controller,
    required this.authenticatedBuilder,
    super.key,
  });

  final SessionAppController controller;
  final WidgetBuilder authenticatedBuilder;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.initialize());
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        if (!widget.controller.initialized) {
          return const _StartupScreen();
        }
        if (widget.controller.isAuthenticated) {
          return widget.authenticatedBuilder(context);
        }
        return LoginScreen(controller: widget.controller);
      },
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Center(
          child: SizedBox.square(
            dimension: 32,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        ),
      ),
    );
  }
}
