import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sykepticals_injector/screens/restore_screen.dart';
import 'package:sykepticals_injector/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.sykepticals.injector/engine');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  testWidgets(
    'root setup requests permission only after a tap and waits for the result',
    (tester) async {
      final state = AppState();
      final authorization = Completer<String>();
      var requests = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'requestRootAccess') {
          requests++;
          return authorization.future;
        }
        if (call.method == 'findGame') {
          return {
            'packageName': 'com.mobile.legends',
            'assetsDir':
                '/storage/emulated/0/Android/data/com.mobile.legends/files/dragon2017/assets',
            'dataDir':
                '/data/user/0/com.mobile.legends/files/dragon2017/assets',
          };
        }
        throw PlatformException(code: 'UNEXPECTED', message: call.method);
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        state.dispose();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: state,
          child: const MaterialApp(home: RestoreScreen()),
        ),
      );
      expect(requests, 0);
      expect(find.text('Request root access'), findsOneWidget);

      await tester.ensureVisible(find.text('Request root access'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request root access'));
      await tester.pump();
      expect(requests, 1);
      expect(find.text('Checking root access...'), findsOneWidget);
      final pendingButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Checking root access...'),
      );
      expect(pendingButton.onPressed, isNull);

      authorization.complete('granted');
      await tester.pumpAndSettle();
      expect(find.text('Granted'), findsOneWidget);
      expect(find.text('Recheck root access'), findsOneWidget);
      expect(state.isReady, isTrue);
      expect(requests, 1);
    },
  );
}
