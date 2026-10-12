/// echo_platform 插件的示例宿主，仅供插件集成测试使用。
library;

import 'package:flutter/material.dart';

void main() => runApp(
  const MaterialApp(
    home: Scaffold(body: Center(child: Text('echo_platform'))),
  ),
);
