// ═══════════════════════════════════════════════════════════════════
//  Aqua Drops LoRa packet protocol  (hub ⇄ tank node)
//
//  ⚠ The original v2.0 hub/node source was not found on this machine, so this
//    layout is written down here as the reference. The node firmware MUST use
//    exactly this layout (copy this file into the node sketch).
//
//  Radio: 866 MHz, SF7, BW 125 kHz, CR 4/5, sync word 0xA5, CRC on.
//  All multi-byte values little-endian. Last byte = XOR of all previous bytes.
//
//  nodeId : 32-bit, the node's unique ID (low 4 bytes of its ESP32 MAC/chip ID)
//  hubId  : 32-bit, low 4 bytes of the hub's MAC (so two hubs never mix nodes)
//
//  PKT_DISCOVERY  node → hub  (unpaired node, every ~3 s)
//     [0]=0x01 [1..4]=nodeId [5]=fwVersion [6]=xor                 (7 bytes)
//  PKT_PAIR_CMD   hub → node  (after the owner picks the node in the app)
//     [0]=0x02 [1..4]=nodeId [5..8]=hubId [9]=nodeAddr [10]=xor    (11 bytes)
//  PKT_PAIR_ACK   node → hub  (node stored hubId; stops discovery)
//     [0]=0x03 [1..4]=nodeId [5..8]=hubId [9]=xor                  (10 bytes)
//  PKT_DATA       node → hub  (paired node, every ~10 s and on any change)
//     [0]=0x04 [1..4]=nodeId [5..8]=hubId [9]=seq
//     [10]=level 0..4 (number of float switches that are wet, bottom up)
//     [11]=flags  bit0 = inlet1 wet, bit1 = inlet2 wet, bit2 = float fault
//     [12]=xor                                                     (13 bytes)
// ═══════════════════════════════════════════════════════════════════
#pragma once
#include <stdint.h>

#define PKT_DISCOVERY  0x01
#define PKT_PAIR_CMD   0x02
#define PKT_PAIR_ACK   0x03
#define PKT_DATA       0x04

#define PKT_LEN_DISCOVERY 7
#define PKT_LEN_PAIR_CMD  11
#define PKT_LEN_PAIR_ACK  10
#define PKT_LEN_DATA      13

#define DATA_FLAG_INLET1  0x01
#define DATA_FLAG_INLET2  0x02
#define DATA_FLAG_FAULT   0x04

static inline uint8_t pktXor(const uint8_t* b, int n) {
  uint8_t x = 0; for (int i = 0; i < n; i++) x ^= b[i]; return x;
}
static inline void pktPut32(uint8_t* b, uint32_t v) {
  b[0] = v; b[1] = v >> 8; b[2] = v >> 16; b[3] = v >> 24;
}
static inline uint32_t pktGet32(const uint8_t* b) {
  return (uint32_t)b[0] | ((uint32_t)b[1] << 8) | ((uint32_t)b[2] << 16) | ((uint32_t)b[3] << 24);
}
