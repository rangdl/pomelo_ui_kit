import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomelo_ui_kit/pomelo_ui_kit.dart';

const _seed = Color(0xFF6750A4);

ThemeData _theme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: Brightness.light,
  ),
);

Widget _wrapBottom(Widget bar, {ThemeData? theme, TextScaler? textScaler}) {
  return MaterialApp(
    theme: theme ?? _theme(),
    home: Builder(
      builder: (context) {
        final baseMedia = MediaQuery.of(context);
        return MediaQuery(
          data: textScaler == null
              ? baseMedia
              : baseMedia.copyWith(textScaler: textScaler),
          child: Scaffold(
            body: const SizedBox.expand(),
            bottomNavigationBar: bar,
          ),
        );
      },
    ),
  );
}

const _items = <PomeloNavItem>[
  PomeloNavItem(icon: Icons.menu_book_outlined, label: '书架'),
  PomeloNavItem(icon: Icons.explore_outlined, label: '发现'),
  PomeloNavItem(icon: Icons.person_outline, label: '我的'),
];

class _NavHarness extends StatefulWidget {
  const _NavHarness({
    this.metrics = const PomeloNavMetrics(),
    this.style = PomeloNavAnimationStyle.slide,
    this.maxWidth,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    this.initialIndex = 0,
    this.searchTooltip = '搜索书架内容',
  });

  final PomeloNavMetrics metrics;
  final PomeloNavAnimationStyle style;
  final double? maxWidth;
  final EdgeInsetsGeometry margin;
  final int initialIndex;
  final String searchTooltip;

  @override
  State<_NavHarness> createState() => _NavHarnessState();
}

class _NavHarnessState extends State<_NavHarness> {
  late int index = widget.initialIndex;
  int? lastTapped;
  int searchTaps = 0;

  @override
  Widget build(BuildContext context) {
    return PomeloFloatingNavBar(
      items: _items,
      currentIndex: index,
      onTap: (i) => setState(() {
        index = i;
        lastTapped = i;
      }),
      onSearch: () => setState(() => searchTaps++),
      searchTooltip: widget.searchTooltip,
      metrics: widget.metrics,
      style: widget.style,
      maxWidth: widget.maxWidth,
      margin: widget.margin,
    );
  }
}

PomeloNavIndicatorPainter _indicatorPainter(WidgetTester tester) {
  final paint = tester
      .widget<CustomPaint>(find.byKey(PomeloNavCapsule.indicatorKey))
      .painter;
  return paint! as PomeloNavIndicatorPainter;
}

Icon _itemIcon(WidgetTester tester, IconData icon) =>
    tester.widget<Icon>(find.byIcon(icon));

SemanticsData _semanticsData(WidgetTester tester, String label) =>
    tester.getSemantics(find.bySemanticsLabel(label)).getSemanticsData();

void main() {
  group('PomeloNavMetrics / PomeloNavAnimationStyle / Tween 单元测试', () {
    test('默认尺寸与 copyWith', () {
      const metrics = PomeloNavMetrics();
      expect(metrics.height, 56);
      expect(metrics.itemWidth, greaterThan(0));
      expect(metrics.inset, 4);
      expect(metrics.iconSize, 20);
      expect(metrics.fontSize, 12);
      final patched = metrics.copyWith(height: 52, itemWidth: 120);
      expect(patched.height, 52);
      expect(patched.itemWidth, 120);
      expect(patched.inset, metrics.inset);
    });

    test('动画风格 fromName 解析与未知回落 slide', () {
      for (final style in PomeloNavAnimationStyle.values) {
        expect(PomeloNavAnimationStyle.fromName(style.name), style);
      }
      expect(
        PomeloNavAnimationStyle.fromName(null),
        PomeloNavAnimationStyle.slide,
      );
      expect(
        PomeloNavAnimationStyle.fromName('unknown'),
        PomeloNavAnimationStyle.slide,
      );
      expect(PomeloNavAnimationStyle.values.length, 5);
    });

    testWidgets('PomeloNavIndicatorTween 各风格位置/形状/透明度', (tester) async {
      final controller = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 100),
      );
      addTearDown(controller.dispose);
      controller.value = 0.5;

      final slide = PomeloNavIndicatorTween(
        style: PomeloNavAnimationStyle.slide,
        fromIndex: 0,
        toIndex: 2,
        controller: controller,
      );
      expect(slide.index, greaterThan(0.0));
      expect(slide.index, lessThan(2.0));
      expect(slide.stretchX, 1.0);
      expect(slide.opacity, 1.0);

      final jelly = PomeloNavIndicatorTween(
        style: PomeloNavAnimationStyle.jelly,
        fromIndex: 0,
        toIndex: 2,
        controller: controller,
      );
      expect(jelly.stretchX, greaterThan(1.0));

      controller.value = 0.5;
      final fade = PomeloNavIndicatorTween(
        style: PomeloNavAnimationStyle.fade,
        fromIndex: 0,
        toIndex: 2,
        controller: controller,
      );
      expect(fade.index, 2.0);
      expect(fade.opacity, closeTo(1.0, 0.0001));

      controller.value = 0.0;
      final fadeStart = PomeloNavIndicatorTween(
        style: PomeloNavAnimationStyle.fade,
        fromIndex: 0,
        toIndex: 2,
        controller: controller,
      );
      expect(fadeStart.opacity, 0.0);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = PomeloNavIndicatorPainter(
        tween: fade,
        cellWidth: 100,
        cellHeight: 48,
        inset: 4,
        color: const Color(0x296750A4),
      );
      painter.paint(canvas, const Size(300, 48));
      recorder.endRecording().dispose();
      expect(painter.shouldRepaint(painter), isFalse);
    });
  });

  testWidgets('渲染 3 个标签与圆形搜索钮，点击回调索引与搜索回调正确，无 InkWell', (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(_wrapBottom(const _NavHarness()));
    await tester.pumpAndSettle();

    expect(find.text('书架'), findsOneWidget);
    expect(find.text('发现'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PomeloFloatingNavBar),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );

    // 左侧胶囊与右侧搜索钮：8px 间距、搜索钮与胶囊等高、外框圆角胶囊。
    final capsuleRect = tester.getRect(find.byType(PomeloNavCapsule));
    final searchRect = tester.getRect(find.bySemanticsLabel('搜索书架内容'));
    expect(capsuleRect.height, const PomeloNavMetrics().height);
    expect(searchRect.width, const PomeloNavMetrics().height);
    expect(searchRect.height, const PomeloNavMetrics().height);
    expect(searchRect.left - capsuleRect.right, closeTo(8, 0.01));
    expect(capsuleRect.left, closeTo(16, 0.01));
    expect(searchRect.right, closeTo(800 - 16, 0.01));

    // 圆形搜索按钮的装饰为 BoxShape.circle，且带 Semantics label。
    final circleDecorated = find
        .ancestor(
          of: find.byIcon(Icons.search_rounded),
          matching: find.byType(DecoratedBox),
        )
        .first;
    final decoration =
        tester.widget<DecoratedBox>(circleDecorated).decoration
            as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    expect(decoration.color, _theme().colorScheme.surface);

    final state = tester.state<_NavHarnessState>(find.byType(_NavHarness));
    await tester.tap(find.text('发现'));
    await tester.pumpAndSettle();
    expect(state.lastTapped, 1);
    expect(state.index, 1);

    await tester.tap(find.text('书架'));
    await tester.pumpAndSettle();
    expect(state.lastTapped, 0);
    expect(state.index, 0);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(state.lastTapped, 2);
    expect(state.index, 2);

    // 点击搜索不切换 Tab，只触发 onSearch。
    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    expect(state.searchTaps, 1);
    expect(state.index, 2);
    handle.dispose();
  });

  testWidgets('选中 Semantics、图标/文字颜色与字重插值及指示器移动动画同步', (tester) async {
    final handle = tester.ensureSemantics();

    final scheme = _theme().colorScheme;
    final accent = scheme.primary;
    final idle = scheme.onSurfaceVariant;

    await tester.pumpWidget(_wrapBottom(const _NavHarness()));
    await tester.pumpAndSettle();

    // 初始选中第 0 项。
    expect(_itemIcon(tester, Icons.menu_book_outlined).color, accent);
    expect(_itemIcon(tester, Icons.person_outline).color, idle);
    expect(
      tester.widget<Text>(find.text('书架')).style!.fontWeight,
      FontWeight.w600,
    );
    expect(
      tester.widget<Text>(find.text('我的')).style!.fontWeight,
      FontWeight.w400,
    );
    expect(_indicatorPainter(tester).tween.index, 0.0);

    final shelfData = _semanticsData(tester, '书架');
    expect(shelfData.flagsCollection.isButton, isTrue);
    expect(shelfData.flagsCollection.isSelected, ui.Tristate.isTrue);
    expect(shelfData.hasAction(SemanticsAction.tap), isTrue);

    final mineData = _semanticsData(tester, '我的');
    expect(mineData.flagsCollection.isButton, isTrue);
    expect(mineData.flagsCollection.isSelected, ui.Tristate.isFalse);

    // 点击「我的」（索引 2），动画进行中连续插值。
    await tester.tap(find.text('我的'));
    // 先跑一帧让 didUpdateWidget 启动 controller，再推进时间到动画中途。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    final midPainter = _indicatorPainter(tester);
    final midIndex = midPainter.tween.index;
    expect(midIndex, greaterThan(0.0));
    expect(midIndex, lessThan(2.0));

    final iconDatas = const [
      Icons.menu_book_outlined,
      Icons.explore_outlined,
      Icons.person_outline,
    ];
    var hasPartialEmphasis = false;
    for (var i = 0; i < iconDatas.length; i++) {
      final emphasis = (1 - (midIndex - i).abs()).clamp(0.0, 1.0);
      if (emphasis > 0.0 && emphasis < 1.0) hasPartialEmphasis = true;
      final expectedColor = Color.lerp(idle, accent, emphasis)!;
      expect(_itemIcon(tester, iconDatas[i]).color, expectedColor);
      expect(
        tester.widget<Text>(find.text(_items[i].label)).style!.color,
        expectedColor,
      );
      expect(
        tester.widget<Text>(find.text(_items[i].label)).style!.fontWeight,
        emphasis > 0.5 ? FontWeight.w600 : FontWeight.w400,
      );
      // 图标 scale 随 emphasis 在 0.92~1.0 之间插值。
      final transformFinder = find.byKey(
        ValueKey('pomelo_nav_scale_${_items[i].label}'),
      );
      final transform = tester.widget<Transform>(transformFinder);
      expect(
        transform.transform.storage[0],
        closeTo(0.92 + 0.08 * emphasis, 0.0001),
      );
    }
    expect(hasPartialEmphasis, isTrue);

    await tester.pump(const Duration(milliseconds: 40));
    expect(_indicatorPainter(tester).tween.index, greaterThan(midIndex));

    // 动画结束后落在目标位，颜色/字重/Semantics 同步。
    await tester.pumpAndSettle();
    expect(_indicatorPainter(tester).tween.index, 2.0);
    expect(_itemIcon(tester, Icons.person_outline).color, accent);
    expect(_itemIcon(tester, Icons.menu_book_outlined).color, idle);
    expect(
      tester.widget<Text>(find.text('我的')).style!.fontWeight,
      FontWeight.w600,
    );
    expect(
      tester.widget<Text>(find.text('书架')).style!.fontWeight,
      FontWeight.w400,
    );
    expect(
      _semanticsData(tester, '我的').flagsCollection.isSelected,
      ui.Tristate.isTrue,
    );
    expect(
      _semanticsData(tester, '书架').flagsCollection.isSelected,
      ui.Tristate.isFalse,
    );
    handle.dispose();
  });

  testWidgets('颜色与样式参数可覆盖默认 colorScheme', (tester) async {
    const customAccent = Color(0xFF006D40);
    const customIdle = Color(0xFF555555);
    const customBg = Color(0xFFFAF8FF);
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Scaffold(
          bottomNavigationBar: PomeloFloatingNavBar(
            items: _items,
            currentIndex: 1,
            onTap: (_) {},
            onSearch: () {},
            color: customAccent,
            idleColor: customIdle,
            backgroundColor: customBg,
            showBorder: false,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(_itemIcon(tester, Icons.explore_outlined).color, customAccent);
    expect(_itemIcon(tester, Icons.menu_book_outlined).color, customIdle);
    expect(
      _indicatorPainter(tester).color,
      customAccent.withValues(alpha: 0.16),
    );
    expect(_indicatorPainter(tester).color.a, closeTo(0.16, 0.001));
  });

  testWidgets('宽度 320（含大字体与自定义 itemWidth）下无 overflow', (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrapBottom(
        const _NavHarness(
          metrics: PomeloNavMetrics(height: 52, itemWidth: 140),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Scaffold)).width, 320);

    final barRect = tester.getRect(find.byType(PomeloFloatingNavBar));
    final searchRect = tester.getRect(find.bySemanticsLabel('搜索书架内容'));
    expect(barRect.width, 320);
    expect(searchRect.left, greaterThan(0));
    expect(searchRect.right, closeTo(320 - 16, 0.5));

    // 1.6 倍字体下仍不溢出（内部 FittedBox 等比缩放保护）。
    await tester.pumpWidget(
      _wrapBottom(
        const _NavHarness(),
        textScaler: const TextScaler.linear(1.6),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('maxWidth 居中约束与关闭搜索按钮', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Scaffold(
          bottomNavigationBar: PomeloFloatingNavBar(
            items: _items,
            currentIndex: 0,
            onTap: (_) {},
            onSearch: null,
            maxWidth: 500,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 没有搜索按钮时不占右侧位置，胶囊也不应溢出。
    expect(find.byIcon(Icons.search_rounded), findsNothing);
    expect(tester.takeException(), isNull);

    final rows = find.descendant(
      of: find.byType(PomeloFloatingNavBar),
      matching: find.byType(Row),
    );
    final rowRect = tester.getRect(rows.first);
    expect(rowRect.width, closeTo(500, 0.5));
    expect(rowRect.center.dx, closeTo(400, 0.5));

    // 放在 Column 等非底栏槽位里也不被宽松高度撑开。
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(),
        home: Scaffold(
          body: Column(
            children: [
              PomeloFloatingNavBar(
                items: _items,
                currentIndex: 0,
                onTap: (_) {},
                margin: EdgeInsets.zero,
              ),
              const PomeloNavCapsule(
                items: _items,
                currentIndex: 1,
                metrics: PomeloNavMetrics(height: 52),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(PomeloFloatingNavBar)).height, 56);
    expect(tester.getSize(find.byType(PomeloNavCapsule).last).height, 52);
    expect(tester.takeException(), isNull);
  });
}
