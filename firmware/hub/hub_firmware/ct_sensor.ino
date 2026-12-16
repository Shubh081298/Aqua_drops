// ═══════════════════════════════════════════════════════════════════
//  CURRENT SENSING — true RMS on 1 (CT1) or 3 (CT1..CT3) SCT-013-030
//  100 ms window (5 cycles @ 50 Hz), 2.5 kHz per channel, DC offset
//  removed per window (mean of the window), deadband 0.15 A.
//  amps = RMS volts × 30 A/V × cal[i]   (cal set with Serial "CAL <n> <amps>")
// ═══════════════════════════════════════════════════════════════════

static const int CT_PINS[3] = { CT1_PIN, CT2_PIN, CT3_PIN };
#define CT_MAX_SAMPLES ((CT_WINDOW_MS * 1000UL) / CT_SAMPLE_US + 4)
static uint16_t ctBuf[3][CT_MAX_SAMPLES];
static float    ctRaw[3] = {0, 0, 0};        // last uncalibrated amps (for CAL)

void ctBegin() {
  analogReadResolution(12);
  for (int i = 0; i < 3; i++) {
    pinMode(CT_PINS[i], INPUT);
    analogSetPinAttenuation(CT_PINS[i], ADC_11db);
  }
}

// Fills out[0..2] with calibrated amps (no deadband). Unused phases = 0.
void ctMeasure(float out[3]) {
  int n = (gcfg.motorPhases == 3) ? 3 : 1;
  int cnt = 0;
  unsigned long start = micros(), next = start;
  while (micros() - start < CT_WINDOW_MS * 1000UL && cnt < (int)CT_MAX_SAMPLES) {
    while ((long)(micros() - next) < 0) { }      // wait for the sample slot
    next += CT_SAMPLE_US;
    for (int i = 0; i < n; i++) ctBuf[i][cnt] = analogReadMilliVolts(CT_PINS[i]);
    cnt++;
  }
  for (int i = 0; i < 3; i++) {
    if (i >= n || cnt < 10) { out[i] = 0; ctRaw[i] = 0; continue; }
    double mean = 0;
    for (int k = 0; k < cnt; k++) mean += ctBuf[i][k];
    mean /= cnt;                                 // DC bias (~1650 mV), tracked every window
    double sq = 0;
    for (int k = 0; k < cnt; k++) { double d = ctBuf[i][k] - mean; sq += d * d; }
    float vrms = sqrt(sq / cnt) / 1000.0;        // volts RMS
    ctRaw[i] = vrms * CT_AMPS_PER_VOLT;
    out[i]   = ctRaw[i] * gs.cal[i];
  }
}

// Apply a measurement (or the SIM values) to gs. Caller holds g_mx.
void ctApply(const float meas[3]) {
  int n = (gcfg.motorPhases == 3) ? 3 : 1;
  for (int i = 0; i < 3; i++) {
    float a;
    if (gs.simAmpsMode == 1)      a = (gs.relayOn && millis() - gs.relayOnAt > 2000UL) ? 2.4f : 0.0f;
    else if (gs.simAmpsMode == 2) a = gs.simA[i];
    else                          a = meas[i];
    if (i >= n || a < CT_DEADBAND_A) a = 0;
    gs.ct[i] = a;
  }
  gs.ampsMax = max(gs.ct[0], max(gs.ct[1], gs.ct[2]));
}

// CAL <n> <realAmps>: with the motor running and a clamp meter reading realAmps.
String ctCalibrate(int idx, float realAmps) {
  if (idx < 1 || idx > 3) return "CT number must be 1, 2 or 3";
  float raw = ctRaw[idx - 1];
  if (raw < 0.2f) return "CT" + String(idx) + " reads ~0 A — run the motor first";
  gs.cal[idx - 1] = realAmps / raw;
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.putFloat(("cal" + String(idx)).c_str(), gs.cal[idx - 1]);
  p.end();
  return "";
}
