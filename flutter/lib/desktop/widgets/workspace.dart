import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ExplorerSidebar extends InheritedNotifier<ValueNotifier<bool>> {
  const ExplorerSidebar(
      {super.key, required super.notifier, required super.child});
  static bool visible(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ExplorerSidebar>()
          ?.notifier
          ?.value ??
      true;
}

class ExplorerShortcuts extends StatelessWidget {
  const ExplorerShortcuts(
      {super.key,
      required this.address,
      required this.search,
      required this.refresh,
      required this.child});
  final VoidCallback address, search, refresh;
  final Widget child;
  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyL, control: true):
              address,
          const SingleActivator(LogicalKeyboardKey.keyF, control: true): search,
          const SingleActivator(LogicalKeyboardKey.f5): refresh,
        },
        child: Focus(autofocus: true, child: child),
      );
}

/// Neutral window chrome, with blue reserved for actions and selection.
ThemeData workspaceTheme(ThemeData base) {
  final dark = base.brightness == Brightness.dark;
  final chrome = dark ? const Color(0xff202124) : const Color(0xfff7f8fa);
  final surface = dark ? const Color(0xff121214) : const Color(0xfffbfbfb);
  final tile = dark ? const Color(0xff262629) : Colors.white;
  final line = dark ? const Color(0xff393a3d) : const Color(0xffe8e9eb);
  final accent = dark ? const Color(0xff78baff) : const Color(0xff006fc4);
  return base.copyWith(
    scaffoldBackgroundColor: surface,
    cardColor: tile,
    dividerColor: line,
    hoverColor: dark ? Colors.white10 : Colors.black.withOpacity(.05),
    hintColor: dark ? const Color(0xffb5b4bc) : const Color(0xff65646c),
    colorScheme: base.colorScheme.copyWith(
      background: chrome,
      surface: surface,
      primary: accent,
      primaryContainer:
          dark ? const Color(0xff175885) : const Color(0xff006bbc),
      onPrimaryContainer: Colors.white,
      onPrimary: dark ? const Color(0xff08253a) : Colors.white,
    ),
    dividerTheme: base.dividerTheme.copyWith(color: line, thickness: 1),
    textTheme: base.textTheme.copyWith(
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class WorkspacePanel extends StatelessWidget {
  const WorkspacePanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: theme.dividerColor),
        color: theme.cardColor,
      ),
      child: child,
    );
  }
}

class WorkspaceControls {
  const WorkspaceControls(
      {required this.field,
      required this.focusAddress,
      required this.actions,
      required this.tools,
      required this.settings,
      required this.status,
      required this.selection,
      required this.preview});
  final VoidCallback focusAddress;
  final Widget field, actions, tools, settings, status, preview;
  final ValueNotifier<DeviceSummary?> selection;
}

class DeviceSummary {
  const DeviceSummary(this.id, this.name, this.platform, this.online);
  final String id, name, platform;
  final bool online;
}

class DeviceSelection extends InheritedWidget {
  const DeviceSelection(
      {super.key, required this.selection, required super.child});
  final ValueNotifier<DeviceSummary?> selection;

  static ValueNotifier<DeviceSummary?>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DeviceSelection>()?.selection;

  @override
  bool updateShouldNotify(DeviceSelection oldWidget) =>
      oldWidget.selection != selection;
}

class DeviceColumns extends StatelessWidget {
  const DeviceColumns(
      {super.key,
      required this.name,
      required this.id,
      required this.platform,
      this.trailing,
      this.header = false});
  final Widget name, id, platform;
  final Widget? trailing;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget cell(Widget child, double width) => Container(
          alignment: Alignment.centerLeft,
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: header
              ? BoxDecoration(
                  border: Border(left: BorderSide(color: theme.dividerColor)))
              : null,
          child: child,
        );
    return LayoutBuilder(
        builder: (_, box) => DefaultTextStyle(
              style: theme.textTheme.bodyMedium!
                  .copyWith(fontSize: header ? 12 : 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: Row(children: [
                const SizedBox(width: 12),
                Expanded(child: name),
                if (box.maxWidth >= 264)
                  cell(id, box.maxWidth < 530 ? 130 : 156),
                if (box.maxWidth >= 399)
                  cell(platform, box.maxWidth < 530 ? 86 : 110),
                SizedBox(width: 32, child: trailing),
              ]),
            ));
  }
}

class DeviceLine extends StatelessWidget {
  const DeviceLine({super.key, required this.device, required this.menu});
  final DeviceSummary device;
  final Widget menu;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<DeviceSummary?>(
      valueListenable: DeviceSelection.of(context)!,
      builder: (_, selected, child) => Material(
        color:
            selected?.id == device.id ? theme.hoverColor : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => DeviceSelection.of(context)!.value = device,
          child: child,
        ),
      ),
      child: DeviceColumns(
        name: Row(children: [
          Icon(Icons.desktop_windows_outlined,
              size: 15, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(device.name)),
          if (device.online)
            const Icon(Icons.circle, size: 7, color: Color(0xff20b96c)),
          const SizedBox(width: 6),
        ]),
        id: Text(device.id),
        platform: Text(device.platform),
        trailing: menu,
      ),
    );
  }
}

class ExplorerButton extends StatelessWidget {
  const ExplorerButton(this.icon, this.label, this.onTap,
      {super.key, this.active = false, this.withLabel = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active, withLabel;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = onTap == null
        ? theme.disabledColor
        : active
            ? theme.colorScheme.primary
            : theme.textTheme.bodyMedium?.color;
    return Tooltip(
        message: label,
        child: Material(
          color: active
              ? theme.colorScheme.primary.withOpacity(.07)
              : Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: active
                  ? BorderSide(
                      color: theme.colorScheme.primary.withOpacity(.55))
                  : BorderSide.none),
          child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                height: 32,
                constraints: const BoxConstraints(minWidth: 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 17, color: color),
                      if (withLabel) ...[
                        const SizedBox(width: 6),
                        Text(label,
                            style: TextStyle(fontSize: 13, color: color))
                      ],
                    ]),
              )),
        ));
  }
}

class ExplorerNavItem extends StatelessWidget {
  const ExplorerNavItem(this.icon, this.label, this.onTap,
      {super.key, this.selected = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        child: Material(
          color: selected ? theme.cardColor : Colors.transparent,
          elevation: selected ? 2 : 0,
          shadowColor: Colors.black26,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
              side: selected
                  ? BorderSide(color: theme.dividerColor)
                  : BorderSide.none),
          child: Semantics(
              selected: selected,
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: onTap,
                child: SizedBox(
                    height: 32,
                    child: Row(children: [
                      const SizedBox(width: 9),
                      Icon(icon, size: 16, color: theme.colorScheme.primary),
                      const SizedBox(width: 9),
                      Expanded(
                          child: Text(label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13))),
                    ])),
              )),
        ));
  }
}

class ExplorerFrame extends StatelessWidget {
  const ExplorerFrame(
      {super.key,
      required this.address,
      required this.navigation,
      required this.toolbar,
      required this.content,
      required this.status,
      required this.preview,
      required this.showPreview});
  final Widget address, navigation, toolbar, content, status, preview;
  final bool showPreview;
  static bool canPreview(double width) => width >= 740;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
        builder: (_, box) => ColoredBox(
              color: theme.colorScheme.background,
              child: Column(children: [
                SizedBox(height: 44, child: address),
                Expanded(
                    child: Row(children: [
                  Offstage(
                      offstage: !ExplorerSidebar.visible(context),
                      child: SizedBox(
                          width: (box.maxWidth * .215).clamp(160.0, 232.0),
                          child: navigation)),
                  Expanded(
                      child: Container(
                    clipBehavior: Clip.antiAlias,
                    margin: const EdgeInsets.only(right: 7, bottom: 7),
                    decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: theme.dividerColor)),
                    child: Column(children: [
                      SizedBox(height: 43, child: toolbar),
                      const Divider(height: 1),
                      Expanded(
                          child: Row(children: [
                        Expanded(child: content),
                        if (showPreview && canPreview(box.maxWidth)) ...[
                          const VerticalDivider(width: 1),
                          SizedBox(
                              width: (box.maxWidth * .175).clamp(168.0, 220.0),
                              child: preview),
                        ],
                      ])),
                      const Divider(height: 1),
                      SizedBox(height: 32, child: status),
                    ]),
                  )),
                ])),
              ]),
            ));
  }
}
