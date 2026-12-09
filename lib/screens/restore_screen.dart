import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../brand/app_brand.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/utility_widgets.dart';

class RestoreScreen extends StatelessWidget {
  const RestoreScreen({super.key});

  Future<void> _confirmAdvancedRestore(BuildContext context) async {
    final state = context.read<AppState>();
    final count = state.restoreTargetCount;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Advanced restore?'),
        content: Text(
          'Clears repair markers and re-injects the $count currently injected skin(s). '
          'Cached archives are reused when valid, otherwise they are downloaded again. '
          'The game must be closed while this runs. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Run restore'),
          ),
        ],
      ),
    );
    if (ok == true) state.advancedRestore();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final running = state.operation.running;
    final count = state.restoreTargetCount;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const PageStorageKey('setup-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          children: [
            const UtilityPageHeader(
              eyebrow: 'Connection & control',
              title: 'Setup',
              description: 'Get connected. Keep your collection ready.',
              trailing: UtilityIconBadge(icon: Icons.tune_rounded),
            ),
            const SizedBox(height: 24),
            _EnvironmentCard(state: state),
            const SizedBox(height: 18),
            _RootGuideCard(state: state),
            const SizedBox(height: 28),
            const UtilitySectionHeading(title: 'Restore your setup'),
            const SizedBox(height: 14),
            UtilityCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UtilitySectionHeading(
                    title: 'Advanced restore',
                    trailing: UtilityStatusPill(
                      label: '$count active',
                      icon: Icons.layers_outlined,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Reapply your active skins after the game repairs or replaces them. '
                    'This clears repair markers, then re-injects the skins currently marked as active.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: context.appOnSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: !state.isReady || count == 0 || running
                          ? null
                          : () => _confirmAdvancedRestore(context),
                      icon: const Icon(Icons.restore_rounded, size: 19),
                      label: const Text('Reapply active skins'),
                    ),
                  ),
                  if (!state.isReady || count == 0 || running) ...[
                    const SizedBox(height: 10),
                    Text(
                      running
                          ? 'Available when the current operation finishes.'
                          : !state.isReady
                              ? 'Complete root setup to enable restore.'
                              : 'Apply a skin to make it available for restore.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.5,
                        color: context.appOnSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            const UtilityNotice(
              icon: Icons.pause_circle_outline_rounded,
              message:
                  'Close Mobile Legends completely before injecting or restoring assets.',
            ),
          ],
        ),
      ),
    );
  }
}

class _EnvironmentCard extends StatelessWidget {
  final AppState state;

  const _EnvironmentCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final game = state.game;
    final rootGranted = state.rootState == 'granted' && !state.requestingRoot;

    return UtilityCard(
      borderColor:
          state.isReady ? context.appPrimary.withValues(alpha: 0.3) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              UtilityIconBadge(
                icon: state.isReady
                    ? Icons.verified_user_outlined
                    : Icons.shield_outlined,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.isReady
                          ? 'Ready to inject'
                          : state.requestingRoot
                              ? 'Awaiting permission'
                              : 'Let’s get connected',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your device connection',
                      style: TextStyle(
                        fontSize: 11,
                        color: context.appOnSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _EnvironmentRow(
            icon: Icons.sports_esports_outlined,
            title: 'Mobile Legends',
            detail: game == null ? 'Game not detected' : game.packageName,
            ok: game != null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Divider(height: 1, color: context.appCardBorder),
          ),
          _EnvironmentRow(
            icon: Icons.key_outlined,
            title: 'Root access',
            detail: state.rootStateLabel,
            ok: rootGranted,
          ),
          const SizedBox(height: 20),
          Text(
            state.requestingRoot
                ? 'Approve the request in your root manager. This screen updates when the check finishes.'
                : state.rootAccessMessage,
            style: TextStyle(
              color: context.appOnSurfaceVariant,
              fontSize: 12,
              height: 1.6,
            ),
          ),
          if (state.environmentError != null) ...[
            const SizedBox(height: 12),
            UtilityNotice(
              icon: Icons.error_outline_rounded,
              message: state.environmentError!,
              color: context.appError,
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: state.requestingRoot || state.operation.running
                ? null
                : () => context.read<AppState>().requestRootAccess(),
            icon: Icon(
              state.requestingRoot
                  ? Icons.hourglass_top_rounded
                  : Icons.shield_outlined,
              size: 19,
            ),
            label: Text(
              state.requestingRoot
                  ? 'Checking root access...'
                  : state.rootState == 'granted'
                      ? 'Recheck root access'
                      : 'Request root access',
            ),
          ),
          if (game == null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: state.operation.running || state.requestingRoot
                  ? null
                  : () => context.read<AppState>().refreshEnv(),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Check for game again'),
            ),
          ],
        ],
      ),
    );
  }
}

class _EnvironmentRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final bool ok;

  const _EnvironmentRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.ok,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 22, color: context.appOnSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: context.appOnSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(
            ok
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 19,
            color: ok ? context.appSuccess : context.appOnSurfaceVariant,
          ),
        ],
      );
}

class _RootGuideCard extends StatelessWidget {
  final AppState state;

  const _RootGuideCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return UtilityCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: const PageStorageKey('root-setup-guide'),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        expansionAnimationStyle: AnimationStyle(
          duration: duration,
          reverseDuration: duration,
        ),
        leading: Icon(
          Icons.help_outline_rounded,
          color: context.appPrimary,
          size: 23,
        ),
        title: const Text(
          'Root setup guide',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          state.rootState == 'granted'
              ? 'Connected. Here if you need a refresher.'
              : 'A few steps to get you started',
          style: TextStyle(fontSize: 11, color: context.appOnSurfaceVariant),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Divider(height: 20, color: context.appCardBorder),
                Text(
                  'An already rooted device is required. Root is used while checking access or changing game files.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    color: context.appOnSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                const _GuideStep(
                  number: '1',
                  text:
                      'Check that your root manager works and allows apps to request root.',
                ),
                const _GuideStep(
                  number: '2',
                  text:
                      'Tap “Request root access” and approve ${AppBrand.name}.',
                ),
                const _GuideStep(
                  number: '3',
                  text:
                      'If denied, allow ${AppBrand.name} in your root manager and request access again.',
                ),
                const _GuideStep(
                  number: '4',
                  text:
                      'Close Mobile Legends before injecting or restoring assets.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  final String number;
  final String text;

  const _GuideStep({required this.number, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.appPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                number,
                style: TextStyle(
                  color: context.appPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child:
                  Text(text, style: const TextStyle(fontSize: 12, height: 1.6)),
            ),
          ],
        ),
      );
}
