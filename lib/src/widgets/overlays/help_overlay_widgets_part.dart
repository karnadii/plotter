// The pieces of the help dialog.
part of 'help_overlay.dart';

class _HelpHeader extends StatelessWidget {
  final PlotLocalizations loc;
  final HelpOverlayStyle style;
  final VoidCallback onClose;
  final Color focusColor;
  final FocusNode closeFocus;

  const _HelpHeader({
    required this.loc,
    required this.style,
    required this.onClose,
    required this.focusColor,
    required this.closeFocus,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        Icons.help_outline,
        size: style.headerIconSize,
        color: style.headerIconColor,
      ),
      const SizedBox(width: 8),
      Expanded(
        // The dialog has it as its name already.
        child: ExcludeSemantics(
          child: Text(
            loc.helpDialogTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: style.textColor,
              fontSize: style.titleFontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      OverlayCloseButton(
        label: loc.closeButton,
        size: math.max(40, minTouchTarget),
        iconSize: style.closeIconSize,
        iconColor: style.closeButtonColor,
        surfaceColor: style.backgroundColor,
        focusColor: focusColor,
        focusNode: closeFocus,
        onPressed: onClose,
      ),
    ],
  );
}

class _HelpSection extends StatelessWidget {
  final String title;
  final List<_HelpRow> rows;
  final HelpOverlayStyle style;

  const _HelpSection({
    required this.title,
    required this.rows,
    required this.style,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: EdgeInsets.only(
          top: style.rowVerticalPadding + 6,
          bottom: style.rowVerticalPadding / 2,
        ),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              color: style.headerIconColor,
              fontSize: style.sectionTitleFontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
      for (final row in rows) row.build(style),
    ],
  );
}

/// One line of the help: what the reader wants, and the keys or the gesture
/// that does it.
class _HelpRow {
  final String action;
  final List<String> keys;
  final String? how;

  const _HelpRow(this.action, {this.keys = const [], this.how});

  Widget build(HelpOverlayStyle style) => MergeSemantics(
    child: Padding(
      padding: EdgeInsets.symmetric(vertical: style.rowVerticalPadding),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Text(
            action,
            style: TextStyle(
              color: style.textColor,
              fontSize: style.descriptionFontSize,
            ),
          ),
          Wrap(
            spacing: style.rowHorizontalPadding,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // The arrows and `Ctrl` `Z` keep their order in every language.
              if (keys.isNotEmpty)
                Wrap(
                  textDirection: TextDirection.ltr,
                  spacing: style.rowHorizontalPadding,
                  runSpacing: 2,
                  children: [
                    for (final key in keys) _KeyboardKeyCap(key, style: style),
                  ],
                ),
              if (how case final how?)
                Text(
                  how,
                  style: TextStyle(
                    color: style.headerIconColor,
                    fontSize: style.descriptionFontSize,
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _KeyboardKeyCap extends StatelessWidget {
  final String label;
  final HelpOverlayStyle style;

  const _KeyboardKeyCap(this.label, {required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: style.keyCapPadding,
      decoration: BoxDecoration(
        color: style.keyCapBackgroundColor,
        border: Border.all(
          color: style.keyCapBorderColor,
          width: style.keyCapBorderWidth,
        ),
        borderRadius: BorderRadius.circular(style.keyCapBorderRadius),
        boxShadow: [
          BoxShadow(color: style.keyCapBorderColor, offset: const Offset(0, 1)),
        ],
      ),
      child: Text(
        label,
        // `[` would turn into `]`.
        textDirection: TextDirection.ltr,
        style: TextStyle(
          color: style.keyCapTextColor,
          fontSize: style.keyFontSize,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
