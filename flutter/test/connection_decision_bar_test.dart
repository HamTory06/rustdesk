import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/desktop/widgets/connection_decision_bar.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Connection actions are distinct in ${brightness.name} mode',
        (tester) async {
      var accepted = 0;
      var cancelled = 0;
      Widget panel({bool passwordOnly = false}) => MaterialApp(
            theme: ThemeData(brightness: brightness, useMaterial3: false),
            home: Scaffold(
                body: SizedBox(
                    width: 284,
                    child: ConnectionDecisionBar(
                      acceptLabel: '수락',
                      cancelLabel: '취소',
                      onAccept: passwordOnly ? null : () => accepted++,
                      onCancel: () => cancelled++,
                    ))),
          );
      await tester.pumpWidget(panel());
      final buttons = find.byType(InkWell);
      expect(buttons, findsNWidgets(2));
      expect(tester.getSize(buttons.first), const Size(132, 38));
      expect(tester.getSize(buttons.last), tester.getSize(buttons.first));
      expect(
          tester.getTopLeft(buttons.last).dx -
              tester.getTopRight(buttons.first).dx,
          10);
      await tester.tap(find.text('수락'));
      expect([accepted, cancelled], [1, 0]);
      await tester.tap(find.text('취소'));
      expect([accepted, cancelled], [1, 1]);
      await tester.pumpWidget(panel(passwordOnly: true));
      expect(find.text('수락'), findsNothing);
      expect(tester.getSize(buttons).width, 274);
      expect(tester.takeException(), isNull);
    });
  }
}
