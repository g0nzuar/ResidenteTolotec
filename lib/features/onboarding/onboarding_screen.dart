import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_info.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';

/// Pantalla de bienvenida (Stitch: "bienvenida"). Logo del ajolote, nombre,
/// eslogan y accesos a crear cuenta / iniciar sesión.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
                ),
                child: Image.asset(AppInfo.logoAsset, width: 96, height: 96),
              ),
              const SizedBox(height: 24),
              Text(AppInfo.name,
                  style: theme.textTheme.displaySmall?.copyWith(color: AppTheme.primary)),
              const SizedBox(height: 8),
              Text(
                AppInfo.tagline,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => context.go(Routes.register),
                child: const Text('Crear cuenta'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.go(Routes.login),
                child: const Text('Ya tengo cuenta'),
              ),
              const SizedBox(height: 16),
              Text(
                '© ${DateTime.now().year} ${AppInfo.name} · Innovación Comunitaria',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
