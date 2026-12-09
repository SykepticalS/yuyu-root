import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../brand/app_brand.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/utility_widgets.dart';

class RestoreScreen extends StatelessWidget {
  const RestoreScreen({super.key});

  Future<void> _confirmAdvancedRestore(BuildContext context) async {
    final state = context.read<AppState>();
    final count = state.restoreTargetCount;
    final shizuku = state.accessMethod == AccessMethod.shizuku;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(shizuku ? 'External restore?' : 'Advanced restore?'),
        content: Text(
          '${shizuku ? 'Clears the external repair marker' : 'Clears external and private repair markers'} '
          'and re-injects the $count currently injected skin(s). '
          '${shizuku ? 'Private game repair markers require Root and are kept when using Shizuku. ' : ''}'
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
    final shizuku = state.accessMethod == AccessMethod.shizuku;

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
            _AccessMethodCard(state: state),
            const SizedBox(height: 18),
            _EnvironmentCard(state: state),
            const SizedBox(height: 18),
            _AccessGuideCard(state: state),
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
                    shizuku
                        ? 'Clear the external repair marker, then reapply your active skins after the game repairs or replaces them.'
                        : 'Reapply your active skins after the game repairs or replaces them. '
                            'This clears external and private repair markers, then re-injects the skins currently marked as active.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: context.appOnSurfaceVariant,
                    ),
                  ),
                  if (shizuku) ...[
                    const SizedBox(height: 14),
                    const UtilityNotice(
                      icon: Icons.info_outline_rounded,
                      message:
                          'Private game repair markers require Root. Shizuku restores external files only.',
                    ),
                  ],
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
                              ? 'Complete access setup to enable restore.'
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

class _AccessMethodCard extends StatelessWidget {
  final AppState state;

  const _AccessMethodCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final busy = state.operation.running ||
        state.requestingAccess ||
        state.switchingAccessMethod;
    return UtilityCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const UtilitySectionHeading(title: 'Access method'),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 260 ||
                  MediaQuery.textScalerOf(context).scale(12) > 18;
              final options = [
                for (final method in AccessMethod.values)
                  _AccessMethodOption(
                    method: method,
                    selected: state.accessMethod == method,
                    enabled: !busy,
                    onSelected: () => state.setAccessMethod(method),
                  ),
              ];
              if (stacked) {
                return Column(
                  children: [
                    options[0],
                    const SizedBox(height: 10),
                    options[1],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: options[0]),
                  const SizedBox(width: 10),
                  Expanded(child: options[1]),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            state.switchingAccessMethod
                ? 'Updating your selected access method...'
                : state.operation.running
                    ? 'You can switch methods when the current operation finishes.'
                    : state.requestingAccess
                        ? 'Wait for this access check to finish before switching methods.'
                        : 'Your choice is saved. Grant access below when you’re ready.',
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              color: context.appOnSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccessMethodOption extends StatelessWidget {
  final AccessMethod method;
  final bool selected;
  final bool enabled;
  final VoidCallback onSelected;

  const _AccessMethodOption({
    required this.method,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final root = method == AccessMethod.root;
    final color = selected ? context.appPrimary : context.appOnSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: '${root ? 'Root' : 'Shizuku'} access method',
      child: Material(
        color: selected
            ? context.appPrimary.withValues(alpha: .1)
            : context.appSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected
                ? context.appPrimary.withValues(alpha: .6)
                : context.appCardBorder,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('access-method-${method.name}'),
          onTap: enabled && !selected ? onSelected : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      root ? Icons.shield_outlined : Icons.hub_outlined,
                      size: 19,
                      color: color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        root ? 'Root' : 'Shizuku',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? context.appOnSurface
                              : context.appOnSurfaceVariant,
                        ),
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.check_circle_rounded, size: 15, color: color),
                    ],
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  root ? 'Root manager' : 'No root required',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.4,
                    color: context.appOnSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EnvironmentCard extends StatelessWidget {
  final AppState state;

  const _EnvironmentCard({required this.state});

  Future<void> _openShizuku(BuildContext context) async {
    final opened = await state.openShizuku();
    if (!context.mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not open Shizuku. Install or open the Shizuku app, then return to Setup.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = state.game;
    final shizuku = state.accessMethod == AccessMethod.shizuku;
    final busy = state.requestingAccess ||
        state.switchingAccessMethod ||
        state.operation.running;
    final granted = state.accessState == 'granted' &&
        !state.requestingAccess &&
        !state.switchingAccessMethod;
    final accessLabel = shizuku ? 'Shizuku access' : 'root access';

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
                      state.switchingAccessMethod
                          ? 'Switching access method'
                          : state.requestingAccess
                              ? 'Awaiting permission'
                              : state.isReady
                                  ? 'Ready to inject'
                                  : 'Let’s get connected',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${state.accessMethodLabel} connection',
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
            icon: shizuku ? Icons.hub_outlined : Icons.key_outlined,
            title: '${state.accessMethodLabel} access',
            detail: state.accessStateLabel,
            ok: granted,
          ),
          const SizedBox(height: 20),
          Text(
            state.requestingAccess
                ? shizuku
                    ? 'Approve this app in the Shizuku permission dialog. This screen updates when the check finishes.'
                    : 'Approve the request in your root manager. This screen updates when the check finishes.'
                : state.accessMessage,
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
            onPressed: busy ? null : () => state.requestAccess(),
            icon: Icon(
              state.requestingAccess || state.switchingAccessMethod
                  ? Icons.hourglass_top_rounded
                  : shizuku
                      ? Icons.hub_outlined
                      : Icons.shield_outlined,
              size: 19,
            ),
            label: Text(
              state.switchingAccessMethod
                  ? 'Switching access method...'
                  : state.requestingAccess
                      ? 'Checking $accessLabel...'
                      : state.accessState == 'granted'
                          ? 'Recheck $accessLabel'
                          : 'Request $accessLabel',
            ),
          ),
          if (shizuku && !granted) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: busy ? null : () => _openShizuku(context),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Open Shizuku'),
            ),
          ],
          if (game == null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: busy ? null : () => state.refreshEnv(),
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

class _AccessGuideCard extends StatelessWidget {
  final AppState state;

  const _AccessGuideCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final shizuku = state.accessMethod == AccessMethod.shizuku;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return UtilityCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: PageStorageKey('${state.accessMethod.name}-setup-guide'),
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
        title: Text(
          '${state.accessMethodLabel} setup guide',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          state.accessState == 'granted'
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
                  shizuku
                      ? 'Shizuku must be installed and its service running. Approve this app in Shizuku to use your selected access method.'
                      : 'An already rooted device is required. Root is used while checking access or changing game files.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    color: context.appOnSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                _GuideStep(
                  number: '1',
                  text: shizuku
                      ? 'Open Shizuku and follow its setup guide to start the service.'
                      : 'Check that your root manager works and allows apps to request root.',
                ),
                _GuideStep(
                  number: '2',
                  text: shizuku
                      ? 'Return here, tap “Request Shizuku access” and approve ${AppBrand.name}.'
                      : 'Tap “Request root access” and approve ${AppBrand.name}.',
                ),
                _GuideStep(
                  number: '3',
                  text: shizuku
                      ? 'If denied, check this app’s permission in Shizuku and request access again.'
                      : 'If denied, allow ${AppBrand.name} in your root manager and request access again.',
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
