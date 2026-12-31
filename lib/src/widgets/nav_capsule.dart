import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// 底部导航选中胶囊的切换动画风格。
///
/// 只影响「指示器如何从旧标签过渡到新标签」，胶囊尺寸与配色规则不变。
enum PomeloNavAnimationStyle {
  /// 平滑滑过去，缓出收尾（默认）。
  slide('平滑滑动'),

  /// 两端缓入缓出，最克制。
  smooth('平滑淡滑'),

  /// 移动途中横向拉长成椭圆、到位恢复胶囊形。
  jelly('果冻拉伸'),

  /// 不位移：旧位置淡出，新位置放大淡入。
  fade('淡入淡出'),

  /// 位置带轻微过冲、胶囊带弹性缩放。
  bounce('弹性跃迁');

  const PomeloNavAnimationStyle(this.label);

  final String label;

  static PomeloNavAnimationStyle fromName(String? name) => values.firstWhere(
    (s) => s.name == name,
    orElse: () => PomeloNavAnimationStyle.slide,
  );
}

/// 选中指示器的动画参数：位置、横向拉伸、纵向缩放与透明度。
///
/// 与 [PomeloNavCapsule] 内部共用同一个 [AnimationController]，保证指示器
/// 位移与图标/文字颜色、缩放、字重严格同步。
class PomeloNavIndicatorTween {
  PomeloNavIndicatorTween({
    required this.style,
    required this.fromIndex,
    required this.toIndex,
    required this.controller,
  }) : curve = switch (style) {
         PomeloNavAnimationStyle.slide => Curves.easeOutCubic,
         PomeloNavAnimationStyle.smooth => Curves.easeInOutCubic,
         PomeloNavAnimationStyle.jelly => Curves.easeInOutCubic,
         PomeloNavAnimationStyle.fade => Curves.easeInOutCubic,
         PomeloNavAnimationStyle.bounce => Curves.easeOutBack,
       };

  final PomeloNavAnimationStyle style;
  final int fromIndex;
  final int toIndex;
  final AnimationController controller;
  final Curve curve;

  double get _raw => controller.value;

  /// 位置插值进度：bounce 允许 8% 以内的轻微过冲，其余风格限制在 [0,1]。
  double get _positionT {
    if (style == PomeloNavAnimationStyle.bounce) {
      return curve.transform(_raw).clamp(-0.08, 1.08);
    }
    return curve.transform(_raw).clamp(0.0, 1.0);
  }

  /// 线性进度（限制在 [0,1]），用于形状与透明度等不应过冲的量。
  double get _shapeT => _raw.clamp(0.0, 1.0);

  /// 从 [fromIndex] 到 [toIndex] 的连续插值索引（fade 直接落在目标位）。
  double get index {
    if (style == PomeloNavAnimationStyle.fade) return toIndex.toDouble();
    return fromIndex + (toIndex - fromIndex) * _positionT;
  }

  /// 横向拉伸倍数：jelly 在移动途中拉宽。
  double get stretchX => switch (style) {
    PomeloNavAnimationStyle.jelly => 1 + math.sin(math.pi * _shapeT) * 0.42,
    _ => 1.0,
  };

  /// 缩放：fade 从 0.6 放大到 1；bounce 带弹性缩放。
  double get scale => switch (style) {
    PomeloNavAnimationStyle.fade =>
      0.6 + 0.4 * curve.transform(_shapeT).clamp(0.0, 1.0),
    PomeloNavAnimationStyle.bounce =>
      1 - 0.18 * (1 - curve.transform(_shapeT).clamp(0.0, 1.0)),
    _ => 1.0,
  };

  /// 不透明度：fade 首尾淡入淡出，其余恒定。
  double get opacity => switch (style) {
    PomeloNavAnimationStyle.fade => math.sin(math.pi * _shapeT).clamp(0.0, 1.0),
    _ => 1.0,
  };
}

/// 底部导航单个标签数据。
class PomeloNavItem {
  const PomeloNavItem({
    required this.icon,
    required this.label,
    this.activeIcon,
  });

  /// 未选中（及默认）图标。
  final IconData icon;

  /// 标签文字。
  final String label;

  /// 可选的选中态图标；为空时选中与未选中共用 [icon]，只切换颜色。
  final IconData? activeIcon;
}

/// 底部导航胶囊的尺寸参数（逻辑像素）。
class PomeloNavMetrics {
  const PomeloNavMetrics({
    this.height = 56,
    this.itemWidth = 96,
    this.inset = 4,
    this.iconSize = 20,
    this.fontSize = 12,
    this.iconTextGap = 2,
    this.iconTopPadding = 0,
  }) : assert(height > 0),
       assert(itemWidth > 0),
       assert(inset >= 0);

  /// 胶囊整体高度（含内边距）。
  final double height;

  /// 单个标签的目标宽度上限；当外部宽度不足时按格数均分收缩。
  final double itemWidth;

  /// 选中胶囊与胶囊外框的间距（也是外框内边距）。
  final double inset;

  final double iconSize;
  final double fontSize;

  /// 图标与文字之间的竖直间距。
  final double iconTextGap;

  /// 图标上方的额外留白。
  final double iconTopPadding;

  PomeloNavMetrics copyWith({
    double? height,
    double? itemWidth,
    double? inset,
    double? iconSize,
    double? fontSize,
    double? iconTextGap,
    double? iconTopPadding,
  }) {
    return PomeloNavMetrics(
      height: height ?? this.height,
      itemWidth: itemWidth ?? this.itemWidth,
      inset: inset ?? this.inset,
      iconSize: iconSize ?? this.iconSize,
      fontSize: fontSize ?? this.fontSize,
      iconTextGap: iconTextGap ?? this.iconTextGap,
      iconTopPadding: iconTopPadding ?? this.iconTopPadding,
    );
  }
}

/// 纯 Flutter 底部导航选中胶囊（图标 + 文字）。
///
/// - 颜色默认读取 `Theme.of(context).colorScheme`，可通过 [color]、[idleColor]
///   与 [backgroundColor] 覆盖；不依赖 glass shader 或状态管理。
/// - 选中指示器为圆角胶囊（圆角 = 高 / 2，默认色 `accent` alpha 0.16），
///   由单个 [CustomPaint] 绘制；图标颜色、缩放与字重按到指示器中心的距离
///   连续插值，避免目标格提前亮起或两个指示器并存。
/// - 不使用 InkWell，避免点击时出现方形水波纹；保留按钮与选中语义。
class PomeloNavCapsule extends StatefulWidget {
  const PomeloNavCapsule({
    super.key,
    required this.items,
    required this.currentIndex,
    this.onTap,
    this.metrics = const PomeloNavMetrics(),
    this.style = PomeloNavAnimationStyle.slide,
    this.color,
    this.idleColor,
    this.backgroundColor,
    this.borderColor,
    this.showBorder = true,
    this.boxShadow,
    this.maxWidth,
    this.expand = false,
  });

  /// 测试与外部定位选中指示器用的 Key。
  static const indicatorKey = ValueKey<String>('pomelo_nav_indicator');

  final List<PomeloNavItem> items;
  final int currentIndex;

  /// 点击某个标签的回调；为 null 时只展示不响应点击（可用于预览）。
  final ValueChanged<int>? onTap;

  final PomeloNavMetrics metrics;
  final PomeloNavAnimationStyle style;

  /// 强调色，默认取 `colorScheme.primary`。
  final Color? color;

  /// 未选中颜色，默认取 `colorScheme.onSurfaceVariant`。
  final Color? idleColor;

  /// 胶囊底色，默认取 `colorScheme.surface`。
  final Color? backgroundColor;

  /// 细边框颜色，默认取 `colorScheme.outlineVariant`（带透明度）。
  final Color? borderColor;

  /// 是否绘制细边框。
  final bool showBorder;

  /// 自定义阴影；为空时使用克制的柔和阴影，传 `const []` 可关闭阴影。
  final List<BoxShadow>? boxShadow;

  /// 胶囊最大宽度；未设置且 [expand] 为 false 时按 [PomeloNavMetrics.itemWidth]
  /// 收缩到刚好包裹所有标签。
  final double? maxWidth;

  /// 为 true 时胶囊横向撑满父级可用宽度（标签等分），供左侧 `Expanded` 布局使用。
  final bool expand;

  @override
  State<PomeloNavCapsule> createState() => _PomeloNavCapsuleState();
}

class _PomeloNavCapsuleState extends State<PomeloNavCapsule>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _durationFor(widget.style),
    value: 1,
  );

  /// 动画起点：上一次停留的索引。
  late int _from = _safeIndex(widget.currentIndex, widget.items.length);

  static int _safeIndex(int index, int count) =>
      index.clamp(0, math.max(0, count - 1)).toInt();

  static Duration _durationFor(PomeloNavAnimationStyle style) =>
      switch (style) {
        PomeloNavAnimationStyle.slide => const Duration(milliseconds: 320),
        PomeloNavAnimationStyle.smooth => const Duration(milliseconds: 280),
        PomeloNavAnimationStyle.jelly => const Duration(milliseconds: 380),
        PomeloNavAnimationStyle.fade => const Duration(milliseconds: 240),
        PomeloNavAnimationStyle.bounce => const Duration(milliseconds: 460),
      };

  @override
  void didUpdateWidget(PomeloNavCapsule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.duration != _durationFor(widget.style)) {
      _controller.duration = _durationFor(widget.style);
    }
    if (widget.currentIndex != oldWidget.currentIndex) {
      _from = _safeIndex(oldWidget.currentIndex, widget.items.length);
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final metrics = widget.metrics;
    final count = widget.items.length;
    final accent = widget.color ?? scheme.primary;
    final idleColor = widget.idleColor ?? scheme.onSurfaceVariant;
    final targetIndex = _safeIndex(widget.currentIndex, count);

    return SizedBox(
      height: metrics.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bounded = constraints.maxWidth.isFinite;
          final desiredWidth = metrics.itemWidth * count + metrics.inset * 2;
          final double outerWidth;
          if (widget.expand || constraints.hasTightWidth) {
            final available = bounded ? constraints.maxWidth : desiredWidth;
            outerWidth = widget.maxWidth == null
                ? available
                : math.min(available, widget.maxWidth!);
          } else {
            final available = bounded
                ? math.min(constraints.maxWidth, desiredWidth)
                : desiredWidth;
            outerWidth = widget.maxWidth == null
                ? available
                : math.min(available, widget.maxWidth!);
          }

          return Align(
            alignment: Alignment.center,
            heightFactor: 1,
            child: SizedBox(
              width: outerWidth,
              height: metrics.height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.backgroundColor ?? scheme.surface,
                  borderRadius: BorderRadius.circular(metrics.height / 2),
                  border: widget.showBorder
                      ? Border.all(
                          color:
                              widget.borderColor ??
                              scheme.outlineVariant.withValues(alpha: 0.45),
                        )
                      : null,
                  boxShadow:
                      widget.boxShadow ??
                      [
                        BoxShadow(
                          color: scheme.shadow.withValues(alpha: 0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                ),
                child: Padding(
                  padding: EdgeInsets.all(metrics.inset),
                  child: LayoutBuilder(
                    builder: (context, innerConstraints) {
                      final cellWidth = innerConstraints.maxWidth / count;
                      final cellHeight = innerConstraints.maxHeight;
                      return AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) {
                          final tween = PomeloNavIndicatorTween(
                            style: widget.style,
                            fromIndex: _from,
                            toIndex: targetIndex,
                            controller: _controller,
                          );
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  key: PomeloNavCapsule.indicatorKey,
                                  painter: PomeloNavIndicatorPainter(
                                    tween: tween,
                                    cellWidth: cellWidth,
                                    cellHeight: cellHeight,
                                    inset: metrics.inset,
                                    color: accent.withValues(alpha: 0.16),
                                  ),
                                ),
                              ),
                              for (var i = 0; i < count; i++)
                                Positioned(
                                  left: i * cellWidth,
                                  top: 0,
                                  width: cellWidth,
                                  height: cellHeight,
                                  child: _PomeloNavItemView(
                                    item: widget.items[i],
                                    emphasis: (1 - (tween.index - i).abs())
                                        .clamp(0.0, 1.0),
                                    metrics: metrics,
                                    color: accent,
                                    idleColor: idleColor,
                                    selected: targetIndex == i,
                                    onTap: widget.onTap == null
                                        ? null
                                        : () => widget.onTap!(i),
                                  ),
                                ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 选中指示器画笔：绘制单个圆角胶囊（半径 = 当前高 / 2）。
///
/// 公开以便复用和测试读取 `tween` 验证位移动画。
class PomeloNavIndicatorPainter extends CustomPainter {
  PomeloNavIndicatorPainter({
    required this.tween,
    required this.cellWidth,
    required this.cellHeight,
    required this.inset,
    required this.color,
  });

  final PomeloNavIndicatorTween tween;
  final double cellWidth;
  final double cellHeight;
  final double inset;
  final Color color;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final centerX = (tween.index + 0.5) * cellWidth;
    final baseW = math.max(0.0, cellWidth - inset);
    final baseH = math.max(0.0, cellHeight);
    final paint = Paint()
      ..color = color.withValues(
        alpha: (color.a * tween.opacity).clamp(0.0, 1.0),
      );
    final w = math.max(0.0, baseW * tween.stretchX);
    final h = math.max(0.0, baseH * tween.scale);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(centerX, canvasSize.height / 2),
          width: w,
          height: h,
        ),
        Radius.circular(h / 2),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(PomeloNavIndicatorPainter oldDelegate) =>
      oldDelegate.tween.index != tween.index ||
      oldDelegate.tween.opacity != tween.opacity ||
      oldDelegate.tween.stretchX != tween.stretchX ||
      oldDelegate.tween.scale != tween.scale ||
      oldDelegate.cellWidth != cellWidth ||
      oldDelegate.cellHeight != cellHeight ||
      oldDelegate.inset != inset ||
      oldDelegate.color != color;
}

class _PomeloNavItemView extends StatelessWidget {
  const _PomeloNavItemView({
    required this.item,
    required this.emphasis,
    required this.metrics,
    required this.color,
    required this.idleColor,
    required this.selected,
    required this.onTap,
  });

  final PomeloNavItem item;
  final double emphasis;
  final PomeloNavMetrics metrics;
  final Color color;
  final Color idleColor;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = Color.lerp(idleColor, color, emphasis)!;
    final iconData = item.activeIcon != null && selected
        ? item.activeIcon!
        : item.icon;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: EdgeInsets.only(top: metrics.iconTopPadding),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    key: ValueKey('pomelo_nav_scale_${item.label}'),
                    scale: lerpDouble(0.92, 1.0, emphasis),
                    child: Icon(iconData, size: metrics.iconSize, color: fg),
                  ),
                  SizedBox(height: metrics.iconTextGap),
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: metrics.fontSize,
                      fontWeight: emphasis > 0.5
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
