/// 共享 UI 与响应式组件库（pomelo 音乐播放器与 pomelo-reader 共用单一来源）。
///
/// 包含：双轴响应式框架（原 `responsive_kit` 全部能力）、iOS 风格分组设置组件
/// （`GroupCard` / `SettingsItem` / `SectionHeader` 等）以及按 `DeviceTier` 分流的
/// 自适应弹层与上下文菜单。
///
/// 组件颜色全部读取 `Theme.of(context).colorScheme` 与 `Theme.cardTheme`，
/// 宿主各自注入主题色板即可保持各自品牌视觉。
library;

export 'responsive.dart';
export 'src/tokens.dart';
export 'src/motion.dart';
export 'src/widgets/section_header.dart';
export 'src/widgets/group_card.dart';
export 'src/widgets/settings_item.dart';
export 'src/widgets/settings_select.dart';
export 'src/widgets/settings_stepper.dart';
export 'src/widgets/cycle_setting_item.dart';
export 'src/widgets/focus_highlight.dart';
export 'src/widgets/selection_sheet.dart';
export 'src/widgets/adaptive_dialog.dart';
export 'src/widgets/context_menu.dart';
export 'src/widgets/drop_menu.dart';
export 'src/widgets/nav_capsule.dart';
export 'src/widgets/floating_nav_bar.dart';
