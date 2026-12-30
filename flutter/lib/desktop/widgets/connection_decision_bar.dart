import 'package:flutter/material.dart';

/// Callers supply the connection manager's guarded callbacks.
class ConnectionDecisionBar extends StatelessWidget {
  const ConnectionDecisionBar({
    super.key,
    required this.acceptLabel,
    required this.cancelLabel,
    required this.onAccept,
    required this.onCancel,
  });

  final String acceptLabel;
  final String cancelLabel;
  final VoidCallback? onAccept;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    Widget action(
        String label, IconData icon, VoidCallback onTap, bool primary) {
      final foreground = primary ? Colors.white : theme.colorScheme.onSurface;
      return Expanded(
          child: Material(
        color: primary ? const Color(0xff006bc0) : theme.cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: primary
              ? BorderSide.none
              : BorderSide(color: dark ? Colors.white30 : Colors.black26),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
              height: 38,
              child: Center(
                  child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, color: foreground, size: 17),
                      const SizedBox(width: 6),
                      Text(label,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: foreground)),
                    ])),
              ))),
        ),
      ));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 4, 5, 8),
      child: Row(children: [
        if (onAccept != null) ...[
          action(acceptLabel, Icons.check_rounded, onAccept!, true),
          const SizedBox(width: 10),
        ],
        action(cancelLabel, Icons.close_rounded, onCancel, false),
      ]),
    );
  }
}
