// Minimal Arduino / ESP32 stand-ins so the hub control code runs on a PC.
// Only what control.ino, ug_tank.ino and hub_logic need. Not a full Arduino core.
#pragma once
#include <cstdint>
#include <cstring>
#include <cstdio>
#include <cstdarg>
#include <cmath>
#include <ctime>
#include <string>
#include <map>
#include <algorithm>

typedef bool boolean;
#define F(x) (x)
#define HIGH 1
#define LOW  0
#define INPUT 0
#define OUTPUT 1
#define INPUT_PULLUP 2

// ── fake clock + pins (driven by the test) ──
extern unsigned long g_fakeMs;
inline unsigned long millis() { return g_fakeMs; }
inline unsigned long micros() { return g_fakeMs * 1000UL; }
extern int g_pinOut[64];
extern int g_pinIn[64];
inline void pinMode(int, int) {}
inline void digitalWrite(int p, int v) { if (p >= 0 && p < 64) g_pinOut[p] = v; }
inline int  digitalRead(int p) { return (p >= 0 && p < 64) ? g_pinIn[p] : HIGH; }
inline void delay(unsigned long) {}

#include <type_traits>
template <class A, class B> typename std::common_type<A, B>::type min(A a, B b) { return a < b ? a : b; }
template <class A, class B> typename std::common_type<A, B>::type max(A a, B b) { return a > b ? a : b; }
template <class T, class L, class H> T constrain(T x, L lo, H hi) { return x < lo ? (T)lo : (x > hi ? (T)hi : x); }

inline size_t strlcpy(char* d, const char* s, size_t n) {
  size_t l = strlen(s);
  if (n) { size_t c = l >= n ? n - 1 : l; memcpy(d, s, c); d[c] = 0; }
  return l;
}

// ── String (subset of Arduino String) ──
class String {
 public:
  std::string s;
  String() {}
  String(const char* c) : s(c ? c : "") {}
  String(const std::string& x) : s(x) {}
  String(char c) : s(1, c) {}
  String(int v) : s(std::to_string(v)) {}
  String(unsigned int v) : s(std::to_string(v)) {}
  String(long v) : s(std::to_string(v)) {}
  String(unsigned long v) : s(std::to_string(v)) {}
  String(float v, int dec = 2) { fmt(v, dec); }
  String(double v, int dec = 2) { fmt(v, dec); }
  void fmt(double v, int dec) { char b[48]; snprintf(b, sizeof b, "%.*f", dec, v); s = b; }
  const char* c_str() const { return s.c_str(); }
  unsigned length() const { return (unsigned)s.size(); }
  bool isEmpty() const { return s.empty(); }
  String& operator+=(const String& o) { s += o.s; return *this; }
  bool operator==(const char* o) const { return s == o; }
  bool operator==(const String& o) const { return s == o.s; }
  bool operator!=(const char* o) const { return s != o; }
  int indexOf(const char* x) const { auto p = s.find(x); return p == std::string::npos ? -1 : (int)p; }
  bool startsWith(const char* x) const { return s.rfind(x, 0) == 0; }
};
inline String operator+(const String& a, const String& b) { return String(a.s + b.s); }
inline String operator+(const String& a, const char* b) { return String(a.s + b); }
inline String operator+(const char* a, const String& b) { return String(std::string(a) + b.s); }
inline String operator+(const String& a, int b) { return a + String(b); }
inline String operator+(const String& a, long b) { return a + String(b); }
inline String operator+(const String& a, unsigned long b) { return a + String(b); }

// ── Serial → captured log ──
extern std::string g_log;
extern bool g_verbose;
struct FakeSerial {
  void printf(const char* f, ...) {
    char b[512]; va_list a; va_start(a, f); vsnprintf(b, sizeof b, f, a); va_end(a);
    g_log += b; if (g_verbose) fputs(b, stdout);
  }
  void println(const char* t = "") { g_log += t; g_log += "\n"; if (g_verbose) puts(t); }
  void println(const String& t) { println(t.c_str()); }
  void print(const char* t) { g_log += t; if (g_verbose) fputs(t, stdout); }
};
extern FakeSerial Serial;

// ── Preferences (NVS) → in-memory store that survives a fake reboot ──
extern std::map<std::string, std::string> g_nvs;
class Preferences {
 public:
  bool begin(const char*, bool = false) { return true; }
  void end() {}
  void putUShort(const char* k, uint16_t v) { g_nvs[k] = std::to_string(v); }
  uint16_t getUShort(const char* k, uint16_t d = 0) { return has(k) ? (uint16_t)std::stoul(g_nvs[k]) : d; }
  void putUChar(const char* k, uint8_t v) { g_nvs[k] = std::to_string(v); }
  uint8_t getUChar(const char* k, uint8_t d = 0) { return has(k) ? (uint8_t)std::stoul(g_nvs[k]) : d; }
  void putInt(const char* k, int v) { g_nvs[k] = std::to_string(v); }
  int getInt(const char* k, int d = 0) { return has(k) ? std::stoi(g_nvs[k]) : d; }
  void putUInt(const char* k, uint32_t v) { g_nvs[k] = std::to_string(v); }
  uint32_t getUInt(const char* k, uint32_t d = 0) { return has(k) ? (uint32_t)std::stoul(g_nvs[k]) : d; }
  void putULong(const char* k, uint32_t v) { putUInt(k, v); }
  uint32_t getULong(const char* k, uint32_t d = 0) { return getUInt(k, d); }
  void putFloat(const char* k, float v) { g_nvs[k] = std::to_string(v); }
  float getFloat(const char* k, float d = 0) { return has(k) ? std::stof(g_nvs[k]) : d; }
  void putBool(const char* k, bool v) { g_nvs[k] = v ? "1" : "0"; }
  bool getBool(const char* k, bool d = false) { return has(k) ? g_nvs[k] == "1" : d; }
  void putString(const char* k, const char* v) { g_nvs[k] = v; }
  void putString(const char* k, const String& v) { g_nvs[k] = v.s; }
  String getString(const char* k, const String& d = String()) { return has(k) ? String(g_nvs[k]) : d; }
  void putBytes(const char* k, const void* v, size_t n) { g_nvs[k] = std::string((const char*)v, n); }
  size_t getBytesLength(const char* k) { return has(k) ? g_nvs[k].size() : 0; }
  size_t getBytes(const char* k, void* out, size_t n) {
    if (!has(k)) return 0; size_t m = std::min(n, g_nvs[k].size()); memcpy(out, g_nvs[k].data(), m); return m; }
  bool isKey(const char* k) { return has(k); }
  void remove(const char* k) { g_nvs.erase(k); }
 private:
  bool has(const char* k) { return g_nvs.count(k) > 0; }
};

// ── FreeRTOS / ESP bits used by controlTask (never called in tests) ──
inline void esp_task_wdt_add(void*) {}
inline void esp_task_wdt_reset() {}
#define pdMS_TO_TICKS(x) (x)
inline void vTaskDelay(unsigned long) {}
