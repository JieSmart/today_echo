/// echo_platform 插件的示例宿主，仅供插件集成测试与手动验证使用。
library;

import 'package:echo_platform/echo_platform.dart';
import 'package:flutter/material.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: _HomePage());
  }
}

class _HomePage extends StatefulWidget {
  const _HomePage();

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  final _guard = createSleepGuard();
  bool _active = false;

  Future<void> _toggle() async {
    if (_active) {
      await _guard.release();
    } else {
      await _guard.acquire('today_echo_example');
    }
    final native = _guard is MacSleepGuard ? await _guard.isSleepAssertionActive() : false;
    if (mounted) setState(() => _active = native);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_active ? '休眠断言已持有' : '休眠断言未持有'),
            const SizedBox(height: 16),
            FilledButton(onPressed: _toggle, child: Text(_active ? 'release' : 'acquire')),
            const SizedBox(height: 16),
            Text('launchAtLogin: ${_launchAtLogin ?? '...'}'),
            FilledButton(
              onPressed: () async {
                final current = await EchoPlatform.isLaunchAtLogin();
                await EchoPlatform.setLaunchAtLogin(!current);
                final value = await EchoPlatform.isLaunchAtLogin();
                if (mounted) setState(() => _launchAtLogin = value);
              },
              child: const Text('toggle launch at login'),
            ),
          ],
        ),
      ),
    );
  }

  bool? _launchAtLogin;
}
