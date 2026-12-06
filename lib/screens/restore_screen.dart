import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_drawer_button.dart';

class RestoreScreen extends StatelessWidget {
  const RestoreScreen({super.key});

  Future<void> _confirmAdvancedRestore(BuildContext context) async {
    final state = context.read<AppState>();
    final count = state.restoreTargetCount;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Setup & Restore'),
        leading: const AppDrawerButton(),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _EnvironmentCard(state: state),
          const SizedBox(height: 16),
          _RootGuideCard(state: state),
          const SizedBox(height: 16),
          _Card(
            icon: Icons.restore,
            color: context.appSecondary,
            title: 'Advanced restore',
            subtitle:
                'Clears the game repair markers then re-injects every skin '
                'currently marked as active. Use this after the game repaired or '
                'reverted skins.',
            trailing: FilledButton(
              onPressed:
                  !state.isReady || state.restoreTargetCount == 0 || running
                  ? null
                  : () => _confirmAdvancedRestore(context),
              child: const Text('Run'),
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Make sure Mobile Legends: Bang Bang is fully closed before running '
              'any restore or injection operation.',
              style: TextStyle(
                fontSize: 12,
                color: context.appOnSurfaceVariant,
              ),
            ),
          ),
        ],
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.gradientStart, AppColors.gradientEnd],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Environment',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _EnvRow(
            icon: Icons.sports_esports,
            label: 'Game',
            value: game == null ? 'Not detected' : game.packageName,
            ok: game != null,
          ),
          _EnvRow(
            icon: Icons.shield_outlined,
            label: 'Root access',
            value: state.rootStateLabel,
            ok: state.rootState == 'granted' && !state.requestingRoot,
          ),
          const SizedBox(height: 10),
          Text(
            state.requestingRoot
                ? 'Approve the request in your root manager. This screen will update when the check finishes.'
                : state.rootAccessMessage,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (state.environmentError != null) ...[
            const SizedBox(height: 8),
            Text(
              state.environmentError!,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: state.requestingRoot || state.operation.running
                ? null
                : () => context.read<AppState>().requestRootAccess(),
            icon: state.requestingRoot
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.shield_outlined),
            label: Text(
              state.requestingRoot
                  ? 'Checking root access...'
                  : state.rootState == 'granted'
                  ? 'Recheck root access'
                  : 'Request root access',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.gradientEnd,
            ),
          ),
          if (game == null) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: state.operation.running || state.requestingRoot
                  ? null
                  : () => context.read<AppState>().refreshEnv(),
              icon: const Icon(Icons.refresh, color: Colors.white),
              label: const Text(
                'Check game again',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EnvRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool ok;

  const _EnvRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.ok,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.white.withValues(alpha: 0.85)),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: ok ? Colors.white : context.appWarning,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget trailing;

  const _Card({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              trailing,
            ],
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              color: context.appOnSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _RootGuideCard extends StatelessWidget {
  final AppState state;

  const _RootGuideCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final isGranted = state.rootState == 'granted';

    return ExpansionTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      collapsedShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      backgroundColor: context.appSurface,
      collapsedBackgroundColor: context.appSurface,
      leading: Icon(
        Icons.help_outline,
        color: isGranted ? context.appSuccess : context.appPrimaryDark,
      ),
      title: const Text(
        'Root setup guide',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        'Authorize Yuyu Root in your root manager',
        style: TextStyle(
          fontSize: 12,
          color: isGranted ? context.appSuccess : context.appOnSurfaceVariant,
        ),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(height: 16),
              const Text(
                'This edition requires an already rooted device. Root is used only while checking access or changing game files.',
                style: TextStyle(fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 10),
              _stepItem(
                '1',
                'Check that your root manager is working and allows apps to request root.',
              ),
              _stepItem(
                '2',
                'Tap "Request root access" above and approve Yuyu Root.',
              ),
              _stepItem(
                '3',
                'If denied, allow Yuyu Root in your root manager and request access again.',
              ),
              _stepItem(
                '4',
                'Close Mobile Legends before injecting or restoring assets.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stepItem(String number, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.gradientStart,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}
