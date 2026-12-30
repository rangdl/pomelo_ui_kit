import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomelo_ui_kit/pomelo_ui_kit.dart';

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ??
        ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3B82F6)),
          cardTheme: const CardThemeData(color: Colors.white),
        ),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('SettingsItem badge, typography and chevron rules', (tester) async {
    await tester.pumpWidget(_wrap(
      GroupCard(children: const [
        SettingsItem(
          icon: Icons.palette_rounded,
          title: '外观设置',
          subtitle: '主题模式与主题色',
          onTap: _noop,
        ),
      ]),
    ));
    final badgeFinder = find.byWidgetPredicate((w) =>
        w is Container &&
        w.constraints?.maxWidth == 28 &&
        w.constraints?.maxHeight == 28);
    expect(badgeFinder, findsOneWidget);
    final size = tester.getSize(badgeFinder);
    expect(size.width, 28);
    expect(size.height, 28);
    final glyph = tester.widget<Icon>(find.byIcon(Icons.palette_rounded));
    expect(glyph.size, 16);

    final titleStyle = tester.widget<Text>(find.text('外观设置')).style!;
    expect(titleStyle.fontSize, 14);
    expect(titleStyle.fontWeight, FontWeight.w600);
    final subWidget = tester.widget<Text>(find.text('主题模式与主题色'));
    expect(subWidget.maxLines, 1);
    expect(subWidget.style?.fontSize, 12);

    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
  });

  testWidgets('GroupCard uses Material radius 12 and divider indent 46', (tester) async {
    await tester.pumpWidget(_wrap(
      GroupCard(children: const [
        SettingsItem(icon: Icons.star_rounded, title: 'A', onTap: _noop),
        SettingsItem(icon: Icons.favorite_rounded, title: 'B', onTap: _noop),
      ]),
    ));
    final material = tester.widget<Material>(find.byType(Material).last);
    expect(material.borderRadius, BorderRadius.circular(12));
    final divider = tester.widget<Divider>(find.byType(Divider));
    expect(divider.indent, 46);
    expect(divider.height, 1);
  });

  testWidgets('Switch trailing hides chevron by default and onTap toggles', (tester) async {
    var value = false;
    await tester.pumpWidget(_wrap(
      StatefulBuilder(builder: (ctx, setState) {
        return GroupCard(children: [
          SettingsItem(
            icon: Icons.update_rounded,
            title: '自动更新',
            showChevron: false,
            trailing: Switch(value: value, onChanged: (v) => setState(() => value = v)),
            onTap: () => setState(() => value = !value),
          ),
        ]);
      }),
    ));
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    expect(find.byType(Switch), findsOneWidget);
    await tester.tap(find.text('自动更新'));
    await tester.pumpAndSettle();
    expect(value, isTrue);
  });

  testWidgets('danger item uses error color on title', (tester) async {
    await tester.pumpWidget(_wrap(
      GroupCard(children: const [
        SettingsItem(icon: Icons.delete_rounded, title: '清除全部', danger: true, showChevron: false),
      ]),
    ));
    final t = tester.widget<Text>(find.text('清除全部'));
    final scheme = Theme.of(tester.element(find.text('清除全部'))).colorScheme;
    expect(t.style?.color, scheme.error);
  });
}

void _noop() {}
