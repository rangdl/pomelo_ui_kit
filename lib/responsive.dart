/// 纯响应式框架入口（仅含原 `responsive_kit` 符号，不含设置组件与 UI 令牌）。
///
/// 供宿主 `app_responsive.dart` 薄壳 re-export，避免把 `AppSpacing`/`AppMotion`
/// 等共享 UI 令牌与宿主自身的 tokens.dart 造成同名冲突。
library;

export 'src/responsive/responsive.dart';
