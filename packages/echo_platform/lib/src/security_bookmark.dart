/// macOS 沙盒安全作用域 bookmark 的创建与解析封装。
///
/// 用途：数据存储路径指向容器之外时（如外置盘 / 个人目录），Release 沙盒
/// 下只有 powerbox 授权的 bookmark 才有持久读写权。迁移完成后把 bookmark
/// 一并存进指针文件，启动时先解析恢复访问权、再落路径。
///
/// 非沙盒（Debug 构建注释了沙盒 entitlement）或非 macOS 平台上这些调用
/// 优雅空转：失败一律返回 null 并记日志降级，绝不抛致命错——bookmark 只是
/// 权限增强，不是数据本身。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart';

import 'channel.dart';

/// 安全作用域 bookmark 的静态封装。
abstract final class SecurityBookmarks {
  /// 为 [path] 创建 bookmark，返回 base64；失败返回 null。
  static Future<String?> save(String path) async {
    if (path.isEmpty) {
      echoLog('平台', 'bookmark 路径为空（非致命，按无 bookmark 继续）');
      return null;
    }
    try {
      final base64 = await echoPlatformMethodChannel.invokeMethod<String>(
        EchoPlatformMethods.saveSecurityBookmark,
        <String, Object?>{'path': path},
      );
      if (base64 == null || base64.isEmpty) {
        echoLog('平台', 'bookmark 创建失败（非致命，按无 bookmark 继续）');
        return null;
      }
      return base64;
    } on PlatformException catch (error, stackTrace) {
      echoLogError('平台', 'bookmark 创建异常，按无 bookmark 继续', error, stackTrace);
      return null;
    } on MissingPluginException {
      // 非 macOS（无原生实现）：bookmark 本就无意义。
      return null;
    }
  }

  /// 解析 bookmark 并开始访问对应目录（进程存活期内不 stop），返回路径；
  /// 失败返回 null。
  static Future<String?> resolve(String base64Bookmark) async {
    if (base64Bookmark.isEmpty) {
      echoLog('平台', 'bookmark 为空（非致命，回退路径直读）');
      return null;
    }
    try {
      final path = await echoPlatformMethodChannel.invokeMethod<String>(
        EchoPlatformMethods.resolveSecurityBookmark,
        <String, Object?>{'bookmark': base64Bookmark},
      );
      if (path == null || path.isEmpty) {
        echoLog('平台', 'bookmark 解析失败（非致命，回退路径直读）');
        return null;
      }
      if (!Directory(path).existsSync()) {
        // 解析成功但目录已被删除：返回它只会让上层拿着一条死路径，
        // 按解析失败处理，让调用方回落指针路径 / 默认位置。
        echoLog('平台', 'bookmark 指向的目录已不存在（非致命，回退路径直读）：$path');
        return null;
      }
      return path;
    } on PlatformException catch (error, stackTrace) {
      echoLogError('平台', 'bookmark 解析异常，回退路径直读', error, stackTrace);
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
