import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// A compact, persistent receipt for a running or completed file operation.
class OperationBanner extends StatelessWidget {
  const OperationBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final op =
        context.select<AppState, OperationState>((state) => state.operation);
    if (!op.running && op.message.isEmpty) return const SizedBox.shrink();
    final incompleteBatch = !op.running && op.total > 0 && op.done < op.total;
    final failed =
        op.message.startsWith('Failed') || (incompleteBatch && op.done == 0);
    final partial = incompleteBatch && !failed;
    final warning = op.message.contains('Warning:') || partial;
    final accent = op.running
        ? context.appPrimary
        : failed
            ? context.appError
            : warning
                ? context.appWarning
                : context.appSuccess;
    final progress = op.running && (op.stepTotal > 0 || op.total > 1);
    final title = op.running
        ? (op.message.startsWith('Saving') || op.message.startsWith('Clearing')
            ? 'Offline storage'
            : 'Applying your look')
        : partial
            ? 'Some skins need attention'
            : failed
                ? 'Couldn’t finish'
                : warning
                    ? 'Completed with a note'
                    : 'All set';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Semantics(
        liveRegion: !op.running,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: .32)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                        color: accent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(10)),
                    child: Icon(
                        op.running
                            ? Icons.auto_fix_high_rounded
                            : failed
                                ? Icons.error_outline_rounded
                                : warning
                                    ? Icons.info_outline_rounded
                                    : Icons.check_rounded,
                        size: 18,
                        color: accent),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: accent)),
                          const SizedBox(height: 3),
                          Text(op.message,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11,
                                  height: 1.45,
                                  color: context.appOnSurfaceVariant)),
                        ]),
                  ),
                  if (!op.running)
                    IconButton(
                        tooltip: 'Dismiss operation result',
                        onPressed: context.read<AppState>().dismissOperation,
                        icon: const Icon(Icons.close_rounded, size: 17)),
                ],
              ),
              if (progress) ...[
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: op.overallFraction),
                    duration: AppMotion.duration(context, 180),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) => LinearProgressIndicator(
                      value: value,
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(4),
                      color: accent,
                      backgroundColor: accent.withValues(alpha: .12),
                      semanticsLabel: op.stepLabel,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Row(children: [
                  Expanded(
                      child: Text(op.stepLabel,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: context.appOnSurfaceVariant))),
                  Text('${(op.overallFraction * 100).round()}%',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: accent)),
                  const SizedBox(width: 6),
                ]),
              ],
              if (!op.running &&
                  (failed || warning || op.message.contains('\n')))
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(title),
                        content: SingleChildScrollView(
                          child: SelectableText(op.message),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    ),
                    child: const Text('View details'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
