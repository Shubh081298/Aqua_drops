// ═══════════════════════════════════════════════════════════════════
//  LOCAL MOTOR PUSH BUTTON (MOTOR_BTN_PIN). Runs in the control task,
//  works with no Wi-Fi / cloud.
//
//  Hold 3 s (BTN_HOLD_MS) — acts at the 3 s mark while still held:
//    motor OFF + MANUAL mode → motor ON,  1 beep
//    motor ON  (any mode)    → motor OFF, 1 beep; in AUTO it also switches
//                              to MANUAL (same as the app Stop), so AUTO
//                              does not start it again 30 s later
//    start not allowed       → 3 quick beeps (AUTO / status-only mode,
//                              cooldown, fault, tank full, UG empty, …)
//  Release before 3 s → nothing. Holding longer → nothing more until released.
// ═══════════════════════════════════════════════════════════════════

void buttonBegin() {
  pinMode(MOTOR_BTN_PIN, INPUT_PULLUP);
}

// One 3 s hold. Also used by the Serial "BUTTON" command. Takes g_mx itself.
void buttonAction() {
  String why;
  bool   started = false, stopped = false;
  LOCK();
  if (motorOn()) {
    bool wasAuto = gs.autoMode;
    stopMotor("button");
    gs.autoMode = false;
    gs.statusDirty = true;
    stopped = true;
    if (wasAuto) Serial.println(F("[BTN ] Mode → manual (stopped by button)"));
  } else if (statusOnly()) {
    why = "status-only mode: motor control is off";
  } else if (gs.autoMode) {
    why = "auto mode: the button starts the motor only in manual mode";
  } else {
    why = startMotor("button");
    started = why.isEmpty();
  }
  UNLOCK();

  if (started)      { Serial.println(F("[BTN ] Motor ON (button)"));  buzz(BZ_BEEP1); }
  else if (stopped) { Serial.println(F("[BTN ] Motor OFF (button)")); buzz(BZ_BEEP1); }
  else              { Serial.printf("[BTN ] ✗ Start refused: %s\n", why.c_str()); buzz(BZ_REFUSED3); }
}

void buttonTick(unsigned long now) {
  static bool rawDown = false, down = false, fired = false;
  static unsigned long rawSince = 0, downSince = 0;

  bool r = digitalRead(MOTOR_BTN_PIN) == LOW;
  if (r != rawDown) { rawDown = r; rawSince = now; }
  if (now - rawSince < BTN_DEBOUNCE_MS) return;   // still bouncing

  if (rawDown != down) {
    down = rawDown;
    if (down) { downSince = now; fired = false; Serial.println(F("[BTN ] Held… (3 s)")); }
    else if (!fired) Serial.println(F("[BTN ] Released before 3 s — ignored"));
  }
  if (down && !fired && now - downSince >= BTN_HOLD_MS) {
    fired = true;
    buttonAction();
  }
}
