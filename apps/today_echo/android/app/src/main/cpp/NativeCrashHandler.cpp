// Android NDK 原生崩溃落盘：纯 C++ 信号处理器。
//
// 与 Java 未捕获异常、macOS 信号处理器共用同一份 JSON 契约：
// `filesDir/TodayEcho/crashes/native/native-<毫秒时间戳>-<pid>.json`。
// handler 内只做 open/write/close、_Unwind_Backtrace 与 sigaction/raise；
// 不调用 JVM、JNI 或任何 Java 运行时。写完恢复原 sigaction 并 re-raise。
//
// 注意：Android bionic 不提供 execinfo 的 backtrace_symbols_fd，这里用
// `_Unwind_Backtrace` 收集指令地址并自己写十六进制；符号化交给 ndk-stack
// 事后处理（见 docs/native-crash-mic.md）。

#include <jni.h>

#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdint.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include <unwind.h>

#define ECHO_MAX_FRAMES 32

static char g_dir[PATH_MAX];
static char g_executable[PATH_MAX];
static struct sigaction g_old_actions[5];
static const int kSignals[] = {SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGFPE};
static volatile sig_atomic_t g_in_handler = 0;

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
    default:
      return "UNKNOWN";
  }
}

struct FrameBuffer {
  uintptr_t *frames;
  int count;
  int capacity;
};

static _Unwind_Reason_Code unwind_callback(struct _Unwind_Context *context, void *arg) {
  FrameBuffer *buffer = (FrameBuffer *)arg;
  if (buffer->count >= buffer->capacity) {
    return _URC_END_OF_STACK;
  }
  const uintptr_t ip = (uintptr_t)_Unwind_GetIP(context);
  if (ip != 0) {
    buffer->frames[buffer->count++] = ip;
  }
  return _URC_NO_REASON;
}

/// 拼路径：g_dir + /native-<ms>-<pid>.json；容量不足返回 0。
static int build_crash_path(char *out, size_t capacity) {
  struct timespec ts;
  if (clock_gettime(CLOCK_REALTIME, &ts) != 0) {
    ts.tv_sec = 0;
    ts.tv_nsec = 0;
  }
  const unsigned long long millis =
      (unsigned long long)ts.tv_sec * 1000ULL + (unsigned long long)(ts.tv_nsec / 1000000L);

  char numbers[64];
  size_t number_index = 0;
  char reversed[32];
  size_t count = 0;
  unsigned long long value = millis;
  if (value == 0) reversed[count++] = '0';
  while (value > 0) {
    reversed[count++] = (char)('0' + (value % 10));
    value /= 10;
  }
  while (count > 0) numbers[number_index++] = reversed[--count];
  numbers[number_index++] = '-';
  value = (unsigned long long)getpid();
  count = 0;
  if (value == 0) reversed[count++] = '0';
  while (value > 0) {
    reversed[count++] = (char)('0' + (value % 10));
    value /= 10;
  }
  while (count > 0) numbers[number_index++] = reversed[--count];
  numbers[number_index] = '\0';

  const char *prefix = "/native-";
  const char *suffix = ".json";
  const size_t needed = strlen(g_dir) + strlen(prefix) + strlen(numbers) + strlen(suffix) + 1;
  if (needed > capacity) {
    return 0;
  }
  size_t used = 0;
  const char *parts[] = {g_dir, prefix, numbers, suffix};
  for (size_t i = 0; i < sizeof(parts) / sizeof(parts[0]); i++) {
    const size_t length = strlen(parts[i]);
    memcpy(out + used, parts[i], length);
    used += length;
  }
  out[used] = '\0';
  return 1;
}

static void write_report(int signal) {
  char path[PATH_MAX];
  if (!build_crash_path(path, sizeof(path))) {
    return;
  }
  const int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0600);
  if (fd < 0) {
    return;
  }

  write_str(fd, "{\"source\":\"android-native\",\"timestamp\":");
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

  uintptr_t frames[ECHO_MAX_FRAMES];
  FrameBuffer buffer = {frames, 0, ECHO_MAX_FRAMES};
  _Unwind_Backtrace(unwind_callback, &buffer);
  for (int i = 0; i < buffer.count; i++) {
    if (i > 0) {
      write_all(fd, "\\n", 2);
    }
    write_hex(fd, buffer.frames[i]);
  }
  write_str(fd, "\"}\n");
  close(fd);
}

static void crash_handler(int signal) {
  if (g_in_handler) {
    signal(signal, SIG_DFL);
    sigset_t unblock;
    sigemptyset(&unblock);
    sigaddset(&unblock, signal);
    sigprocmask(SIG_UNBLOCK, &unblock, nullptr);
    raise(signal);
    _exit(128 + signal);
  }
  g_in_handler = 1;
  write_report(signal);
  for (size_t i = 0; i < sizeof(kSignals) / sizeof(kSignals[0]); i++) {
    if (kSignals[i] == signal) {
      sigaction(signal, &g_old_actions[i], nullptr);
      break;
    }
  }
  // 处理器运行期间该信号被阻塞；解除后再 re-raise，让系统默认行为接手。
  sigset_t unblock;
  sigemptyset(&unblock);
  sigaddset(&unblock, signal);
  sigprocmask(SIG_UNBLOCK, &unblock, nullptr);
  raise(signal);
  _exit(128 + signal);
}

extern "C" JNIEXPORT void JNICALL
Java_cn_jiedev_today_echo_NativeCrashHandler_nativeInstall(JNIEnv *env, jobject /*thiz*/,
                                                           jstring dir) {
  if (dir == nullptr) {
    return;
  }
  const char *raw = env->GetStringUTFChars(dir, nullptr);
  if (raw == nullptr) {
    return;
  }
  const size_t length = strlen(raw);
  if (length < sizeof(g_dir)) {
    memcpy(g_dir, raw, length + 1);
  }
  env->ReleaseStringUTFChars(dir, raw);
  if (g_dir[0] == '\0') {
    return;
  }

  // 目录由 Kotlin 侧创建；这里再 mkdir 一次，已存在时忽略错误。
  (void)mkdir(g_dir, 0700);
  const ssize_t executable_length = readlink("/proc/self/exe", g_executable, sizeof(g_executable) - 1);
  if (executable_length > 0) {
    g_executable[executable_length] = '\0';
  }

  for (size_t i = 0; i < sizeof(kSignals) / sizeof(kSignals[0]); i++) {
    struct sigaction action;
    memset(&action, 0, sizeof(action));
    action.sa_handler = crash_handler;
    sigemptyset(&action.sa_mask);
    action.sa_flags = 0;
    sigaction(kSignals[i], &action, &g_old_actions[i]);
  }
}
