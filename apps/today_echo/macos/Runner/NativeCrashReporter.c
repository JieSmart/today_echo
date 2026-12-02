// macOS 原生崩溃落盘：纯 C 信号处理器。
//
// 设计约束（与 Dart 侧 NativeCrashScanner 的 JSON 契约配套）：
// - 处理器内不做内存分配、不调用 Objective-C/Flutter/Dart 运行时；
// - 只用 open/write/close、backtrace、clock_gettime、signal/raise 等
//   async-signal-safe 或接近安全的系统调用；
// - 写完恢复默认处理器并 re-raise，绝不吞掉崩溃；
// - 文件：`<crash_dir>/native-<毫秒时间戳>-<pid>.json`。crash_dir 由 Swift
//   经 echo_set_native_crash_dir 传入（缺省回退 `$HOME/.today_echo/crashes/native`）。
//
// 注意：backtrace() 只写地址（不含符号名）。符号化留给事后用 atos 处理，
// 避免在 handler 里调用 malloc/backtrace_symbols。

#include "NativeCrashReporter.h"

#include <execinfo.h>
#include <fcntl.h>
#include <limits.h>
#include <mach-o/dyld.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define ECHO_MAX_FRAMES 32

static char g_dir[PATH_MAX];
static char g_executable[PATH_MAX];
static volatile sig_atomic_t g_in_handler = 0;
static volatile sig_atomic_t g_installed = 0;

static const int kSignals[] = {SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP};

static void write_all(int fd, const char *data, size_t length) {
  while (length > 0) {
    ssize_t written = write(fd, data, length);
    if (written <= 0) {
      return;
    }
    data += written;
    length -= (size_t)written;
  }
}

static void write_str(int fd, const char *text) {
  write_all(fd, text, strlen(text));
}

static void write_uint(int fd, unsigned long long value) {
  char buffer[32];
  size_t index = sizeof(buffer);
  if (value == 0) {
    write_all(fd, "0", 1);
    return;
  }
  while (value > 0 && index > 0) {
    buffer[--index] = (char)('0' + (value % 10));
    value /= 10;
  }
  write_all(fd, buffer + index, sizeof(buffer) - index);
}

static void write_hex(int fd, uintptr_t value) {
  static const char digits[] = "0123456789abcdef";
  char buffer[2 + sizeof(uintptr_t) * 2];
  size_t index = sizeof(buffer);
  if (value == 0) {
    write_all(fd, "0x0", 3);
    return;
  }
  while (value > 0 && index > 2) {
    buffer[--index] = digits[value & 0xf];
    value >>= 4;
  }
  buffer[--index] = 'x';
  buffer[--index] = '0';
  write_all(fd, buffer + index, sizeof(buffer) - index);
}

/// 把任意文本写成合法 JSON 字符串内容（含引号/反斜杠/控制字符转义）。
static void write_json_escaped(int fd, const char *text) {
  static const char hex[] = "0123456789abcdef";
  for (const unsigned char *p = (const unsigned char *)text; *p != '\0'; p++) {
    switch (*p) {
      case '"':
        write_all(fd, "\\\"", 2);
        break;
      case '\\':
        write_all(fd, "\\\\", 2);
        break;
      case '\n':
        write_all(fd, "\\n", 2);
        break;
      case '\r':
        write_all(fd, "\\r", 2);
        break;
      case '\t':
        write_all(fd, "\\t", 2);
        break;
      default:
        if (*p < 0x20) {
          char escaped[6] = {'\\', 'u', '0', '0', hex[*p >> 4], hex[*p & 0xf]};
          write_all(fd, escaped, 6);
        } else {
          write_all(fd, (const char *)p, 1);
        }
        break;
    }
  }
}

static const char *signal_name(int sig) {
  switch (sig) {
    case SIGABRT:
      return "SIGABRT";
    case SIGSEGV:
      return "SIGSEGV";
    case SIGBUS:
      return "SIGBUS";
    case SIGILL:
      return "SIGILL";
    case SIGFPE:
      return "SIGFPE";
    case SIGTRAP:
      return "SIGTRAP";
    default:
      return "UNKNOWN";
  }
}

/// 在栈上拼路径；超出容量返回 0（绝不越界）。
static int build_crash_path(char *out, size_t capacity, int signal) {
  struct timespec ts;
  if (clock_gettime(CLOCK_REALTIME, &ts) != 0) {
    ts.tv_sec = 0;
    ts.tv_nsec = 0;
  }
  const unsigned long long millis =
      (unsigned long long)ts.tv_sec * 1000ULL + (unsigned long long)(ts.tv_nsec / 1000000L);

  size_t used = 0;
  // 文件名：native-<毫秒时间戳>-<pid>.json（与 Dart 侧扫描器契约一致，
  // 不得多出尾部分隔符）。
  const char *parts[] = {g_dir, "/native-", NULL, ".json"};
  char numbers[64];
  size_t number_index = 0;
  unsigned long long value = millis;
  char reversed[32];
  size_t count = 0;
  if (value == 0) {
    reversed[count++] = '0';
  }
  while (value > 0) {
    reversed[count++] = (char)('0' + (value % 10));
    value /= 10;
  }
  while (count > 0) {
    numbers[number_index++] = reversed[--count];
  }
  numbers[number_index++] = '-';
  value = (unsigned long long)getpid();
  count = 0;
  if (value == 0) {
    reversed[count++] = '0';
  }
  while (value > 0) {
    reversed[count++] = (char)('0' + (value % 10));
    value /= 10;
  }
  while (count > 0) {
    numbers[number_index++] = reversed[--count];
  }
  numbers[number_index] = '\0';
  parts[2] = numbers;

  for (size_t i = 0; i < sizeof(parts) / sizeof(parts[0]); i++) {
    const char *part = parts[i];
    const size_t length = strlen(part);
    if (used + length + 1 > capacity) {
      return 0;
    }
    memcpy(out + used, part, length);
    used += length;
  }
  out[used] = '\0';
  (void)signal;
  return 1;
}

static void write_report(int signal) {
  char path[PATH_MAX];
  if (!build_crash_path(path, sizeof(path), signal)) {
    return;
  }
  const int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0600);
  if (fd < 0) {
    return;
  }

  write_str(fd, "{\"source\":\"macos-signal\",\"timestamp\":");
  struct timespec ts;
  if (clock_gettime(CLOCK_REALTIME, &ts) == 0) {
    write_uint(fd, (unsigned long long)ts.tv_sec * 1000ULL +
                       (unsigned long long)(ts.tv_nsec / 1000000L));
  } else {
    write_uint(fd, 0);
  }
  write_str(fd, ",\"signal\":");
  write_uint(fd, (unsigned long long)signal);
  write_str(fd, ",\"signalName\":\"");
  write_str(fd, signal_name(signal));
  write_str(fd, "\",\"pid\":");
  write_uint(fd, (unsigned long long)getpid());
  write_str(fd, ",\"executable\":\"");
  write_json_escaped(fd, g_executable);
  write_str(fd, "\",\"backtrace\":\"");

  void *frames[ECHO_MAX_FRAMES];
  const int frame_count = backtrace(frames, ECHO_MAX_FRAMES);
  for (int i = 0; i < frame_count; i++) {
    if (i > 0) {
      write_all(fd, "\\n", 2);
    }
    write_hex(fd, (uintptr_t)frames[i]);
  }
  write_str(fd, "\"}\n");

  close(fd);
}

static void crash_handler(int sig) {
  if (g_in_handler) {
    // 在处理器里再次崩溃：不要再写文件，直接恢复默认行为。
    signal(sig, SIG_DFL);
    sigset_t unblock;
    sigemptyset(&unblock);
    sigaddset(&unblock, sig);
    sigprocmask(SIG_UNBLOCK, &unblock, NULL);
    raise(sig);
    _exit(128 + sig);
  }
  g_in_handler = 1;
  write_report(sig);
  // 恢复默认处理器并 re-raise，保留系统原有的崩溃行为（崩溃报告/退出码）。
  // 处理器执行期间该信号默认被阻塞，先解除阻塞，raise 才会真正按默认行为终止。
  signal(sig, SIG_DFL);
  sigset_t unblock;
  sigemptyset(&unblock);
  sigaddset(&unblock, sig);
  sigprocmask(SIG_UNBLOCK, &unblock, NULL);
  raise(sig);
  _exit(128 + sig);
}

/// 逐级 mkdir；已存在不算失败。
static void ensure_directory(const char *path) {
  char buffer[PATH_MAX];
  const size_t length = strlen(path);
  if (length == 0 || length >= sizeof(buffer)) {
    return;
  }
  memcpy(buffer, path, length + 1);
  for (char *p = buffer + 1; *p != '\0'; p++) {
    if (*p != '/') {
      continue;
    }
    *p = '\0';
    (void)mkdir(buffer, 0700);
    *p = '/';
  }
  (void)mkdir(buffer, 0700);
}

void echo_set_native_crash_dir(const char *dir) {
  if (dir == NULL || dir[0] == '\0') {
    return;
  }
  const size_t length = strlen(dir);
  if (length >= sizeof(g_dir)) {
    return;
  }
  memcpy(g_dir, dir, length + 1);
  ensure_directory(g_dir);
}

void echo_install_native_crash_handlers(void) {
  if (g_installed) {
    return;
  }
  g_installed = 1;

  // Swift 已显式指定目录（NSHomeDirectory 口径）；仅在未指定时回退 $HOME。
  if (g_dir[0] == '\0') {
    const char *home = getenv("HOME");
    if (home == NULL || home[0] == '\0') {
      return;
    }
    const char *suffix = "/.today_echo/crashes/native";
    const size_t home_length = strlen(home);
    const size_t suffix_length = strlen(suffix);
    if (home_length + suffix_length + 1 > sizeof(g_dir)) {
      return;
    }
    memcpy(g_dir, home, home_length);
    memcpy(g_dir + home_length, suffix, suffix_length + 1);
    ensure_directory(g_dir);
  }

  uint32_t executable_size = sizeof(g_executable);
  if (_NSGetExecutablePath(g_executable, &executable_size) != 0) {
    g_executable[0] = '\0';
  }

  for (size_t i = 0; i < sizeof(kSignals) / sizeof(kSignals[0]); i++) {
    struct sigaction action;
    memset(&action, 0, sizeof(action));
    action.sa_handler = crash_handler;
    sigemptyset(&action.sa_mask);
    action.sa_flags = 0;
    (void)sigaction(kSignals[i], &action, NULL);
  }
}
