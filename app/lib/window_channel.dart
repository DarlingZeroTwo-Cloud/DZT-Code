import 'dart:io';

import 'package:flutter/services.dart';

/// 与桌面原生 runner 通信的窗口控制通道。
/// Windows / Linux 均隐藏了系统标题栏，由 Flutter 自绘标题栏统一承担
/// 最小化、最大化、关闭与拖动。
class WindowChannel {
  static const MethodChannel _channel = MethodChannel('dzt_code/window');

  static Future<void> minimize() => _call('minimize');
  static Future<void> toggleMaximize() => _call('toggleMaximize');
  static Future<void> close() => _call('close');

  /// 按屏幕像素增量移动窗口（由标题栏拖动产生）。
  static Future<void> move(double dx, double dy) =>
      _call('move', {'dx': dx, 'dy': dy});

  static Future<void> _call(String method, [Object? args]) async {
    if (!Platform.isWindows && !Platform.isLinux) return;
    try {
      await _channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // 测试环境或未实现通道时静默忽略
    } catch (_) {}
  }
}
