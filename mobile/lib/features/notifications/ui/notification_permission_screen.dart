import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';
import '../../intro/data/intro_storage.dart';

class NotificationPermissionScreen extends ConsumerStatefulWidget {
  const NotificationPermissionScreen({super.key});

  @override
  ConsumerState<NotificationPermissionScreen> createState() =>
      _NotificationPermissionScreenState();
}

class _NotificationPermissionScreenState
    extends ConsumerState<NotificationPermissionScreen> {
  bool _submitting = false;

  Future<void> _allow() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    await ref.read(notificationPermissionProvider.notifier).request();
    await ref.read(introStorageProvider).markNotificationPromptSeen();
    if (mounted) {
      context.go('/');
    }
  }

  Future<void> _skip() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    ref.read(notificationPermissionProvider.notifier).setDeclined();
    await ref.read(introStorageProvider).markNotificationPromptSeen();
    if (mounted) {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.foam,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AppColors.shallow,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Symbols.notifications_active,
                  size: 32,
                  color: AppColors.current,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const Text(
                'Pengingat jadwal pakan',
                style: AppTextStyles.screenTitle,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Aktifkan notifikasi supaya kamu diingatkan saat jadwal pakan.',
                style: AppTextStyles.body.copyWith(color: AppColors.muted),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _submitting ? null : _allow,
                child: const Text('Aktifkan notifikasi'),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: _submitting ? null : _skip,
                child: const Text('Nanti saja'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
