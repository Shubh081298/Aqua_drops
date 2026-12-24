// ═══════════════════════════════════════════════════════════════════
//  LORA LINK — tank node packets, discovery scan, pairing
//  Packet layout: lora_protocol.h. Only the control task touches SPI/LoRa.
// ═══════════════════════════════════════════════════════════════════

static bool g_loraOk = false;

void loraBegin() {
  SPI.begin(LORA_SCK, LORA_MISO, LORA_MOSI, LORA_NSS);
  LoRa.setPins(LORA_NSS, LORA_RST, LORA_DIO0);
  if (!LoRa.begin(LORA_FREQ_HZ)) {
    Serial.println(F("[LoRa] ✗ SX1276 not found — check wiring (level stays unknown)"));
    return;
  }
  LoRa.setSpreadingFactor(LORA_SF);
  LoRa.setSignalBandwidth(LORA_BW_HZ);
  LoRa.setCodingRate4(5);
  LoRa.setSyncWord(LORA_SYNC_WORD);
  LoRa.setTxPower(LORA_TX_POWER_DBM);
  LoRa.enableCrc();
  loraLongRxWindow();
  g_loraOk = true;
  Serial.println(F("[LoRa] ✓ 866 MHz SF7 BW125k sync 0xA5"));
}

// The LoRa library listens in "RX single" mode: each window ends after RegSymbTimeout
// symbols (default 100 ≈ 0.1 s at SF7/125k) and restarts only at the next parsePacket().
// The control task measures current for ~0.1 s every 0.5 s, so short windows left gaps where
// node packets were missed. Set the longest window (1023 symbols ≈ 1 s). Not exposed by the
// library → direct register access (only the control task uses this SPI bus).
static uint8_t loraReg(uint8_t reg, int val = -1) {
  SPI.beginTransaction(SPISettings(8000000, MSBFIRST, SPI_MODE0));
  digitalWrite(LORA_NSS, LOW);
  SPI.transfer(val < 0 ? (reg & 0x7F) : (reg | 0x80));
  uint8_t r = SPI.transfer(val < 0 ? 0x00 : (uint8_t)val);
  digitalWrite(LORA_NSS, HIGH);
  SPI.endTransaction();
  return r;
}
static void loraLongRxWindow() {
  uint8_t mc2 = loraReg(0x1E);                     // RegModemConfig2: bits1..0 = SymbTimeout(9:8)
  loraReg(0x1E, (mc2 & 0xFC) | 0x03);
  loraReg(0x1F, 0xFF);                             // RegSymbTimeoutLsb
  Serial.printf("[LoRa] RX window %u symbols\n", (unsigned)(((loraReg(0x1E) & 3) << 8) | loraReg(0x1F)));
}

void savePairedNode() {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.putUInt("nodeid", gs.nodeId);
  p.putUChar("nodeaddr", gs.nodeAddr);
  p.end();
}

void loraPoll() {
  if (!g_loraOk) return;
  // Link check (2.6.2) — observe only. The library drops CRC-failed frames without
  // telling us: read RegIrqFlags first (parsePacket clears them right after).
  LOCK(); bool linkOn = g_link.active; UNLOCK();
  if (linkOn) {
    uint8_t irq = loraReg(0x12);                   // RegIrqFlags: 0x40 RxDone, 0x20 PayloadCrcError
    if ((irq & 0x60) == 0x60) { LOCK(); linkTestBad(); UNLOCK(); }
  }
  int sz = LoRa.parsePacket();
  if (sz <= 0) {
    // Noise floor: RSSI while the radio listens (RegOpMode = RX single) and the modem
    // sees nothing (RegModemStat: no signal detected / synced / header). linkTestNoise
    // keeps at most one sample per second.
    if (linkOn && (loraReg(0x01) & 0x07) == 0x06 && (loraReg(0x18) & 0x0B) == 0) {
      int nf = LoRa.rssi();
      LOCK(); linkTestNoise(millis(), nf); UNLOCK();
    }
    return;
  }
  uint8_t b[32]; int n = 0;
  while (LoRa.available() && n < (int)sizeof(b)) b[n++] = LoRa.read();
  while (LoRa.available()) LoRa.read();
  int rssi = LoRa.packetRssi();
  float snr = LoRa.packetSnr();
  long ferr = LoRa.packetFrequencyError();                // Hz
  if (n < 2 || pktXor(b, n - 1) != b[n - 1]) {            // bad checksum
    if (linkOn) { LOCK(); linkTestBad(); UNLOCK(); }
    return;
  }

  uint8_t  type = b[0];
  uint32_t id   = pktGet32(b + 1);
  unsigned long now = millis();

  uint8_t ack[PKT_LEN_DATA_ACK]; bool sendAck = false;
  LOCK();
  if (type == PKT_DISCOVERY && n == PKT_LEN_DISCOVERY) {
    if (now < gs.scanUntil) {
      int k = 0;
      while (k < g_discN && g_disc[k].id != id) k++;
      if (k == g_discN && g_discN < MAX_DISCOVERED) g_discN++;
      if (k < MAX_DISCOVERED) {
        g_disc[k] = { id, rssi, b[5], true };
        Serial.printf("[LoRa] Found node %s  RSSI %d\n", nodeHex(id).c_str(), rssi);
      }
    }

  } else if (type == PKT_PAIR_ACK && n == PKT_LEN_PAIR_ACK) {
    if (gs.pairState == 1 && id == gs.pairNodeId && pktGet32(b + 5) == g_hubId) {
      gs.nodePaired  = true;
      gs.nodeId      = id;
      gs.nodeAddr    = 1;
      gs.haveNodePkt = false;
      gs.pairState   = 2;
      savePairedNode();
      resetHighestFloat();                         // control.ino: count floats again for this node
      gs.statusDirty = true;
      Serial.printf("[LoRa] ✓ Paired with node %s\n", nodeHex(id).c_str());
    }

  } else if (type == PKT_DATA && n == PKT_LEN_DATA) {
    if (gs.nodePaired && id == gs.nodeId && pktGet32(b + 5) == g_hubId) {
      applyNodeData(b[10], b[11], now);           // control.ino
      gs.loraFlashAt = now | 1;                    // LoRa LED: 50 ms flash (uiTick). Good frames only
      if (rssi != gs.nodeRssi) gs.nodeRssi = rssi;
      gs.nodeSnr = snr;
      if (g_link.active && id == g_link.nodeId) linkTestPacket(now, rssi, snr, ferr / 1000.0f, true);
      ack[0] = PKT_DATA_ACK;
      pktPut32(ack + 1, id);
      pktPut32(ack + 5, g_hubId);
      ack[9]  = b[9];                                // echo seq
      ack[10] = motorOn() ? ACK_FLAG_MOTOR_ON : 0;
      ack[11] = pktXor(ack, 11);
      sendAck = true;
    }
  } else if (type == PKT_PAIR_CMD || type == PKT_DATA_ACK) {
    // another hub talking to its node — ignore
  }
  UNLOCK();
  if (sendAck) { LoRa.beginPacket(); LoRa.write(ack, sizeof(ack)); LoRa.endPacket(); }   // ~40 ms airtime
}

// Pairing retries (requested by the pair_node command).
void loraService() {
  if (!g_loraOk) {
    LOCK(); if (gs.pairState == 1) gs.pairState = 3; UNLOCK();
    return;
  }
  LOCK();
  unsigned long now = millis();
  if (gs.pairState == 1 && now >= gs.pairNextMs) {
    if (gs.pairTries >= PAIR_TRIES) {
      gs.pairState = 3;
      Serial.println(F("[LoRa] ✗ Node did not answer the pair command"));
    } else {
      uint8_t b[PKT_LEN_PAIR_CMD];
      b[0] = PKT_PAIR_CMD;
      pktPut32(b + 1, gs.pairNodeId);
      pktPut32(b + 5, g_hubId);
      b[9] = 1;                                    // node address
      b[10] = pktXor(b, 10);
      LoRa.beginPacket(); LoRa.write(b, sizeof(b)); LoRa.endPacket();
      gs.pairTries++;
      gs.pairNextMs = now + PAIR_RETRY_MS;
      Serial.printf("[LoRa] → PAIR_CMD %s (try %d)\n", nodeHex(gs.pairNodeId).c_str(), gs.pairTries);
    }
  }
  UNLOCK();
}

String nodeHex(uint32_t id) {
  char s[9]; snprintf(s, sizeof(s), "%08X", (unsigned)id);
  return String(s);
}
