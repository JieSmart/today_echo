/// 首次启动引导：隐私说明 → 麦克风权限（PermissionGateway）→ 下载模型；
/// 完成后写 settings.onboardingDone = true。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';

/// 引导页。
final class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key, this.onFinished});

  /// 完成后的回调（演示入口里用于切换到主界面；App 内由 settings 变化驱动）。
  final VoidCallback? onFinished;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

final class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  int _step = 0;
  bool _micGranted = false;
  bool _notificationsGranted = false;
  ModelDownloadProgress? _progress;
  bool _modelsReady = false;
  String? _error;
  StreamSubscription<ModelDownloadProgress>? _downloadSub;

  @override
  void dispose() {
    unawaited(_downloadSub?.cancel());
    super.dispose();
  }

  Future<void> _requestPermissions() async {
    final gateway = ref.read(permissionGatewayProvider);
    try {
      final mic = await gateway.requestMicrophone();
      final notifications = await gateway.requestNotifications();
      if (mounted) {
        setState(() {
          _micGranted = mic;
          _notificationsGranted = notifications;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    }
  }

  void _startDownload() {
    _downloadModels(ref.read(modelManagerProvider));
  }

  Future<void> _downloadModels(ModelManager manager) async {
    try {
      final ready = await manager.isReady();
      if (ready) {
        if (mounted) {
          setState(() => _modelsReady = true);
        }
        return;
      }
      unawaited(_downloadSub?.cancel());
      _downloadSub = manager.ensureAll().listen(
        (progress) {
          if (mounted) {
            setState(() => _progress = progress);
          }
        },
        onDone: () {
          if (mounted) {
            setState(() {
              _modelsReady = true;
              _progress = null;
            });
          }
        },
        onError: (Object error) {
          if (mounted) {
            setState(() => _error = error.toString());
          }
        },
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    }
  }

  Future<void> _finish() async {
    final settings = await ref.read(settingsRepositoryProvider).load();
    await ref.read(settingsRepositoryProvider).save(settings.copyWith(onboardingDone: true));
    widget.onFinished?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final canContinue = switch (_step) {
      0 => true,
      1 => _micGranted,
      _ => _modelsReady,
    };

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Expanded(
                  child: Stepper(
                    currentStep: _step,
                    controlsBuilder: (context, details) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Row(
                          children: [
                            if (_step < 2)
                              FilledButton(
                                key: const Key('onboarding-next'),
                                onPressed: canContinue ? details.onStepContinue : null,
                                child: Text(l10n.onboardingNext),
                              )
                            else
                              FilledButton(
                                key: const Key('onboarding-finish'),
                                onPressed: canContinue ? () => _finish() : null,
                                child: Text(l10n.onboardingStart),
                              ),
                            const SizedBox(width: 8),
                            if (_step > 0)
                              TextButton(
                                onPressed: details.onStepCancel,
                                child: Text(l10n.onboardingBack),
                              ),
                          ],
                        ),
                      );
                    },
                    onStepContinue: () => setState(() => _step = (_step + 1).clamp(0, 2)),
                    onStepCancel: () => setState(() => _step = (_step - 1).clamp(0, 2)),
                    steps: [
                      Step(
                        isActive: _step >= 0,
                        title: Text(l10n.onboardingPrivacyTitle),
                        content: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(l10n.onboardingPrivacyBody),
                        ),
                      ),
                      Step(
                        isActive: _step >= 1,
                        title: Text(l10n.onboardingMicTitle),
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.onboardingMicBody),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                if (_micGranted) ...[
                                  Icon(LucideIcons.check, color: scheme.primary),
                                  const SizedBox(width: 8),
                                  Text(l10n.onboardingMicGranted),
                                ] else
                                  FilledButton(
                                    key: const Key('request-mic'),
                                    onPressed: _requestPermissions,
                                    child: Text(l10n.onboardingRequestMic),
                                  ),
                                if (_notificationsGranted) ...[
                                  const SizedBox(width: 16),
                                  Icon(LucideIcons.check, color: scheme.primary),
                                  const SizedBox(width: 8),
                                  Text(l10n.onboardingNotificationGranted),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      Step(
                        isActive: _step >= 2,
                        title: Text(l10n.onboardingModelTitle),
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.onboardingModelBody),
                            const SizedBox(height: 12),
                            if (_modelsReady)
                              Row(
                                children: [
                                  Icon(LucideIcons.check, color: scheme.primary),
                                  const SizedBox(width: 8),
                                  Text(l10n.onboardingModelReady),
                                ],
                              )
                            else if (_progress != null)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(l10n.downloadingModel(_progress!.kind.name)),
                                  LinearProgressIndicator(
                                    value: _progress!.totalBytes > 0
                                        ? _progress!.receivedBytes / _progress!.totalBytes
                                        : null,
                                  ),
                                ],
                              )
                            else
                              FilledButton.icon(
                                key: const Key('onboarding-download'),
                                onPressed: _startDownload,
                                icon: const Icon(LucideIcons.download, size: 18),
                                label: Text(l10n.downloadModels),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_error!, style: TextStyle(color: scheme.error)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
