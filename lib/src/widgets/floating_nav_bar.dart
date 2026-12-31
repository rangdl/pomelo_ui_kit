import 'package:flutter/material.dart';

import 'nav_capsule.dart';

/// 夜读风格的悬浮底部导航整栏：左侧选中胶囊（Expanded 占满）+ 8px 间距 +
/// 右侧等高圆形搜索按钮。
///
/// 放在 `Scaffold.bottomNavigationBar`（可搭配 `extendBody: true`）使用，
/// 自动处理 `SafeArea` 底部安全区；颜色默认读取 `Theme.of(context).colorScheme`，
/// 可通过参数覆盖。
class PomeloFloatingNavBar extends StatelessWidget {
  const PomeloFloatingNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.onSearch,
    this.searchTooltip = '搜索',
    this.metrics = const PomeloNavMetrics(),
    this.style = PomeloNavAnimationStyle.slide,
    this.color,
    this.idleColor,
    this.backgroundColor,
    this.searchBackgroundColor,
    this.searchIconColor,
    this.borderColor,
    this.showBorder = true,
    this.boxShadow,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    this.searchGap = 8,
    this.searchIconSize = 24,
    this.maxWidth,
    this.safeArea = true,
  });

  /// 左侧胶囊标签列表。
  final List<PomeloNavItem> items;

  /// 当前选中标签索引。
  final int currentIndex;

  /// 点击标签回调（含点击当前标签）。
  final ValueChanged<int> onTap;

  /// 点击右侧圆形搜索按钮回调；为 null 时不显示搜索按钮。
  final VoidCallback? onSearch;

  /// 搜索按钮的语义标签与悬浮提示文案。
  final String searchTooltip;

  /// 胶囊尺寸参数；胶囊与搜索按钮共用 [PomeloNavMetrics.height] 保持等高。
  final PomeloNavMetrics metrics;

  /// 选中指示器动画风格。
  final PomeloNavAnimationStyle style;

  /// 强调色，默认 `colorScheme.primary`。
  final Color? color;

  /// 未选中图标/文字颜色，默认 `colorScheme.onSurfaceVariant`。
  final Color? idleColor;

  /// 左侧胶囊背景色，默认 `colorScheme.surface`。
  final Color? backgroundColor;

  /// 搜索按钮背景色，默认取 [backgroundColor] 或 `colorScheme.surface`。
  final Color? searchBackgroundColor;

  /// 搜索图标颜色，默认 `colorScheme.onSurface`。
  final Color? searchIconColor;

  /// 细边框颜色，默认 `colorScheme.outlineVariant`（带透明度）。
  final Color? borderColor;

  /// 是否显示细边框。
  final bool showBorder;

  /// 自定义阴影；默认是克制的柔和阴影。
  final List<BoxShadow>? boxShadow;

  /// 悬浮外边距，默认左右 16、底部 12。
  final EdgeInsetsGeometry margin;

  /// 胶囊与搜索按钮之间的间距，默认 8。
  final double searchGap;

  /// 搜索图标大小。
  final double searchIconSize;

  /// 整栏（含搜索按钮）的最大宽度；设置后整体居中。
  final double? maxWidth;

  /// 是否启用底部 SafeArea 包裹（top 始终为 false）。
  final bool safeArea;

  static List<BoxShadow> _defaultShadow(ColorScheme scheme) => [
    BoxShadow(
      color: scheme.shadow.withValues(alpha: 0.08),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final effectiveBorderColor =
        borderColor ?? scheme.outlineVariant.withValues(alpha: 0.45);
    final effectiveShadow = boxShadow ?? _defaultShadow(scheme);

    final content = Padding(
      padding: margin,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: PomeloNavCapsule(
                  items: items,
                  currentIndex: currentIndex,
                  onTap: onTap,
                  metrics: metrics,
                  style: style,
                  color: color,
                  idleColor: idleColor,
                  backgroundColor: backgroundColor,
                  borderColor: effectiveBorderColor,
                  showBorder: showBorder,
                  boxShadow: effectiveShadow,
                  expand: true,
                ),
              ),
              if (onSearch != null) ...[
                SizedBox(width: searchGap),
                Tooltip(
                  message: searchTooltip,
                  child: Semantics(
                    button: true,
                    label: searchTooltip,
                    onTap: onSearch,
                    excludeSemantics: true,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        key: const Key('pomelo_nav_search_button'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onSearch,
                        child: SizedBox.square(
                          dimension: metrics.height,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color:
                                  searchBackgroundColor ??
                                  backgroundColor ??
                                  scheme.surface,
                              shape: BoxShape.circle,
                              border: showBorder
                                  ? Border.all(color: effectiveBorderColor)
                                  : null,
                              boxShadow: effectiveShadow,
                            ),
                            child: Icon(
                              Icons.search_rounded,
                              size: searchIconSize,
                              color: searchIconColor ?? scheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return safeArea ? SafeArea(top: false, child: content) : content;
  }
}
