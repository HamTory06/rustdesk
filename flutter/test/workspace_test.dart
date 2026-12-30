import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/desktop/widgets/workspace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Home shortcuts keep their focus scope', (tester) async {
    final ids = FocusNode();
    final search = FocusNode();
    addTearDown(ids.dispose);
    addTearDown(search.dispose);
    var refresh = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ExplorerShortcuts(
      address: ids.requestFocus,
      search: search.requestFocus,
      refresh: () => refresh++,
      child: Column(
          children: [TextField(focusNode: ids), TextField(focusNode: search)]),
    ))));
    await tester.pumpAndSettle();
    for (final key in [LogicalKeyboardKey.keyF, LogicalKeyboardKey.keyL]) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(key == LogicalKeyboardKey.keyF ? search.hasFocus : ids.hasFocus,
          isTrue);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    expect(refresh, 1);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Explorer selection and resize in ${brightness.name}',
        (tester) async {
      final selection = ValueNotifier<DeviceSummary?>(null);
      final focus = FocusNode();
      final controller = TextEditingController();
      addTearDown(selection.dispose);
      addTearDown(focus.dispose);
      addTearDown(controller.dispose);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const device = DeviceSummary('123 456 789', 'Studio', 'Windows', true);
      selection.addListener(() => controller.text = selection.value?.id ?? '');
      final sidebar = ValueNotifier(true);
      addTearDown(sidebar.dispose);
      var connects = 0;
      var transfers = 0;
      await tester.pumpWidget(MaterialApp(
        theme: workspaceTheme(
            ThemeData(brightness: brightness, useMaterial3: false)),
        home: Scaffold(
            body: ExplorerSidebar(
                notifier: sidebar,
                child: ExplorerFrame(
                  address: TextField(controller: controller, focusNode: focus),
                  navigation: Column(children: [
                    ExplorerNavItem(Icons.history, 'Recent', () {},
                        selected: true),
                    ExplorerNavItem(Icons.star_outline, 'Favorites', () {}),
                  ]),
                  toolbar: Row(children: [
                    ExplorerButton(
                        Icons.add_circle_outline, 'Connect', () => connects++,
                        withLabel: true),
                    ExplorerButton(
                        Icons.folder_open, 'Transfer', () => transfers++,
                        withLabel: true),
                  ]),
                  content: DeviceSelection(
                      selection: selection,
                      child: const Column(children: [
                        SizedBox(
                            height: 30,
                            child: DeviceColumns(
                                header: true,
                                name: Text('Name'),
                                id: Text('ID'),
                                platform: Text('Platform'))),
                        SizedBox(
                            height: 30,
                            child: DeviceLine(
                                device: device, menu: Icon(Icons.more_horiz))),
                      ])),
                  preview: ValueListenableBuilder<DeviceSummary?>(
                      valueListenable: selection,
                      builder: (_, value, __) =>
                          Text(value?.name ?? 'Preview')),
                  status: const Text('Status'),
                  showPreview: true,
                ))),
      ));
      expect(find.text('Preview'), findsOneWidget);
      await tester.tap(find.text('Studio'));
      await tester.pumpAndSettle();
      expect(selection.value, device);
      expect(controller.text, device.id);
      expect(find.text('Studio'), findsNWidgets(2));
      await tester.tap(find.text('Connect'));
      await tester.tap(find.text('Transfer'));
      expect([connects, transfers], [1, 1]);
      await tester.enterText(find.byType(TextField), '987 654 321');
      sidebar.value = false;
      await tester.pumpAndSettle();
      expect(find.text('Recent'), findsNothing);
      expect(find.text('Studio'), findsNWidgets(2));
      sidebar.value = true;
      for (final width in [640.0, 740.0, 786.0, 800.0, 1024.0, 1920.0]) {
        await tester.binding.setSurfaceSize(Size(width, 560));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Studio'), findsNWidgets(width < 740 ? 1 : 2));
        expect(controller.text, '987 654 321');
        expect(focus.hasFocus, isTrue);
      }
    });
  }
}
