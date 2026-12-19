// ═══════════════════════════════════════════════════════════════════
//  Aqua Drops LoRa packet protocol  (hub ⇄ tank node)
//
//  ⚠ The original v2.0 hub/node source was not found on this machine, so this
//    layout is written down here as the reference. The node firmware MUST use
//    exactly this layout: firmware/node/node_firmware/lora_protocol.h is a copy
//    of this file — keep the two identical.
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
//     [11]=flags  bit0 = inlet wet, bit1 = inlet2 (unused, 0), bit2 = float fault,
//                 bit3 = float mask valid, bits4..7 = which floats are wet
//                 (bit4 = float 1 bottom … bit7 = float 4 top). Mask added in node fw 1.2.0 /
//                 hub fw 2.5.0: with a float fault the hub still stops at "full" when a float
//                 at or above the full level is wet. Older hubs ignore bits 3..7.
//     [12]=xor                                                     (13 bytes)
//  PKT_DATA_ACK   hub → node  (reply to every DATA from the paired node)
//     [0]=0x05 [1..4]=nodeId [5..8]=hubId [9]=seq (echo)
//     [10]=flags  bit0 = motor running (battery node then reports faster)
//     [11]=xor                                                     (12 bytes)
//     Added in hub fw 2.3.0. A node that hears no ACK just retries / carries on.
// ═══════════════════════════════════════════════════════════════════
#pragma once
#include <stdint.h>

#define PKT_DISCOVERY  0x01
#define PKT_PAIR_CMD   0x02
#define PKT_PAIR_ACK   0x03
#define PKT_DATA       0x04
#define PKT_DATA_ACK   0x05

#define PKT_LEN_DISCOVERY 7
#define PKT_LEN_PAIR_CMD  11
#define PKT_LEN_PAIR_ACK  10
#define PKT_LEN_DATA      13
#define PKT_LEN_DATA_ACK  12

#define DATA_FLAG_INLET1  0x01
#define DATA_FLAG_INLET2  0x02
#define DATA_FLAG_FAULT   0x04
#define DATA_FLAG_MASK_VALID 0x08
#define DATA_FLOAT_SHIFT  4        // flags >> 4 = wet-float mask (4 bits)
#define ACK_FLAG_MOTOR_ON 0x01

static inline uint8_t pktXor(const uint8_t* b, int n) {
  uint8_t x = 0; for (int i = 0; i < n; i++) x ^= b[i]; return x;
}
static inline void pktPut32(uint8_t* b, uint32_t v) {
  b[0] = v; b[1] = v >> 8; b[2] = v >> 16; b[3] = v >> 24;
}
static inline uint32_t pktGet32(const uint8_t* b) {
  return (uint32_t)b[0] | ((uint32_t)b[1] << 8) | ((uint32_t)b[2] << 16) | ((uint32_t)b[3] << 24);
}
