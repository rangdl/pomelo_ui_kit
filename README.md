# pomelo_ui_kit

`pomelo`（音乐播放器）与 `pomelo-reader`（柚子阅读）共用的 Flutter UI 与响应式基础包。

## 内容

- **响应式框架**（原 `responsive_kit` 内嵌）：`DeviceTier`（交互形态）与 `WidthBand`（布局粒度，含 `compactHeight` 高度降级）双轴正交；`ContentFrame`、`AdaptiveGrid`、`showAdaptiveModal` / `showAdaptivePanel` / `showAdaptiveSelection` / `showAdaptiveConfirm`、`MirroredSideInsets` 等。
- **设置与分组列表组件**：`SectionHeader`、`GroupCard`、`SettingsItem`、`SettingsSelect`、`CycleSettingItem`、`StepperSettingItem`、`AppFocusHighlight`。
- **通用入口薄封装**：`showAppModal` / `showAppCustomDialog` / `showAppPanel` / `showAppConfirm` / `showSelectionSheet` / `showAppContextMenu`。

## 约定

1. 组件颜色只从 `Theme.of(context).colorScheme` 和 `Theme.cardTheme` 读取；两个 App 各自在主题里注入主色与卡片色。
2. 只放无业务依赖的通用结构与交互；业务文案通过参数传入。
3. 通过 Git submodule 挂载到各主项目的 `packages/pomelo_ui_kit` 目录，主项目 `pubspec.yaml` 使用 `path: packages/pomelo_ui_kit` 引用。
