// Tell the Arduino core NOT to mark a freshly updated image valid at boot.
// ota.ino marks it valid only after its own self-test (otaVerifyTick);
// a crash or failed self-test before that makes the bootloader roll back.
// Kept in a .cpp file: the .ino prototype generator would give it C++ linkage.
#include <Arduino.h>

extern "C" bool verifyRollbackLater() { return true; }
