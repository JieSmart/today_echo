// Hand-written: runs the platform event loop for a plain Dart program.
//
// LOCAL PATCH (today_echo, 2026-10-15): Dart 3.15 removed the snapshot
// isolate APIs (Isolate.create / runSync / runEventLoopSync) the upstream
// implementation was built on. Plain-Dart desktop programs (the only callers
// of runNativeApp) are not used by this project -- Flutter's engine runs the
// loop itself -- so the body throws instead of compiling against the removed
// APIs, and the private helpers the old body used are deleted with it.
// Restore the upstream file when nativeapi ships a Dart >= 3.15 compatible
// release (tracked upstream as unpatched at 0.5.3).

/// Runs a desktop app from a plain Dart program (`dart run`), without Flutter.
///
/// [main] builds the app: it creates windows and views and registers
/// listeners. It runs in a new isolate that lives on the platform's UI thread,
/// where every call into nativeapi and every event callback then happens,
/// while that isolate's timers, futures and streams keep working as usual.
/// Pass a top-level or static function: it crosses into the new isolate, so
/// it must not capture state.
///
/// The process ends when the app quits: through `Application.instance.quit()`,
/// with its exit code, or when the user quits it from the Dock or with Cmd+Q.
/// Listeners registered in [main] still get `ApplicationExitingEvent` first.
/// The process then ends at once, without the teardown `exit()` from
/// `dart:io` would run (the Dart VM's threads are still busy): windows and
/// tray icons go with it. An uncaught error in the app prints and exits with
/// status 255, as it would in the main isolate.
///
/// Call it at most once, from `main()`, before anything else in nativeapi:
/// the objects nativeapi hands out belong to the thread that created them.
///
/// On macOS AppKit only works on the process's first thread, which the Dart
/// VM keeps parked while `main()` runs elsewhere; the app takes that thread
/// over. On Windows and Linux it gets a thread of its own. Not for Flutter,
/// whose engine already runs the loop, nor for Android or iOS: throws a
/// [StateError] there.
void runNativeApp(void Function() main) {
  throw UnsupportedError(
    'runNativeApp is disabled by a local patch: Dart 3.15 removed the '
    'snapshot-isolate APIs it depends on. Not used by Flutter apps.',
  );
}
