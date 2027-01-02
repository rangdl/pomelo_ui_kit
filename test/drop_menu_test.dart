import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomelo_ui_kit/pomelo_ui_kit.dart';

Widget _wrap(Widget child, {Size? size}) {
  return MaterialApp(
    theme: ThemeData(
      useMaterial3: true,
      colorSchemeSeed: const Color(0xFF6750A4),
    ),
    home: Scaffold(
      body: size == null
          ? Center(child: child)
          : SizedBox(width: size.width, height: size.height, child: child),
    ),
  );
}

void main() {
  testWidgets('普通项点选返回 value 并关闭菜单；支持 key 定位与禁用项', (tester) async {
    String? result;
    final anchorKey = GlobalKey();
    await tester.pumpWidget(
      _wrap(
        Center(
          child: Builder(
            builder: (ctx) => FilledButton(
              key: anchorKey,
              onPressed: () async {
                result = await showDropMenu<String>(
                  context: ctx,
                  anchor: dropMenuAnchorOf(ctx),
                  entries: const [
                    DropMenuItem(
                      value: 'a',
                      label: '选项 A',
                      key: Key('opt-a'),
                      enabled: false,
                    ),
                    DropMenuItem(
                      value: 'b',
                      label: '选项 B',
                      key: Key('opt-b'),
                      subtitle: '副标题',
                    ),
                  ],
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(anchorKey));
    await tester.pumpAndSettle();
    expect(find.text('选项 A'), findsOneWidget);
    expect(find.text('副标题'), findsOneWidget);

    // 禁用项点击无反应，菜单不关。
    await tester.tap(find.byKey(const Key('opt-a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opt-b')), findsOneWidget);

    await tester.tap(find.byKey(const Key('opt-b')));
    await tester.pumpAndSettle();
    expect(result, 'b');
    expect(find.byKey(const Key('opt-b')), findsNothing);
  });

  testWidgets('右半屏锚点右对齐，靠近底部自动向上翻转且不遮按钮', (tester) async {
    final buttonKey = GlobalKey();
    await tester.pumpWidget(
      _wrap(
        Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Builder(
              builder: (ctx) => FilledButton(
                key: buttonKey,
                onPressed: () => showDropMenu<int>(
                  context: ctx,
                  anchor: dropMenuAnchorOf(ctx),
                  entries: const [
                    DropMenuItem(value: 1, label: '第一项'),
                    DropMenuItem(value: 2, label: '第二项'),
                  ],
                ),
                child: const Text('底部右侧按钮'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(buttonKey));
    await tester.pumpAndSettle();

    final buttonRect = tester.getRect(find.byKey(buttonKey));
    // 菜单卡片有圆角阴影外层 Container（BoxDecoration boxShadow），取含 Material 的卡片区域。
    final cardFinder = find.descendant(
      of: find.byType(Stack).last,
      matching: find.byType(Material),
    );
    final menuRect = tester.getRect(cardFinder.first);
    expect((menuRect.right - buttonRect.right).abs(), lessThan(1));
    expect(menuRect.bottom, lessThanOrEqualTo(buttonRect.top));
  });

  testWidgets('键盘导航：跳过禁用项、Enter 选中、Esc 关闭', (tester) async {
    String? result = 'init';
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              result = await showDropMenu<String>(
                context: ctx,
                anchor: const Rect.fromLTWH(100, 100, 48, 48),
                entries: const [
                  DropMenuItem(value: 'a', label: 'Alpha'),
                  DropMenuItem(value: 'x', label: 'Disabled', enabled: false),
                  DropMenuItem(value: 'b', label: 'Beta'),
                ],
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // 打开时不预高亮任何项（避免看起来像已选中第一项）；
    // 第一次 ↓ 落到 Alpha，第二次 ↓ 跳过 Disabled 落到 Beta。
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(result, 'b');

    // 再打开按 Esc 关闭返回 null。
    result = 'sentinel';
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('打开菜单不预高亮/不自动选中第一项，Enter 不会误触发', (tester) async {
    String? result = 'init';
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              result = await showDropMenu<String>(
                context: ctx,
                anchor: const Rect.fromLTWH(100, 100, 48, 48),
                entries: const [
                  DropMenuItem(value: 'a', label: 'Alpha'),
                  DropMenuItem(value: 'b', label: 'Beta'),
                ],
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // 直接按 Enter 不应选中第一项，菜单仍保持打开。
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(result, 'init');
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('子菜单同路由原地换页，返回行 / 键盘 ← / 系统返回均退回上一层', (tester) async {
    String? result;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              result = await showDropMenu<String>(
                context: ctx,
                anchor: const Rect.fromLTWH(40, 80, 48, 48),
                entries: const [
                  DropMenuItem(
                    value: 'group',
                    label: '更多分组',
                    children: [
                      DropMenuItem(value: 'c1', label: '子项一'),
                      DropMenuItem(value: 'c2', label: '子项二'),
                    ],
                  ),
                  DropMenuItem(value: 'plain', label: '直接动作'),
                ],
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更多分组'));
    await tester.pumpAndSettle();
    expect(find.text('子项一'), findsOneWidget);
    expect(find.text('直接动作'), findsNothing);
    expect(find.textContaining('返回'), findsOneWidget);

    // 点返回行回到第一层，不关闭菜单。
    await tester.tap(find.textContaining('返回'));
    await tester.pumpAndSettle();
    expect(find.text('直接动作'), findsOneWidget);

    // 键盘 → 进入子菜单，再按 ← 返回。
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('子项一'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.text('直接动作'), findsOneWidget);

    // 再进入子菜单后用系统返回（maybePop），只退一层不关浮层。
    await tester.tap(find.text('更多分组'));
    await tester.pumpAndSettle();
    final navState = tester.state<NavigatorState>(find.byType(Navigator).first);
    await navState.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('直接动作'), findsOneWidget);

    // 第一层选中子菜单后正常返回叶子值（重新进入子菜单点选）。
    await tester.tap(find.text('更多分组'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('子项二'));
    await tester.pumpAndSettle();
    expect(result, 'c2');
    expect(find.text('子项二'), findsNothing);
  });

  testWidgets('toggle 开关项默认点击不关菜单且即时更新勾号与回调', (tester) async {
    var toggleValue = false;
    var pickedAction = false;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () => showDropMenu<String>(
              context: ctx,
              anchor: const Rect.fromLTWH(40, 80, 48, 48),
              entries: [
                DropMenuItem<String>(
                  value: 'opt',
                  label: '显示开关',
                  checked: toggleValue,
                  toggle: true,
                  onToggle: (v) => toggleValue = v,
                ),
                const DropMenuDivider<String>(),
                DropMenuItem<String>(
                  value: 'close',
                  label: '执行并关闭',
                  shortcuts: ElevatedButton(
                    key: const Key('shortcut-btn'),
                    onPressed: () {},
                    child: const Text('快捷按钮'),
                  ),
                ),
              ],
            ).then((_) => pickedAction = true),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('显示开关'));
    await tester.pumpAndSettle();
    expect(toggleValue, isTrue);
    expect(find.text('显示开关'), findsOneWidget);
    expect(pickedAction, isFalse);

    await tester.tap(find.text('显示开关'));
    await tester.pumpAndSettle();
    expect(toggleValue, isFalse);
    expect(find.text('显示开关'), findsOneWidget);

    // shortcuts 区域点击不触发主行关闭。
    await tester.tap(find.byKey(const Key('shortcut-btn')));
    await tester.pumpAndSettle();
    expect(find.text('执行并关闭'), findsOneWidget);
    expect(pickedAction, isFalse);

    await tester.tap(find.text('执行并关闭'));
    await tester.pumpAndSettle();
    expect(pickedAction, isTrue);
  });

  testWidgets('SettingsSelect anchorMenu 在移动端走锚定菜单而非底部 sheet，桌面端右缘对齐', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var selected = 'light';
    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (ctx, setState) => SettingsSelect<String>(
            icon: Icons.palette,
            title: '主题模式',
            options: const [
              SelectionOption(value: 'light', label: '浅色'),
              SelectionOption(value: 'dark', label: '深色'),
            ],
            current: selected,
            anchorMenu: true,
            onChanged: (v) => setState(() => selected = v),
          ),
        ),
      ),
    );

    await tester.tap(find.text('主题模式'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    await tester.tap(find.text('深色').last);
    await tester.pumpAndSettle();
    expect(selected, 'dark');
    expect(find.text('深色'), findsOneWidget);
  });

  testWidgets('弹出动画起点跟随锚点方向：向右弹出从左缘、向左弹出从右缘展开', (tester) async {
    Future<({double left, double right, double dx})> openAndSample(
      Rect anchor,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => showDropMenu<String>(
                context: ctx,
                anchor: anchor,
                entries: const [
                  DropMenuItem(value: 'a', label: 'Alpha'),
                  DropMenuItem(value: 'b', label: 'Beta'),
                ],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      final clip = tester
          .widgetList<ClipRRect>(find.byType(ClipRRect))
          .firstWhere((w) => w.clipper != null);
      final rect = clip.clipper!.getClip(const Size(250, 100));
      final dx = tester
          .widgetList<Transform>(
            find.ancestor(
              of: find.byWidget(clip),
              matching: find.byType(Transform),
            ),
          )
          .map((t) => t.transform.getTranslation().x)
          .firstWhere((v) => v != 0, orElse: () => 0);
      // 关闭菜单，避免下一次打开时被上一层的遮罩挡住。
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      return (left: rect.left, right: rect.right, dx: dx);
    }

    // 锚点在右半屏 → 菜单向左弹出，从菜单右缘向右展开。
    final rightAnchor = await openAndSample(
      const Rect.fromLTWH(680, 80, 48, 48),
    );
    expect(rightAnchor.right, closeTo(250, 0.01));
    expect(rightAnchor.left, greaterThan(0));
    expect(rightAnchor.dx, greaterThan(0));

    // 锚点在左半屏 → 菜单向右弹出，从菜单左缘向左展开。
    final leftAnchor = await openAndSample(const Rect.fromLTWH(20, 80, 48, 48));
    expect(leftAnchor.left, closeTo(0, 0.01));
    expect(leftAnchor.right, lessThan(250));
    expect(leftAnchor.dx, lessThan(0));
  });

  testWidgets('circle 样式：44 触控圆钮、20 图标、保留 tooltip 与点选', (tester) async {
    String? selected;
    await tester.pumpWidget(
      _wrap(
        DropMenuButton<String>(
          tooltip: '更多',
          style: DropMenuButtonStyle.circle,
          entriesBuilder: (_) => const [
            DropMenuItem(value: 'a', label: '选项 A'),
          ],
          onSelected: (value) => selected = value,
        ),
      ),
    );

    expect(find.byTooltip('更多'), findsOneWidget);
    expect(tester.getSize(find.byTooltip('更多')), const Size(44, 44));
    expect(tester.widget<Icon>(find.byIcon(Icons.more_horiz_rounded)).size, 20);

    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    expect(find.text('选项 A'), findsOneWidget);
    await tester.tap(find.text('选项 A'));
    await tester.pumpAndSettle();
    expect(selected, 'a');
  });
}
