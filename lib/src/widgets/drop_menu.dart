import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';
import '../motion.dart';

/// 锚定下拉菜单条目基类。
sealed class DropMenuEntry<T> {
  const DropMenuEntry();
}

/// 锚定下拉菜单中的一行。
///
/// 交互约定：
/// - 普通项（[children] 为空）：点击后关闭菜单，由 [showDropMenu] 返回 [value]。
/// - 子菜单项（[children] 非空）：点击后在同一浮层内切到下一层（右侧显示 `›`），
///   顶部出现「返回」行，Android 返回键与键盘 ← 也可退回上一层。
/// - 开关项（[toggle] 为 true）：独立开关（语义上不按互斥单选组朗读），默认点击
///   不关闭菜单（[closeOnSelect] 默认取 `!toggle`），勾号在菜单内即时刷新并回调
///   [onToggle]。若希望单选项点击后不关菜单，也可显式传 `closeOnSelect: false`。
class DropMenuItem<T> extends DropMenuEntry<T> {
  const DropMenuItem({
    required this.value,
    required this.label,
    this.key,
    this.icon,
    this.swatch,
    this.subtitle,
    this.danger = false,
    this.checked,
    this.enabled = true,
    this.toggle = false,
    this.closeOnSelect,
    this.onToggle,
    this.children,
    this.shortcuts,
  }) : assert(!toggle || checked != null, 'toggle item requires checked'),
       assert(
         children == null || shortcuts == null,
         'submenu item cannot also have shortcuts',
       );

  /// 选中该项时返回给 [showDropMenu] 调用方的值。
  final T value;
  final String label;

  /// 该行 Widget 的 Key（便于自动化测试定位，不影响点击回调）。
  final Key? key;

  /// 右侧图标（与 Telegram / 夜读一致放在右侧）；有 [children] 时右侧固定为 `›`。
  final IconData? icon;

  /// 右侧色点（选颜色类菜单），与 [icon] 二选一。
  final Color? swatch;
  final String? subtitle;

  /// 危险操作（删除等），启用时文字与图标使用 `colorScheme.error`。
  final bool danger;

  /// 勾选态：null 表示普通动作项（不占勾号栏）；true/false 显示勾号。
  final bool? checked;

  /// 是否可点；false 时整行变淡且点击/键盘均跳过。
  final bool enabled;

  /// 是否为独立开关（可与其它项同时勾选），影响读屏语义与默认是否关闭菜单。
  final bool toggle;

  /// 点击后是否关闭菜单；null 时默认 `!toggle`（开关项不关，普通项关闭）。
  final bool? closeOnSelect;

  /// 开关项（或 `closeOnSelect: false` 且带 `checked` 的项）点击后回调最新勾选值。
  final ValueChanged<bool>? onToggle;

  /// 第二层菜单条目；非空时点按在原浮层内原地换页。
  final List<DropMenuEntry<T>>? children;

  /// 标题下方可直接点选的一排快捷控件（如「升序 / 降序」按钮），与主行分开接收点击。
  final Widget? shortcuts;

  bool get hasChildren => children != null && children!.isNotEmpty;
}

/// 组间分隔块（比行间细分割线更宽的分组间距）。
class DropMenuDivider<T> extends DropMenuEntry<T> {
  const DropMenuDivider();
}

/// 获取 widget 在全局（屏幕）坐标系下的矩形，供 [showDropMenu] 当锚点。
Rect dropMenuAnchorOf(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// 从 [anchor]（全局坐标矩形）旁边弹出锚定下拉菜单。
///
/// - 全平台统一贴锚点弹出（手机端也不弹底部 sheet），水平方向默认右半屏右对齐、
///   左半屏左对齐（可用 [alignRight] 强制指定），下方空间不足时自动翻到上方；
/// - 返回选中项的 `value`；点外部或 Esc 关闭返回 `null`（Android 返回键在子菜单里
///   先退回上一层，在第一层才关闭菜单）。
Future<T?> showDropMenu<T>({
  required BuildContext context,
  required Rect anchor,
  required List<DropMenuEntry<T>> entries,
  double width = 250,
  double rowHeight = 44,
  bool? alignRight,
  bool barrierTint = true,
}) {
  final rootNavigator = Navigator.of(context, rootNavigator: true);
  final capturedThemes = InheritedTheme.capture(
    from: context,
    to: rootNavigator.context,
  );
  return rootNavigator.push<T>(
    _DropMenuRoute<T>(
      anchor: anchor,
      entries: entries,
      width: width,
      rowHeight: rowHeight,
      alignRight: alignRight,
      barrierTint: barrierTint,
      capturedThemes: capturedThemes,
    ),
  );
}

/// 在指针或长按的全局坐标 [globalPosition] 处弹出 [DropMenu]。
///
/// 内部复用 [showDropMenu] 的 1×1 锚点、翻转与屏幕边缘防溢出逻辑，
/// 适合 `InkWell.onSecondaryTapDown`（桌面右键）与 `onLongPressStart`（触屏长按）。
Future<T?> showDropMenuAtPosition<T>({
  required BuildContext context,
  required Offset globalPosition,
  required List<DropMenuEntry<T>> entries,
  double width = 250,
  double rowHeight = 44,
  bool? alignRight,
  bool barrierTint = true,
}) {
  return showDropMenu<T>(
    context: context,
    anchor: Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
    entries: entries,
    width: width,
    rowHeight: rowHeight,
    alignRight: alignRight,
    barrierTint: barrierTint,
  );
}

/// 在 [buttonContext] 对应按钮的位置接在已打开菜单之后弹一层菜单
/// （用于调用方自己管理分层流程的兼容入口；一般优先用 [DropMenuItem.children]）。
Future<T?> showDropMenuSubmenu<T>(
  BuildContext buttonContext,
  List<DropMenuEntry<T>> entries, {
  double width = 250,
  double rowHeight = 44,
}) => showDropMenu<T>(
  context: buttonContext,
  anchor: dropMenuAnchorOf(buttonContext),
  entries: entries,
  width: width,
  rowHeight: rowHeight,
);

/// 触发按钮外观。
enum DropMenuButtonStyle {
  /// 默认 Material [IconButton]。
  standard,

  /// 标题栏圆形按钮：视觉 40×40 圆底（`colorScheme.surface` 0.86）、图标 20、
  /// 触控 44×44，与宿主标题栏的返回 / 操作圆钮保持一致。
  circle,
}

/// 带触发按钮的锚定菜单封装（内部用 `Builder` 保证锚点是按钮自身矩形）。
class DropMenuButton<T> extends StatelessWidget {
  const DropMenuButton({
    super.key,
    required this.entriesBuilder,
    required this.onSelected,
    this.icon = Icons.more_horiz_rounded,
    this.tooltip = '更多',
    this.child,
    this.enabled = true,
    this.color,
    this.style = DropMenuButtonStyle.standard,
    this.width = 250,
    this.rowHeight = 44,
  });

  final List<DropMenuEntry<T>> Function(BuildContext context) entriesBuilder;
  final ValueChanged<T> onSelected;
  final IconData icon;
  final String tooltip;
  final Color? color;

  /// 自定义触发按钮外观；为 null 时使用标准 [IconButton]。
  final Widget? child;
  final bool enabled;
  final DropMenuButtonStyle style;
  final double width;
  final double rowHeight;

  Future<void> _open(BuildContext buttonContext) async {
    final value = await showDropMenu<T>(
      context: buttonContext,
      anchor: dropMenuAnchorOf(buttonContext),
      entries: entriesBuilder(buttonContext),
      width: width,
      rowHeight: rowHeight,
    );
    if (value != null) onSelected(value);
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (buttonContext) {
        final onTap = enabled ? () => _open(buttonContext) : null;
        if (child != null) {
          return Semantics(
            button: true,
            enabled: enabled,
            label: tooltip,
            child: Opacity(
              opacity: enabled ? 1 : 0.45,
              child: InkWell(
                onTap: onTap,
                borderRadius: AppRadius.cardBorder,
                child: child!,
              ),
            ),
          );
        }
        if (style == DropMenuButtonStyle.circle) {
          return _buildCircleButton(context, onTap);
        }
        return IconButton(
          tooltip: tooltip,
          color: color,
          onPressed: onTap,
          icon: Icon(icon),
        );
      },
    );
  }

  /// 标题栏圆形按钮：视觉 40、触控 44，和宿主标题栏圆钮同尺寸。
  Widget _buildCircleButton(BuildContext context, VoidCallback? onTap) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final foreground = enabled
        ? (color ?? scheme.onSurface)
        : scheme.onSurface.withValues(alpha: 0.32);
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: SizedBox.square(
          dimension: 44,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: Center(
                child: Ink(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(
                      alpha: enabled ? 0.86 : 0.5,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: Icon(icon, size: 20, color: foreground)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DropMenuRoute<T> extends PopupRoute<T> {
  _DropMenuRoute({
    required this.anchor,
    required this.entries,
    required this.width,
    required this.rowHeight,
    required this.alignRight,
    required this.barrierTint,
    required this.capturedThemes,
  }) : barrierLabel = '关闭菜单';

  final Rect anchor;
  final List<DropMenuEntry<T>> entries;
  final double width;
  final double rowHeight;
  final bool? alignRight;
  final bool barrierTint;
  final CapturedThemes capturedThemes;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  final String barrierLabel;

  @override
  Duration get transitionDuration => AppMotion.quick;

  @override
  Duration get reverseTransitionDuration => AppMotion.press;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return capturedThemes.wrap(
      _DropMenuOverlay<T>(route: this, animation: animation),
    );
  }
}

/// 列表里的一行渲染单元（懒加载列表直接按下标构建）。
sealed class _DropMenuRow<T> {
  const _DropMenuRow();
}

class _DropMenuBackRow<T> extends _DropMenuRow<T> {
  const _DropMenuBackRow(this.title);
  final String title;
}

class _DropMenuItemRow<T> extends _DropMenuRow<T> {
  const _DropMenuItemRow(this.item);
  final DropMenuItem<T> item;
}

class _DropMenuGroupGapRow<T> extends _DropMenuRow<T> {
  const _DropMenuGroupGapRow();
}

class _DropMenuLevel<T> {
  _DropMenuLevel({required this.entries, required this.backTitle});
  final List<DropMenuEntry<T>> entries;
  final String backTitle;
}

class _DropMenuOverlay<T> extends StatefulWidget {
  const _DropMenuOverlay({required this.route, required this.animation});

  final _DropMenuRoute<T> route;
  final Animation<double> animation;

  @override
  State<_DropMenuOverlay<T>> createState() => _DropMenuOverlayState<T>();
}

class _DropMenuOverlayState<T> extends State<_DropMenuOverlay<T>> {
  static const double _edge = AppSpacing.md;
  static const double _checkColumnWidth = 26;

  final FocusNode _focusNode = FocusNode(debugLabel: 'DropMenu');
  final ScrollController _scrollController = ScrollController();
  final Map<int, BuildContext> _visibleRowContexts = {};

  late final List<_DropMenuLevel<T>> _stack = [
    _DropMenuLevel<T>(entries: widget.route.entries, backTitle: ''),
  ];
  final Map<T, bool> _checkedOverrides = <T, bool>{};

  /// 进入子菜单前的高亮行下标栈：返回上一层时恢复高亮父项，键盘可继续操作。
  final List<int> _parentHighlights = <int>[];
  late List<_DropMenuRow<T>> _rows;
  late int _highlightedIndex;

  _DropMenuLevel<T> get _level => _stack.last;
  bool get _canGoBack => _stack.length > 1;

  @override
  void initState() {
    super.initState();
    _rebuildRows();
    _highlightedIndex = _initialHighlightIndex();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _effectiveChecked(DropMenuItem<T> item) =>
      _checkedOverrides[item.value] ?? item.checked ?? false;

  bool? _effectiveCheckedOrNull(DropMenuItem<T> item) {
    if (item.checked == null) return null;
    return _effectiveChecked(item);
  }

  void _rebuildRows() {
    final next = <_DropMenuRow<T>>[];
    if (_canGoBack) {
      next.add(_DropMenuBackRow<T>(_level.backTitle));
    }
    for (final entry in _level.entries) {
      switch (entry) {
        case DropMenuDivider<T>():
          if (next.isNotEmpty) next.add(const _DropMenuGroupGapRow());
        case DropMenuItem<T>():
          next.add(_DropMenuItemRow<T>(entry));
      }
    }
    _rows = next;
  }

  int _initialHighlightIndex() {
    // 只预高亮当前勾选项；没有勾选项时不预高亮任何行，避免菜单一打开
    // 第一项就带高亮底色（看起来像已选中），或被 Enter/Space 误触发。
    for (var i = 0; i < _rows.length; i++) {
      final r = _rows[i];
      if (r is _DropMenuItemRow<T> &&
          r.item.enabled &&
          _effectiveChecked(r.item)) {
        return i;
      }
    }
    return -1;
  }

  int _nextEnabledFrom(int from, int step) {
    if (_rows.isEmpty) return -1;
    var i = from;
    for (var count = 0; count < _rows.length; count++) {
      i = (i + step) % _rows.length;
      if (i < 0) i += _rows.length;
      final row = _rows[i];
      if (row is _DropMenuBackRow<T> ||
          (row is _DropMenuItemRow<T> && row.item.enabled)) {
        return i;
      }
    }
    return -1;
  }

  void _setHighlight(int index, {bool ensureVisible = false}) {
    if (index < 0 || index >= _rows.length || index == _highlightedIndex) {
      return;
    }
    setState(() => _highlightedIndex = index);
    if (ensureVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _visibleRowContexts[index];
        if (ctx != null && ctx.mounted) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.5,
            duration: AppMotion.of(context, AppMotion.press),
          );
        }
      });
    }
  }

  void _goBack() {
    if (!_canGoBack) return;
    final parentIndex = _parentHighlights.isEmpty
        ? -1
        : _parentHighlights.removeLast();
    setState(() {
      _stack.removeLast();
      _rebuildRows();
      _highlightedIndex = parentIndex >= 0 && parentIndex < _rows.length
          ? parentIndex
          : _initialHighlightIndex();
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _openSubmenu(DropMenuItem<T> item) {
    final children = item.children;
    if (children == null || children.isEmpty) return;
    final parentIndex = _rows.indexWhere(
      (r) => r is _DropMenuItemRow<T> && identical(r.item, item),
    );
    setState(() {
      _parentHighlights.add(parentIndex);
      _stack.add(_DropMenuLevel<T>(entries: children, backTitle: item.label));
      _rebuildRows();
      _highlightedIndex = _initialHighlightIndex();
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _activateRow(_DropMenuRow<T> row) {
    if (row is _DropMenuBackRow<T>) {
      _goBack();
      return;
    }
    if (row is! _DropMenuItemRow<T>) return;
    final item = row.item;
    if (!item.enabled) return;
    if (item.hasChildren) {
      _openSubmenu(item);
      return;
    }
    final closeOnSelect = item.closeOnSelect ?? !item.toggle;
    if (closeOnSelect) {
      Navigator.of(context).pop(item.value);
      return;
    }
    final nextChecked = item.checked == null ? true : !_effectiveChecked(item);
    setState(() {
      if (item.checked != null) {
        _checkedOverrides[item.value] = nextChecked;
      }
    });
    item.onToggle?.call(nextChecked);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      final next = _highlightedIndex < 0
          ? _nextEnabledFrom(-1, 1)
          : _nextEnabledFrom(_highlightedIndex, 1);
      if (next >= 0) _setHighlight(next, ensureVisible: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      final next = _highlightedIndex < 0
          ? _nextEnabledFrom(_rows.length, -1)
          : _nextEnabledFrom(_highlightedIndex, -1);
      if (next >= 0) _setHighlight(next, ensureVisible: true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (_canGoBack) {
        _goBack();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      if (_highlightedIndex >= 0 && _highlightedIndex < _rows.length) {
        final row = _rows[_highlightedIndex];
        if (row is _DropMenuItemRow<T> &&
            row.item.enabled &&
            row.item.hasChildren) {
          _openSubmenu(row.item);
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      if (_highlightedIndex >= 0 && _highlightedIndex < _rows.length) {
        _activateRow(_rows[_highlightedIndex]);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  double _rowHeightOf(_DropMenuRow<T> row, double baseRowHeight) {
    if (row is _DropMenuItemRow<T>) {
      final item = row.item;
      final base = item.subtitle == null ? baseRowHeight : baseRowHeight + 18;
      return item.shortcuts != null ? base + 44 : base;
    }
    if (row is _DropMenuBackRow<T>) return 40;
    return AppSpacing.sm;
  }

  double _estimateHeight(double baseRowHeight) {
    var height = 0.0;
    for (final row in _rows) {
      height += _rowHeightOf(row, baseRowHeight);
    }
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final overlayBox =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()
            as RenderBox?;
    final overlayOffset = overlayBox?.localToGlobal(Offset.zero) ?? Offset.zero;
    final overlaySize = overlayBox?.size ?? media.size;
    final screenW = overlaySize.width;
    final screenH = overlaySize.height;
    final safe = media.padding;
    const edge = _edge;

    final anchor = widget.route.anchor.shift(-overlayOffset);
    final menuWidth = math.min(widget.route.width, screenW - edge * 2);
    final alignRight =
        widget.route.alignRight ?? (anchor.center.dx > screenW / 2);

    final menuHeight = _estimateHeight(widget.route.rowHeight);
    final maxMenuHeight = screenH - safe.vertical - edge * 2;
    final clampedMenuHeight = math.min(menuHeight, maxMenuHeight);

    final maxLeft = math.max(edge, screenW - edge - menuWidth);
    final menuLeft = (alignRight ? anchor.right - menuWidth : anchor.left)
        .clamp(edge, maxLeft);

    final spaceBelow = screenH - safe.bottom - edge - anchor.bottom;
    final menuBelow =
        spaceBelow >= clampedMenuHeight ||
        spaceBelow >= anchor.top - safe.top - edge;

    double? menuTop;
    double? menuBottom;
    var menuMaxHeight = maxMenuHeight;
    if (menuBelow) {
      menuTop = (anchor.bottom + AppSpacing.sm).clamp(
        safe.top + edge,
        math.max(
          safe.top + edge,
          screenH - safe.bottom - edge - clampedMenuHeight,
        ),
      );
      menuMaxHeight = math.max(
        screenH - safe.bottom - edge - menuTop,
        widget.route.rowHeight,
      );
    } else {
      final rawTop = anchor.top - AppSpacing.sm - clampedMenuHeight;
      final bottomY = (rawTop + clampedMenuHeight).clamp(
        safe.top + edge + widget.route.rowHeight,
        screenH - safe.bottom - edge,
      );
      menuBottom = screenH - bottomY;
      menuMaxHeight = math.max(
        bottomY - safe.top - edge,
        widget.route.rowHeight,
      );
    }

    final curved = CurvedAnimation(
      parent: widget.animation,
      curve: AppMotion.standardCurve,
      reverseCurve: AppMotion.standardCurve,
    );
    final fade = CurvedAnimation(
      parent: widget.animation,
      curve: AppMotion.standardCurve,
    );

    final hasShortcuts = _level.entries.any(
      (e) => e is DropMenuItem<T> && e.shortcuts != null,
    );
    final hasChecks =
        !hasShortcuts &&
        _level.entries.any((e) => e is DropMenuItem<T> && e.checked != null);

    final radius = AppRadius.floatingBorder;
    final popupBg =
        Theme.of(context).popupMenuTheme.color ?? scheme.surfaceContainerHigh;
    // 动画起点按菜单实际展开方向决定：锚点在菜单右侧（向左弹出）时从右缘
    // 展开，锚点在菜单左侧（向右弹出）时从左缘展开；上下翻转同理。
    final opensLeft = anchor.center.dx > menuLeft + menuWidth / 2;
    final origin = Alignment(opensLeft ? 1 : -1, menuBelow ? -1 : 1);

    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: isDark ? 0.42 : 0.16),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Material(
            color: popupBg.withValues(alpha: 0.95),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: menuMaxHeight,
                minWidth: menuWidth,
                maxWidth: menuWidth,
              ),
              child: Focus(
                focusNode: _focusNode,
                autofocus: true,
                onKeyEvent: _onKeyEvent,
                child: PopScope<T>(
                  canPop: !_canGoBack,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) _goBack();
                  },
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    physics: const ClampingScrollPhysics(),
                    itemCount: _rows.length,
                    itemBuilder: (context, index) {
                      final row = _rows[index];
                      final previous = index > 0 ? _rows[index - 1] : null;
                      final child = switch (row) {
                        _DropMenuGroupGapRow<T>() => Container(
                          height: AppSpacing.sm,
                          color: scheme.outlineVariant.withValues(alpha: 0.22),
                        ),
                        _DropMenuBackRow<T>() => _buildBackRow(row),
                        _DropMenuItemRow<T>() => _buildItemRow(
                          row.item,
                          index,
                          hasChecks: hasChecks,
                          hasShortcuts: hasShortcuts,
                          showTopHairline: previous is _DropMenuItemRow<T>,
                        ),
                      };
                      return Builder(
                        builder: (rowContext) {
                          _visibleRowContexts[index] = rowContext;
                          return child;
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: widget.route.barrierTint
                ? FadeTransition(
                    opacity: fade,
                    child: ColoredBox(
                      color: scheme.shadow.withValues(
                        alpha: isDark ? 0.26 : 0.10,
                      ),
                    ),
                  )
                : const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: menuLeft,
          top: menuTop,
          bottom: menuBottom,
          width: menuWidth,
          child: AnimatedBuilder(
            animation: curved,
            builder: (context, child) {
              final progress = curved.value.clamp(0.0, 1.0);
              final clipper = _DropMenuRevealClipper(
                progress: progress,
                alignment: origin,
                radius: Radius.circular(AppRadius.floating),
              );
              final slide = 1 - progress;
              return Transform.translate(
                offset: Offset(origin.x * 8 * slide, origin.y * 6 * slide),
                child: ClipRRect(clipper: clipper, child: child),
              );
            },
            child: card,
          ),
        ),
      ],
    );
  }

  Widget _buildBackRow(_DropMenuBackRow<T> row) {
    final scheme = Theme.of(context).colorScheme;
    final highlighted =
        _highlightedIndex >= 0 &&
        _highlightedIndex < _rows.length &&
        identical(_rows[_highlightedIndex], row);
    return Semantics(
      button: true,
      label: '返回 ${row.title}',
      child: InkWell(
        onTap: _goBack,
        onHover: (_) {
          final idx = _rows.indexOf(row);
          if (idx >= 0) _setHighlight(idx);
        },
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          decoration: BoxDecoration(
            color: highlighted ? AppInteraction.hoverOverlay(scheme) : null,
          ),
          child: Row(
            children: [
              Icon(Icons.arrow_back_rounded, size: 18, color: scheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '返回 · ${row.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppText.rowTitle,
                    fontWeight: FontWeight.w500,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemRow(
    DropMenuItem<T> item,
    int index, {
    required bool hasChecks,
    required bool hasShortcuts,
    required bool showTopHairline,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = item.enabled;
    final fg = !enabled
        ? scheme.onSurfaceVariant
        : (item.danger ? scheme.error : scheme.onSurface);
    final subtitleColor = enabled
        ? scheme.onSurfaceVariant
        : scheme.onSurfaceVariant.withValues(alpha: 0.6);
    final highlighted = _highlightedIndex == index;
    final checked = _effectiveCheckedOrNull(item);
    final checkIcon = checked == true
        ? Icon(
            Icons.check_rounded,
            size: 18,
            color: item.danger ? fg : scheme.primary,
          )
        : null;

    final label = Text(
      item.label,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: AppText.rowTitle,
        height: 1.25,
        color: fg,
        fontWeight: checked == true ? FontWeight.w600 : FontWeight.normal,
      ),
    );

    Widget trailing;
    if (item.hasChildren) {
      trailing = Icon(Icons.chevron_right_rounded, size: 20, color: fg);
    } else if (item.icon != null) {
      trailing = Icon(item.icon, size: 20, color: fg);
    } else if (item.swatch != null) {
      trailing = SizedBox.square(
        dimension: 20,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: item.swatch,
            shape: BoxShape.circle,
            border: Border.all(color: scheme.outlineVariant),
          ),
        ),
      );
    } else {
      trailing = const SizedBox.shrink();
    }

    final rowBody = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: item.subtitle == null
            ? widget.route.rowHeight
            : widget.route.rowHeight + 18,
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: hasShortcuts ? AppSpacing.lg : AppSpacing.lg,
          end: AppSpacing.lg,
        ),
        child: Row(
          children: [
            if (hasChecks)
              SizedBox(
                width: _checkColumnWidth,
                child: checkIcon ?? const SizedBox(),
              ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasShortcuts && checkIcon != null)
                    Row(
                      children: [
                        Flexible(child: label),
                        const SizedBox(width: AppSpacing.sm),
                        checkIcon,
                      ],
                    )
                  else
                    label,
                  if (item.subtitle != null)
                    Text(
                      item.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.rowSubtitle,
                        height: 1.25,
                        color: subtitleColor,
                      ),
                    ),
                ],
              ),
            ),
            if (!_isEmptyBox(trailing)) ...[
              const SizedBox(width: AppSpacing.md),
              trailing,
            ],
          ],
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showTopHairline)
          Container(
            height: 0.5,
            color: scheme.outlineVariant.withValues(alpha: 0.4),
          ),
        Semantics(
          button: true,
          enabled: enabled,
          checked: checked,
          inMutuallyExclusiveGroup: checked != null && !item.toggle,
          child: Opacity(
            opacity: enabled ? 1 : 0.5,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: item.key,
                onTap: enabled ? () => _activateRow(_rows[index]) : null,
                onHover: enabled ? (_) => _setHighlight(index) : null,
                child: ColoredBox(
                  color: highlighted && enabled
                      ? AppInteraction.hoverOverlay(scheme)
                      : Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      rowBody,
                      if (item.shortcuts case final shortcuts?)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.md,
                          ),
                          child: shortcuts,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  bool _isEmptyBox(Widget w) => w is SizedBox && w.width == 0 && w.height == 0;
}

/// 从靠近锚点的那个角把圆角裁切框由小长大，文字不缩放。
class _DropMenuRevealClipper extends CustomClipper<RRect> {
  const _DropMenuRevealClipper({
    required this.progress,
    required this.alignment,
    required this.radius,
  });

  final double progress;
  final Alignment alignment;
  final Radius radius;

  @override
  RRect getClip(Size size) {
    final width = size.width * (0.4 + 0.6 * progress);
    final height = size.height * progress;
    final rect = alignment.inscribe(Size(width, height), Offset.zero & size);
    final r = math.min(radius.x, math.min(width, height) / 2);
    return RRect.fromRectAndRadius(rect, Radius.circular(r));
  }

  @override
  Rect getApproximateClipRect(Size size) => getClip(size).outerRect;

  @override
  bool shouldReclip(_DropMenuRevealClipper old) =>
      old.progress != progress ||
      old.alignment != alignment ||
      old.radius != radius;
}
