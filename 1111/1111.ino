// === CHRONO BREAKER v6.1 // MakerUNO Firmware + 蠟筆小新搞笑BGM (溫泉主題) ===
// Pin 2: Button (INPUT_PULLUP) | Pin 8: Piezo Buzzer | D13..D3: 10 LEDs (Left->Right)
// Baud: 115200 | Key: C Major | Tempo: 92 BPM -> 156 BPM (PROGMEM Non-Blocking Engine)

#include <avr/pgmspace.h>

const int BTN_PIN = 2;
const int BUZZER_PIN = 8;
const int LED_COUNT = 10;
const int ledPins[LED_COUNT] = {13, 12, 11, 10, 9, 7, 6, 5, 4, 3};

// === 音高定義 (Hz) ===
#define N_R    0
#define N_G3   196
#define N_A3   220
#define N_A3S  233
#define N_B3   247
#define N_F4S  370
#define N_G4   392
#define N_G4S  415
#define N_A4   440
#define N_B4   494
#define N_C5   523
#define N_D5   587
#define N_D5S  622
#define N_E5   659
#define N_F5   698
#define N_F5S  740
#define N_G5   784

struct Note { uint16_t freq; uint16_t dur; };

// 完整對應鋼琴譜 M1 ~ M25：前半段 ♩=92 (4分=652, 附點8分=489, 8分=326, 16分=163)
//                         後半段 ♩=156 (4分=385, 附點8分=288, 8分=192, 16分=96)
const Note WIN_SONG[] PROGMEM = {
  // --- ♩ = 92 ---
  // M1: G4. A4 | C5. E5 | G4 (rest)
  {N_G4, 489}, {N_A4, 163}, {N_C5, 489}, {N_E5, 163}, {N_G4, 652}, {N_R, 652},
  // M2: A4. C5 | D5. F#5 | A4 (rest)
  {N_A4, 489}, {N_C5, 163}, {N_D5, 489}, {N_F5S, 163}, {N_A4, 652}, {N_R, 652},
  // M3~M4: (rest) G5 | F5 G5 | F5 D5 | F5 E5— + 低音延長階梯 G-A-A#-B
  {N_R, 326}, {N_G5, 326}, {N_F5, 326}, {N_G5, 326}, {N_F5, 326}, {N_D5, 326}, {N_F5, 326},
  {N_E5, 652}, {N_G3, 326}, {N_A3, 760}, {N_A3S, 760}, {N_B3, 760},

  // M5 ~ M8
  {N_G4, 489}, {N_A4, 163}, {N_C5, 489}, {N_E5, 163}, {N_G4, 652}, {N_R, 652},
  {N_A4, 489}, {N_C5, 163}, {N_D5, 489}, {N_F5S, 163}, {N_A4, 652}, {N_R, 652},
  {N_R, 326}, {N_G5, 326}, {N_F5, 326}, {N_G5, 326}, {N_F5, 326}, {N_D5, 326}, {N_F5, 326},
  {N_E5, 978}, {N_R, 1200},

  // M9 ~ M12
  {N_G4, 489}, {N_A4, 163}, {N_C5, 489}, {N_E5, 163}, {N_G4, 652}, {N_R, 652},
  {N_A4, 489}, {N_C5, 163}, {N_D5, 489}, {N_F5S, 163}, {N_A4, 652}, {N_R, 652},
  {N_R, 326}, {N_G5, 326}, {N_F5, 326}, {N_G5, 326}, {N_F5, 326}, {N_D5, 326}, {N_F5, 326},
  {N_E5, 978}, {N_R, 1200},

  // M13 ~ M16 過門橋段 + 休止頓點
  {N_E5, 326}, {N_D5S, 326}, {N_G4S, 489}, {N_E5, 163}, {N_D5, 1100}, {N_R, 200},
  {N_G4, 163}, {N_F4S, 489}, {N_R, 1100}, {N_G4, 489}, {N_B4, 163},
  {N_E5, 326}, {N_D5S, 326}, {N_C5, 652}, {N_C5, 652}, {N_G3, 350}, {N_R, 950},

  // --- ♩ = 156 加速高潮段 ---
  // M17 ~ M20
  {N_G4, 288}, {N_A4, 96}, {N_C5, 288}, {N_E5, 96}, {N_G4, 385}, {N_R, 385},
  {N_A4, 288}, {N_C5, 96}, {N_D5, 288}, {N_F5S, 96}, {N_A4, 385}, {N_R, 385},
  {N_R, 192}, {N_G5, 192}, {N_F5, 192}, {N_G5, 192}, {N_F5, 192}, {N_D5, 192}, {N_F5, 192},
  {N_E5, 385}, {N_G3, 192}, {N_A3, 385}, {N_A3S, 385}, {N_B3, 385},

  // M21 ~ M25 終曲收尾
  {N_G4, 288}, {N_A4, 96}, {N_C5, 288}, {N_E5, 96}, {N_G4, 385}, {N_R, 385},
  {N_A4, 288}, {N_C5, 96}, {N_D5, 288}, {N_F5S, 96}, {N_A4, 385}, {N_R, 385},
  {N_R, 192}, {N_G5, 192}, {N_F5, 192}, {N_G5, 192}, {N_F5, 192}, {N_D5, 192}, {N_F5, 192},
  {N_E5, 577}, {N_R, 577}, {N_G5, 192}, {N_F5S, 192}, {N_G5, 192},
  {N_E5, 288}, {N_C5, 96}, {N_D5, 288}, {N_B4, 96}, {N_C5, 520}
};
const int WIN_SONG_LEN = sizeof(WIN_SONG) / sizeof(WIN_SONG[0]);

// === 硬體狀態變數 ===
bool pcLinked = false;
bool hwBuzzerOn = true;
unsigned int currentLedMask = 0;

int btnState = HIGH;
unsigned long lastBtnEdgeMs = 0;

int activeBuzFreq = 0;
unsigned long buzEndMs = 0;

bool songPlaying = false;
int songIdx = 0;
unsigned long nextNoteMs = 0;

long cachedVccMv = 5000;
unsigned long lastVccMs = 0;
unsigned long lastHbMs = 0;

char rxBuf[48];
int rxLen = 0;

extern int __heap_start, *__brkval;
int getFreeRam() {
  int v;
  return (int)&v - (__brkval == 0 ? (int)&__heap_start : (int)__brkval);
}

long readVccMv() {
  ADMUX = _BV(REFS0) | _BV(MUX3) | _BV(MUX2) | _BV(MUX1);
  delay(2);
  ADCSRA |= _BV(ADSC);
  while (bit_is_set(ADCSRA, ADSC));
  uint8_t low  = ADCL;
  uint8_t high = ADCH;
  long result = (high << 8) | low;
  return (result == 0) ? 5000 : (1125300L / result);
}

void setLedMask(unsigned int mask) {
  currentLedMask = mask & 0x3FF;
  for (int i = 0; i < LED_COUNT; i++) {
    digitalWrite(ledPins[i], ((currentLedMask >> i) & 1) ? HIGH : LOW);
  }
}

void playTone(int freq, unsigned long dur) {
  if (hwBuzzerOn && freq > 0) {
    tone(BUZZER_PIN, freq, dur);
    activeBuzFreq = freq;
    buzEndMs = millis() + dur;
  } else {
    noTone(BUZZER_PIN);
    activeBuzFreq = 0;
  }
}

void sendHeartbeat() {
  Serial.print(F("$H,"));
  Serial.print(btnState == LOW ? 1 : 0);
  Serial.print(',');
  Serial.print(cachedVccMv);
  Serial.print(',');
  Serial.print(getFreeRam());
  Serial.print(',');
  Serial.print(currentLedMask, HEX);
  Serial.print(',');
  Serial.print(activeBuzFreq);
  Serial.print(',');
  Serial.println(songPlaying ? 1 : 0);
}

void handleCommand(char* cmd) {
  if (cmd[0] == '\0') return;
  pcLinked = true;

  if (cmd[0] == 'P') {
    sendHeartbeat();
  } else if (cmd[0] == 'L' && cmd[1] == ',') {
    if (!songPlaying) {
      unsigned int m = (unsigned int)strtol(cmd + 2, NULL, 16);
      setLedMask(m);
    }
  } else if (cmd[0] == 'N' && cmd[1] == ',') {
    if (!songPlaying) {
      char* comma = strchr(cmd + 2, ',');
      if (comma != NULL) {
        *comma = '\0';
        int freq = atoi(cmd + 2);
        unsigned long dur = (unsigned long)atol(comma + 1);
        playTone(freq, dur);
      }
    }
  } else if (cmd[0] == 'S') {
    songPlaying = true;
    songIdx = 0;
    nextNoteMs = millis() + 80;
    noTone(BUZZER_PIN);
    activeBuzFreq = 0;
  } else if (cmd[0] == 'X') {
    songPlaying = false;
    noTone(BUZZER_PIN);
    activeBuzFreq = 0;
    setLedMask(0);
  } else if (cmd[0] == 'B' && cmd[1] == ',') {
    hwBuzzerOn = (cmd[2] == '1');
    if (!hwBuzzerOn) {
      noTone(BUZZER_PIN);
      activeBuzFreq = 0;
    } else {
      playTone(1047, 65);
    }
  }
}

void setup() {
  Serial.begin(115200);
  pinMode(BTN_PIN, INPUT_PULLUP);
  pinMode(BUZZER_PIN, OUTPUT);
  for (int i = 0; i < LED_COUNT; i++) {
    pinMode(ledPins[i], OUTPUT);
    digitalWrite(ledPins[i], LOW);
  }
  cachedVccMv = readVccMv();

  for (int i = 0; i < LED_COUNT; i++) {
    setLedMask(1U << i);
    delay(25);
  }
  setLedMask(0);
  playTone(880, 70);
  sendHeartbeat();
}

void loop() {
  unsigned long now = millis();

  while (Serial.available() > 0) {
    char c = (char)Serial.read();
    if (c == '\n' || c == '\r') {
      if (rxLen > 0) {
        rxBuf[rxLen] = '\0';
        handleCommand(rxBuf);
        rxLen = 0;
      }
    } else if (rxLen < (int)sizeof(rxBuf) - 1) {
      rxBuf[rxLen++] = c;
    }
  }

  int raw = digitalRead(BTN_PIN);
  if (btnState == HIGH && raw == LOW && (now - lastBtnEdgeMs >= 25)) {
    btnState = LOW;
    lastBtnEdgeMs = now;
    Serial.println(F("$B,1"));
    if (!pcLinked) {
      setLedMask(0x3FF);
      playTone(988, 70);
    }
  } else if (btnState == LOW && raw == HIGH && (now - lastBtnEdgeMs >= 20)) {
    btnState = HIGH;
    lastBtnEdgeMs = now;
    Serial.println(F("$B,0"));
    if (!pcLinked) {
      setLedMask(0);
    }
  }

  if (activeBuzFreq > 0 && now >= buzEndMs) {
    activeBuzFreq = 0;
  }

  // 非阻斷《蠟筆小新搞笑BGM》演奏 + LED 頻譜跳動 (支援精準休止符與俏皮斷奏)
  if (songPlaying && now >= nextNoteMs) {
    if (songIdx >= WIN_SONG_LEN) {
      songPlaying = false;
      noTone(BUZZER_PIN);
      activeBuzFreq = 0;
      setLedMask(0x155);
    } else {
      uint16_t f = pgm_read_word(&WIN_SONG[songIdx].freq);
      uint16_t d = pgm_read_word(&WIN_SONG[songIdx].dur);
      if (f > 0) {
        // 80% 斷奏比例，完美還原蠟筆小新 BGM 的跳音節奏感
        playTone(f, (unsigned long)(d * 0.80));
        int bars = map(constrain(f, 196, 784), 196, 784, 1, LED_COUNT);
        unsigned int m = (bars >= LED_COUNT) ? 0x3FF : ((1U << bars) - 1U);
        setLedMask(m);
      } else {
        noTone(BUZZER_PIN);
        activeBuzFreq = 0;
        setLedMask(0);
      }
      nextNoteMs = now + d;
      songIdx++;
    }
  }

  if (!pcLinked && btnState == HIGH) {
    int p = (now / 140) % LED_COUNT;
    setLedMask(1U << p);
  }

  if (now - lastVccMs >= 1000) {
    lastVccMs = now;
    cachedVccMv = readVccMv();
  }

  if (now - lastHbMs >= 75) {
    lastHbMs = now;
    sendHeartbeat();
  }
}
// === END OF ARDUINO CODE ===
