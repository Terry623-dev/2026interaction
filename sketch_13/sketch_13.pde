import processing.serial.*;
import javax.sound.sampled.*;

// =========================================================================
//  CHRONO BREAKER v6.1 // STUDIO-GRADE BOMB DEFUSAL + BULLETPROOF IO
//  6 Clickable Stages | 4 Difficulties | Auto-Scaling UI | Single-Thread UART
// =========================================================================

// === 虛擬畫布 1280x720 與自適應縮放 ===
final float VW = 1280.0;
final float VH = 720.0;
float uiScale = 1.0, uiOffX = 0, uiOffY = 0;
float vx = 0, vy = 0;
boolean anyBtnHover = false;

// === 序列埠與硬體狀態 (單執行緒同步讀寫，徹底杜絕 CH340 互搶) ===
Serial myPort;
String[] availablePorts = new String[0];
int selectedPortIdx = -1;
String activePortName = "NONE";
boolean portOpen = false;
boolean hwAlive = false;
boolean legacyFirmwareDetected = false;
int portReadyAtMs = 0;
int lastHwPacketMs = 0;
int lastPingMs = 0;
int lastLedSentMask = -1;
int lastLedSentMs = 0;
boolean lastSentIdle = false;

boolean hwSongPlaying = false;
int hwBtnDown = 0;
int prevHwBtnDown = 0;
int hwVccMv = 5000;
int hwFreeRam = 1580;
int hwLedMask = 0;
int hwBuzFreq = 0;
int rxPulse = 0, txPulse = 0;
int totalRxPackets = 0;
String lastRawPacket = "(等待 MakerUNO 回應...)";
StringBuilder serialLineBuf = new StringBuilder();

// === 字體 ===
PFont monoFont, cjkFont, cjkBold;

// === 畫面狀態機 ===
final int SCR_TITLE    = 0;
final int SCR_SELECT   = 1;
final int SCR_SETTINGS = 2;
final int SCR_RECORDS  = 3;
final int SCR_PLAY     = 4;
int currentScreen = SCR_TITLE;
float screenFade = 0;
int lastScreenSwitchMs = 0;

// === 遊戲進行階段 ===
final int PHASE_READY  = 0;
final int PHASE_ACTIVE = 1;
final int PHASE_WIN    = 2;
final int PHASE_LOSE   = 3;
int playPhase = PHASE_READY;
boolean paused = false;
int phaseEnterMs = 0;

// === 4 種難度 ===
final String[] DIFF_NAMES = {"簡單 EASY", "標準 NORMAL", "困難 HARD", "地獄 INSANE"};
final color[]  DIFF_COLS  = {0xFF00EB91, 0xFF00D7FF, 0xFFFFC832, 0xFFFF324E};
final float[]  DIFF_TIME_MULT  = {1.35, 1.00, 0.85, 0.72};
final float[]  DIFF_SPEED_MULT = {0.75, 1.00, 1.25, 1.52};
final int[]    DIFF_PENALTY_MS = {2000, 3000, 4000, 5000};
int currentDiff = 1;

// === 6 大獨立關卡 ===
final String[] STG_TITLES = {
  "01 // 相位校準", "02 // 電容超載", "03 // 壓力閥門",
  "04 // 聲納共振", "05 // 防火牆連破", "06 // 零時核心 BOSS"
};
final String[] STG_TAGS = {
  "單擊鎖定", "極速連按", "長按放開", "雙向節拍", "瞬移加速", "三階大魔王"
};
final String[] STG_DESCS = {
  "電漿掃描光點來回移動，進入綠色區域瞬間按下觸發鈕完成校準。",
  "瘋狂連按觸發鈕將高壓電容灌滿 100%，中途停手能量會迅速倒退。",
  "按住不放讓壓力攀升，進入綠色視窗瞬間放開！過頭會爆壓扣秒。",
  "雙向光束從兩端往正中央匯聚，在中心點碰撞的瞬間精準按下同步。",
  "每次命中後目標綠區立刻瞬移、掃描反轉並加速，考驗極限反應。",
  "終極魔王炸彈！限時內連闖「聲納共振 → 壓力閥門 → 極速剪線」。"
};
final int[]   STG_BASE_TIME = {25000, 18000, 28000, 28000, 30000, 48000};
final color[] STG_COLS      = {0xFF00DCFF, 0xFF38B6FF, 0xFFB580FF, 0xFF00EB91, 0xFFFFA528, 0xFFFF324E};
int currentStage = 1;

// === 實戰關卡動態變數 ===
float timeLeftMs = 25000, maxTimeMs = 25000;
int lastFrameMs = 0, lastCountdownTickMs = 0;
int runMisses = 0, runHits = 0;
int stageGoal = 3, stageProgress = 0;

float scanPos = 0.0, scanSpeed = 7.5;
int scanDir = 1, targetStart = 3, targetEnd = 5;
float surgeEnergy = 0.0, holdVal = 0.0, lastHoldBeepStep = 0;
boolean holdActive = false;
float sonarPos = 0.0, sonarSpeed = 2.6;
int bossPhase = 0;

// 統一輸入狀態 (MakerUNO Pin 2 + 鍵盤 + 滑鼠)
boolean kbHeld = false;
boolean mouseTriggerHeld = false;
boolean anyActionHeld = false;
int hwTestFlashMs = 0;

// === 系統設定 ===
float masterVolume = 0.72;
boolean pcSfxEnabled = true;
boolean hwBuzzerEnabled = true;
boolean fxShakeEnabled = true;
boolean songOnEveryStage = true;
boolean draggingVol = false;
float volX = 180, volY = 158, volW = 740, volH = 16;

// === 戰績與成就 ===
int[] stageStars = new int[6];
int[] stageBestMs = {-1,-1,-1,-1,-1,-1};
String[] stageBestRank = {"-","-","-","-","-","-"};
int totalClears = 0, totalAttempts = 0, totalHits = 0, totalMisses = 0;
int lastEarnedStars = 0;
String lastRank = "A";
boolean[] achUnlocked = new boolean[6];
final String[] ACH_TITLES = {
  "初次拆彈 (FIRST DEFUSE)", "完美無傷 (ZERO FAULT)", "閥門大師 (PRESSURE MASTER)",
  "節拍之神 (SONAR SYNC)",   "魔王終結者 (BOSS SLAYER)", "地獄傳奇 (INSANE LEGEND)"
};
final String[] ACH_DESCS = {
  "成功拆除任意一座炸彈關卡", "在零失誤狀態下完成任意關卡", "零失誤通關 STAGE 03 壓力閥門",
  "零失誤通關 STAGE 04 聲納共振", "成功擊破 STAGE 06 零時核心 BOSS", "在地獄 (INSANE) 難度下通關任意關卡"
};

// === NOVA 戰術支援官 ===
int charMood = 0, moodHoldUntil = 0;
boolean warned10s = false, warned6s = false;
float operatorBpm = 74, blinkAmt = 0, sweatY = 0;
int lastBlinkMs = 0;
String novaLine = "";
float novaChars = 0;

// === 6 通道邏輯分析儀 ===
final int LA_LEN = 140;
int[][] laBuf = new int[6][LA_LEN];
int laHead = 0, laDiv = 0;
final String[] LA_LABELS = {"D2_BTN", "D8_BUZ", "LED_L", "LED_CL", "LED_CR", "LED_R"};

// === 3D 核心與特效 ===
PVector[] icoVerts = new PVector[12];
ArrayList<int[]> icoEdges = new ArrayList<int[]>();
float rotX = 0.3, rotY = 0.5, rotZ = 0.0, corePulse = 0;
float shakeMag = 0, redFlash = 0, greenFlash = 0, glitchTimer = 0;
float penaltyAlpha = 0, penaltyY = 0, buzzerWave = 0;
String penaltyText = "-3.0s";
float[] ledGlow = new float[10];
final String[] PIN_LABELS = {"13", "12", "11", "10", "9", "7", "6", "5", "4", "3"};
ArrayList<Particle> particles = new ArrayList<Particle>();
ArrayList<Shockwave> shockwaves = new ArrayList<Shockwave>();
SoundEngine sfx;

// === 全部 UI 按鈕 ===
UIButton bTitlePlay, bTitleQuick, bTitleSettings, bTitleRecords;
UIButton[] bDiff = new UIButton[4];
UIButton[] bStage = new UIButton[6];
UIButton bBack;
UIButton bSetTest, bSetSfx, bSetHwBuz, bSetFx, bSetSong, bSetPort, bSetReconn;
UIButton bRecReset;
UIButton bPlayPause, bPlayRetry, bPlaySelect, bPlayTrigger;
UIButton bPauseResume, bPauseRetry, bPauseSettings, bPauseSelect, bPauseTitle;
UIButton bResNext, bResRetry, bResSelect, bResTitle;
String lastHoverId = "";

final boolean[][] SEG_MAP = {
  {true,  true,  true,  true,  true,  true,  false},
  {false, true,  true,  false, false, false, false},
  {true,  true,  false, true,  true,  false, true },
  {true,  true,  true,  true,  false, false, true },
  {false, true,  true,  false, false, true,  true },
  {true,  false, true,  true,  false, true,  true },
  {true,  false, true,  true,  true,  true,  true },
  {true,  true,  true,  false, false, false, false},
  {true,  true,  true,  true,  true,  true,  true },
  {true,  true,  true,  true,  false, true,  true }
};

void setup() {
  size(1152, 648); // 完美相容 1080p 筆電 125%/150% 縮放，絕不超出工作列
  surface.setResizable(true);
  frameRate(60);

  monoFont = createFont("Monospaced", 24, true);
  cjkFont  = createFont("Microsoft JhengHei", 16, true);
  cjkBold  = createFont("Microsoft JhengHei Bold", 24, true);
  textFont(monoFont);
  smooth(4);

  init3DIcosahedron();
  initButtons();
  sfx = new SoundEngine();
  scanAndConnectSerial();

  setNova("歡迎回到拆彈協議指揮中心！點「選擇關卡」即可自由挑選 1～6 關與難度！", 0, 0);
  lastFrameMs = millis();
  lastBlinkMs = millis();
}

void initButtons() {
  // 主選單
  bTitlePlay     = new UIButton("T_PLAY",  88, 278, 400, 66, "▶  選擇關卡與開始", "SELECT STAGE 01 - 06 & DIFFICULTY", color(0, 235, 145));
  bTitleQuick    = new UIButton("T_QUICK", 88, 360, 400, 64, "⚡  快速開局 (第 1 關)", "INSTANT LAUNCH STAGE 01", color(0, 215, 255));
  bTitleSettings = new UIButton("T_SET",   88, 440, 400, 64, "⚙  系統與硬體設定", "VOLUME / COM PORT / PIN 2 TEST", color(255, 200, 50));
  bTitleRecords  = new UIButton("T_REC",   88, 520, 400, 64, "★  戰績與成就勳章", "STARS / BEST TIME / BADGES", color(180, 140, 255));

  // 難度與 6 關
  for (int i = 0; i < 4; i++) {
    bDiff[i] = new UIButton("DIFF_" + i, 48 + i * 301, 96, 281, 44, DIFF_NAMES[i], "", DIFF_COLS[i]);
  }
  for (int i = 0; i < 6; i++) {
    float cx = 48 + (i % 3) * 402;
    float cy = 158 + (i / 3) * 240;
    bStage[i] = new UIButton("STG_" + (i + 1), cx, cy, 380, 222, STG_TITLES[i], STG_TAGS[i], STG_COLS[i]);
  }

  // 共用返回鈕
  bBack = new UIButton("BACK", 48, 648, 170, 44, "← 返回主選單", "", color(0, 215, 255));

  // 設定頁
  bSetTest   = new UIButton("S_TEST",   956, 144, 146, 40, "🔊 測試音效", "", color(0, 235, 145));
  bSetSfx    = new UIButton("S_SFX",    974, 228, 128, 38, "ON", "", color(0, 215, 255));
  bSetHwBuz  = new UIButton("S_HWBUZ",  974, 310, 128, 38, "ON", "", color(255, 200, 50));
  bSetFx     = new UIButton("S_FX",     974, 392, 128, 38, "ON", "", color(255, 80, 105));
  bSetSong   = new UIButton("S_SONG",   926, 474, 176, 38, "每關通關播放", "", color(180, 140, 255));
  bSetPort   = new UIButton("S_PORT",   688, 566, 210, 44, "切換 COM 埠", "", color(0, 215, 255));
  bSetReconn = new UIButton("S_RECONN", 912, 566, 190, 44, "⟳ 重新連線", "", color(0, 235, 145));

  // 戰績頁重置
  bRecReset = new UIButton("R_RESET", 1044, 648, 188, 44, "清除本機戰績", "", color(255, 70, 90));

  // 實戰頁按鈕
  bPlayPause   = new UIButton("P_PAUSE",  906, 17, 106, 32, "⏸ 暫停", "", color(255, 200, 50));
  bPlayRetry   = new UIButton("P_RETRY", 1020, 17, 106, 32, "⟳ 重來", "", color(0, 215, 255));
  bPlaySelect  = new UIButton("P_SEL",   1134, 17, 116, 32, "◈ 選關", "", color(255, 85, 105));
  bPlayTrigger = new UIButton("P_TRIG",  1154, 586, 98, 96, "PUSH", "PIN2/SPC", color(0, 235, 145));

  // 暫停彈窗
  bPauseResume   = new UIButton("PM_RES", 460, 222, 360, 52, "▶  繼續任務 (RESUME)", "", color(0, 235, 145));
  bPauseRetry    = new UIButton("PM_RET", 460, 288, 360, 52, "⟳  重新挑戰本關 (RETRY)", "", color(0, 215, 255));
  bPauseSettings = new UIButton("PM_SET", 460, 354, 360, 52, "⚙  系統與硬體設定", "", color(255, 200, 50));
  bPauseSelect   = new UIButton("PM_SEL", 460, 420, 360, 52, "◈  返回關卡選擇", "", color(180, 140, 255));
  bPauseTitle    = new UIButton("PM_TIT", 460, 486, 360, 52, "⌂  回到主選單", "", color(255, 85, 105));

  // 結算彈窗
  bResNext   = new UIButton("RS_NEXT", 390, 486, 158, 46, "下一關 ▶", "", color(0, 235, 145));
  bResRetry  = new UIButton("RS_RET",  562, 486, 158, 46, "⟳ 再玩一次", "", color(0, 215, 255));
  bResSelect = new UIButton("RS_SEL",  734, 486, 158, 46, "◈ 返回選關", "", color(255, 200, 50));
  bResTitle  = new UIButton("RS_TIT",  562, 544, 158, 36, "⌂ 主選單", "", color(160, 185, 215));
}

// =========================================================================
//  自適應座標換算 (視窗怎麼拉，按鈕座標 100% 精準對齊)
// =========================================================================
void updateViewportScale() {
  uiScale = min(width / VW, height / VH);
  uiOffX = (width  - VW * uiScale) * 0.5;
  uiOffY = (height - VH * uiScale) * 0.5;
  vx = (mouseX - uiOffX) / uiScale;
  vy = (mouseY - uiOffY) / uiScale;
}

// =========================================================================
//  單執行緒安全序列埠通訊 (無 serialEvent 互搶 + 2.2s Bootloader 保護)
// =========================================================================
void scanAndConnectSerial() {
  availablePorts = Serial.list();
  if (availablePorts == null) availablePorts = new String[0];
  println("=== Serial Ports Found (" + availablePorts.length + ") ===");
  printArray(availablePorts);

  if (availablePorts.length == 0) {
    selectedPortIdx = -1;
    activePortName = "NONE";
    closeSerial();
    return;
  }

  // 優先 COM3，其次挑非 COM1 的第一個 USB 序列埠
  int pick = -1;
  for (int i = 0; i < availablePorts.length; i++) {
    if (availablePorts[i].equalsIgnoreCase("COM3")) { pick = i; break; }
  }
  if (pick == -1) {
    for (int i = 0; i < availablePorts.length; i++) {
      if (!availablePorts[i].equalsIgnoreCase("COM1")) { pick = i; break; }
    }
  }
  if (pick == -1) pick = 0;

  selectedPortIdx = pick;
  openSerialPort(availablePorts[selectedPortIdx]);
}

void closeSerial() {
  if (myPort != null) {
    try { myPort.stop(); } catch (Exception e) {}
    myPort = null;
  }
  portOpen = false;
  hwAlive = false;
  legacyFirmwareDetected = false;
  serialLineBuf.setLength(0);
}

void openSerialPort(String pName) {
  closeSerial();
  activePortName = pName;
  try {
    myPort = new Serial(this, pName, 115200);
    portOpen = true;
    // 重要：開啟 COM 埠會重啟 Arduino，等待 2.2 秒讓 Optiboot 完全結束再發指令
    portReadyAtMs = millis() + 2200;
    lastPingMs = millis();
    lastLedSentMask = -1;
    lastSentIdle = false;
    lastRawPacket = "(已開啟 " + pName + "，等待板子啟動...)";
    println("Opened serial port: " + pName + " @ 115200");
  } catch (Exception e) {
    portOpen = false;
    hwAlive = false;
    lastRawPacket = "(" + pName + " 開啟失敗/被佔用，請關閉 Arduino 序列埠監控視窗)";
    println("Cannot open " + pName + ": " + e.getMessage());
  }
}

void cycleSerialPort() {
  availablePorts = Serial.list();
  if (availablePorts == null || availablePorts.length == 0) {
    selectedPortIdx = -1; activePortName = "NONE"; closeSerial(); return;
  }
  selectedPortIdx = (selectedPortIdx + 1) % availablePorts.length;
  openSerialPort(availablePorts[selectedPortIdx]);
}

void pollSerialSync() {
  if (!portOpen || myPort == null) return;
  int now = millis();

  // 單執行緒直接讀取所有可用位元組
  try {
    int safety = 0;
    while (myPort.available() > 0 && safety < 512) {
      safety++;
      int ch = myPort.read();
      if (ch == '\n' || ch == '\r') {
        if (serialLineBuf.length() > 0) {
          handleSerialLine(serialLineBuf.toString().trim(), now);
          serialLineBuf.setLength(0);
        }
      } else if (ch >= 32 && ch <= 126 && serialLineBuf.length() < 160) {
        serialLineBuf.append((char)ch);
      }
    }
  } catch (Exception e) {}

  // 等待 Bootloader 結束後才送 '?' 探測，絕不送 'P' (0x50)
  if (now >= portReadyAtMs && !hwAlive && now - lastPingMs >= 1000) {
    lastPingMs = now;
    sendHwLine("?");
  }

  if (hwAlive && now - lastHwPacketMs > 3000) {
    hwAlive = false;
  }
}

void handleSerialLine(String line, int now) {
  if (line.length() < 3) return;
  lastRawPacket = line;
  totalRxPackets++;
  rxPulse = 6;
  lastHwPacketMs = now;

  if (line.equals("$B,1")) {
    markHwOnline(false);
    hwBtnDown = 1;
    prevHwBtnDown = 1;
    hwTestFlashMs = now;
    onHardwareButtonDown();
    return;
  }
  if (line.equals("$B,0")) {
    markHwOnline(false);
    hwBtnDown = 0;
    prevHwBtnDown = 0;
    onHardwareButtonUp();
    return;
  }
  if (line.startsWith("$H,")) {
    markHwOnline(false);
    String[] parts = split(line.substring(3), ',');
    if (parts.length >= 6) {
      try {
        int b = int(parts[0]);
        hwVccMv       = int(parts[1]);
        hwFreeRam     = int(parts[2]);
        hwLedMask     = Integer.parseInt(parts[3], 16);
        hwBuzFreq     = int(parts[4]);
        hwSongPlaying = (int(parts[5]) == 1);
        if (hwBuzFreq > 0) buzzerWave = max(buzzerWave, 0.9);
        applyFailsafeButtonEdge(b, now);
      } catch (Exception e) {}
    }
    return;
  }
  // 向下相容舊版 $TLM 韌體：即使還沒重燒，按鍵依然能動並跳出提醒
  if (line.startsWith("$TLM,")) {
    markHwOnline(true);
    int star = line.indexOf('*');
    String body = (star > 1) ? line.substring(1, star) : line.substring(1);
    String[] parts = split(body, ',');
    if (parts.length >= 15) {
      try {
        hwVccMv   = int(parts[9]);
        hwFreeRam = int(parts[11]);
        hwLedMask = Integer.parseInt(parts[12], 16);
        int b     = int(parts[13]);
        hwBuzFreq = int(parts[14]);
        applyFailsafeButtonEdge(b, now);
      } catch (Exception e) {}
    }
  }
}

void markHwOnline(boolean isLegacy) {
  legacyFirmwareDetected = isLegacy;
  if (!hwAlive) {
    hwAlive = true;
    if (!isLegacy && millis() >= portReadyAtMs) {
      sendHwLine(hwBuzzerEnabled ? "B,1" : "B,0");
      lastLedSentMask = -1;
      lastSentIdle = false;
    }
  }
}

void applyFailsafeButtonEdge(int b, int now) {
  hwBtnDown = b;
  if (prevHwBtnDown == 0 && b == 1) {
    hwTestFlashMs = now;
    onHardwareButtonDown();
  } else if (prevHwBtnDown == 1 && b == 0) {
    onHardwareButtonUp();
  }
  prevHwBtnDown = b;
}

void sendHwLine(String msg) {
  if (myPort != null && portOpen && millis() >= portReadyAtMs) {
    try {
      myPort.write(msg + "\n");
      txPulse = 6;
    } catch (Exception e) {}
  }
}

void sendHwTone(int freq, int durMs) {
  if (hwAlive && !legacyFirmwareDetected && hwBuzzerEnabled && !hwSongPlaying) {
    sendHwLine("N," + freq + "," + durMs);
  }
  if (freq > 0) {
    buzzerWave = 0.95;
    corePulse = max(corePulse, 0.7);
  }
}

void syncHwLeds(int mask, boolean useIdleSweep) {
  mask = mask & 0x3FF;
  if (!hwSongPlaying) hwLedMask = mask;
  if (!hwAlive || legacyFirmwareDetected || hwSongPlaying || millis() < portReadyAtMs) return;

  if (useIdleSweep) {
    if (!lastSentIdle) {
      lastSentIdle = true;
      lastLedSentMask = -1;
      sendHwLine("I");
    }
    return;
  }

  lastSentIdle = false;
  int now = millis();
  if (mask != lastLedSentMask && now - lastLedSentMs >= 25) {
    lastLedSentMask = mask;
    lastLedSentMs = now;
    sendHwLine("L," + hex(mask, 3));
  }
}

// =========================================================================
//  主迴圈 (60 FPS)
// =========================================================================
void draw() {
  updateViewportScale();
  anyBtnHover = false;

  int now = millis();
  float dt = constrain((now - lastFrameMs) / 1000.0, 0.001, 0.05);
  lastFrameMs = now;

  pollSerialSync();
  updateGameEngine(dt);
  updateHardwareMirrorAndLA();
  updateNovaAnimation();

  if (rxPulse > 0) rxPulse--;
  if (txPulse > 0) txPulse--;
  if (glitchTimer > 0) glitchTimer--;
  buzzerWave *= 0.88;
  corePulse *= 0.90;

  background(5, 8, 13);
  pushMatrix();
  translate(uiOffX, uiOffY);
  scale(uiScale);

  if (fxShakeEnabled && shakeMag > 0.25) {
    translate(random(-shakeMag, shakeMag), random(-shakeMag, shakeMag));
    shakeMag *= 0.85;
  } else {
    shakeMag = 0;
  }

  drawBlueprintBackground();

  if (currentScreen == SCR_TITLE)         drawTitleScreen();
  else if (currentScreen == SCR_SELECT)   drawSelectScreen();
  else if (currentScreen == SCR_SETTINGS) drawSettingsScreen();
  else if (currentScreen == SCR_RECORDS)  drawRecordsScreen();
  else if (currentScreen == SCR_PLAY)     drawPlayScreen();

  updateAndDrawShockwaves();
  updateAndDrawParticles();
  if (currentScreen == SCR_PLAY) drawPenaltyPopup();
  drawPostOverlays();

  if (screenFade > 1) {
    noStroke(); fill(6, 10, 18, screenFade); rect(0, 0, VW, VH);
    screenFade *= 0.80;
  }
  popMatrix();

  cursor(anyBtnHover ? HAND : ARROW);
}

void switchScreen(int scr) {
  if (currentScreen == SCR_PLAY && scr != SCR_PLAY) {
    stopVictorySong();
    paused = false;
    holdActive = false;
  }
  currentScreen = scr;
  screenFade = 200;
  lastScreenSwitchMs = millis();
  playUiSfx(1);
}

void stopVictorySong() {
  hwSongPlaying = false;
  sendHwLine("X");
  lastLedSentMask = -1;
}

// =========================================================================
//  6 關核心遊戲引擎
// =========================================================================
void startStageSession(int stageNum) {
  currentStage = constrain(stageNum, 1, 6);
  stopVictorySong();
  paused = false;
  playPhase = PHASE_READY;
  phaseEnterMs = millis();

  maxTimeMs = STG_BASE_TIME[currentStage - 1] * DIFF_TIME_MULT[currentDiff];
  timeLeftMs = maxTimeMs;
  runMisses = 0;
  runHits = 0;
  warned10s = false;
  warned6s = false;
  holdActive = false;
  holdVal = 0;
  surgeEnergy = 0;
  bossPhase = 0;

  setupCurrentMechanic();
  switchScreen(SCR_PLAY);
  setNova("已載入 " + STG_TITLES[currentStage - 1] + " [" + DIFF_NAMES[currentDiff] + "]！按 Pin 2、空白鍵或點畫面即可開始！", 0, 0);
}

void setupCurrentMechanic() {
  int eff = getEffectiveMechanic();
  scanPos = 0.0; scanDir = 1;
  surgeEnergy = 0.0; holdVal = 0.0; holdActive = false;
  sonarPos = 0.0; stageProgress = 0;

  float sm = DIFF_SPEED_MULT[currentDiff];
  if (eff == 1) {
    stageGoal = (currentDiff == 0) ? 2 : (currentDiff == 1 ? 3 : 4);
    scanSpeed = 8.2 * sm;
    int w = (currentDiff == 0) ? 4 : (currentDiff == 1 ? 3 : 2);
    pickTargetZone(w, 1, 9 - w);
  } else if (eff == 2) {
    stageGoal = 10;
  } else if (eff == 3) {
    stageGoal = (currentStage == 6) ? 2 : ((currentDiff == 0) ? 2 : (currentDiff <= 2 ? 3 : 4));
    int w = (currentDiff == 0) ? 3 : (currentDiff <= 2 ? 2 : 1);
    pickTargetZone(w, 4, 9 - w);
  } else if (eff == 4) {
    stageGoal = (currentStage == 6) ? 3 : (4 + currentDiff);
    sonarSpeed = 2.4 * sm;
  } else if (eff == 5) {
    stageGoal = (currentStage == 6) ? 3 : (4 + currentDiff);
    scanSpeed = (currentStage == 6 ? 11.5 : 9.2) * sm;
    int w = (currentStage == 6) ? (currentDiff >= 2 ? 1 : 2) : (currentDiff == 0 ? 3 : (currentDiff <= 2 ? 2 : 1));
    pickTargetZone(w, 1, 9 - w);
  }
}

int getEffectiveMechanic() {
  if (currentStage <= 5) return currentStage;
  if (bossPhase == 0) return 4;
  if (bossPhase == 1) return 3;
  return 5;
}

void pickTargetZone(int w, int minStart, int maxStart) {
  int old = targetStart;
  if (maxStart < minStart) maxStart = minStart;
  int tries = 0;
  do {
    targetStart = int(random(minStart, maxStart + 1));
    tries++;
  } while (abs(targetStart - old) < 2 && tries < 10 && maxStart > minStart);
  targetEnd = constrain(targetStart + w - 1, 0, 9);
}

void engageCountdown() {
  playPhase = PHASE_ACTIVE;
  phaseEnterMs = millis();
  lastCountdownTickMs = millis();
  totalAttempts++;
  sendHwTone(1047, 110);
  if (pcSfxEnabled) sfx.playSweep(520, 1040, 0.12, 0, 0.55);
  shockwaves.add(new Shockwave(626, 200, STG_COLS[currentStage - 1], 360));

  int eff = getEffectiveMechanic();
  if (eff == 1)      setNova("倒數啟動！盯準綠色校準區，光點進去瞬間果斷按下！", 0, 0);
  else if (eff == 2) setNova("快快快！瘋狂連按把 10 格高壓電容全部灌滿！", 1, 2000);
  else if (eff == 3) setNova("按住不放讓壓力爬升，衝進綠色安全區瞬間放開！小心爆壓！", 2, 2400);
  else if (eff == 4) setNova("雙向光束開始往中心匯聚了！碰撞中間那刻按下同步！", 0, 0);
  else if (eff == 5) setNova("高能防火牆！每破一道鎖都會瞬移反轉，專注追蹤！", 2, 2200);
}

void updateGameEngine(float dt) {
  if (currentScreen != SCR_PLAY || paused || playPhase != PHASE_ACTIVE) return;

  timeLeftMs -= dt * 1000.0;
  if (timeLeftMs <= 0) { timeLeftMs = 0; triggerLose(); return; }

  int now = millis();
  int tickInterval = (timeLeftMs < 6000) ? 210 : (timeLeftMs < 12000 ? 450 : 950);
  if (now - lastCountdownTickMs >= tickInterval) {
    lastCountdownTickMs = now;
    int f = (timeLeftMs < 6000) ? 1680 : (timeLeftMs < 12000 ? 1280 : 980);
    if (!holdActive) sendHwTone(f, 32);
    if (pcSfxEnabled) sfx.playTone(timeLeftMs < 6000 ? 180 : 110, 0.045, 0, 0.25);
  }

  if (timeLeftMs < 6000 && !warned6s) {
    warned6s = true;
    setNova("啊啊啊只剩不到 6 秒了！！要炸了快一點！！撐住啊！！", 3, 0);
  } else if (timeLeftMs < 10000 && timeLeftMs >= 6000 && !warned10s) {
    warned10s = true;
    setNova("時間剩不到 10 秒囉！別慌，穩住呼吸一定還來得及！", 2, 0);
  }

  int eff = getEffectiveMechanic();
  float sm = DIFF_SPEED_MULT[currentDiff];

  if (eff == 1 || eff == 5) {
    float curSpd = scanSpeed + stageProgress * (eff == 5 ? 1.8 * sm : 1.0 * sm);
    scanPos += scanDir * curSpd * dt;
    if (scanPos >= 9.0) { scanPos = 9.0; scanDir = -1; }
    else if (scanPos <= 0.0) { scanPos = 0.0; scanDir = 1; }
  } else if (eff == 2) {
    float drainPerSec = (currentDiff == 0) ? 1.45 : (currentDiff == 1 ? 2.05 : (currentDiff == 2 ? 2.65 : 3.25));
    surgeEnergy = max(0.0, surgeEnergy - drainPerSec * dt);
  } else if (eff == 3) {
    if (holdActive) {
      float risePerSec = (5.4 + stageProgress * 0.65) * sm;
      holdVal += risePerSec * dt;
      int step = int(holdVal);
      if (step > lastHoldBeepStep && step <= 10) {
        lastHoldBeepStep = step;
        int f = 360 + step * 75;
        sendHwTone(f, 45);
        if (pcSfxEnabled) sfx.playTone(f, 0.045, 0, 0.32);
      }
      if (holdVal >= 10.15) {
        holdActive = false; holdVal = 0; lastHoldBeepStep = 0;
        triggerFault("爆壓過載!");
      }
    }
  } else if (eff == 4) {
    float spd = sonarSpeed + stageProgress * 0.25 * sm;
    sonarPos += spd * dt;
    if (sonarPos >= 4.88) {
      sonarPos = 0.0;
      triggerFault("錯過拍點!");
    }
  }
}

// === 統一按鍵事件處理 (Pin 2 / 鍵盤 / 滑鼠點擊) ===
void onHardwareButtonDown() {
  if (currentScreen == SCR_SETTINGS) {
    if (pcSfxEnabled) sfx.playTone(1047, 0.07, 0, 0.5);
    sendHwTone(1047, 70);
    return;
  }
  if (currentScreen == SCR_TITLE) {
    if (pcSfxEnabled) sfx.playTone(988, 0.06, 0, 0.45);
    sendHwTone(988, 60);
    switchScreen(SCR_SELECT);
    return;
  }
  if (currentScreen == SCR_PLAY && !paused) {
    if ((playPhase == PHASE_WIN || playPhase == PHASE_LOSE) && millis() - phaseEnterMs > 1200) {
      startStageSession(currentStage);
      return;
    }
    onActionDown();
  }
}

void onHardwareButtonUp() {
  if (currentScreen == SCR_PLAY && !paused) {
    onActionUp();
  }
}

void onActionDown() {
  anyActionHeld = true;
  if (playPhase == PHASE_READY) { engageCountdown(); return; }
  if (playPhase != PHASE_ACTIVE) return;

  int eff = getEffectiveMechanic();
  if (eff == 1 || eff == 5) {
    int idx = constrain(round(scanPos), 0, 9);
    if (idx >= targetStart && idx <= targetEnd) {
      registerStageHit(idx);
      if (eff == 5) scanDir = -scanDir;
      int w = targetEnd - targetStart + 1;
      pickTargetZone(w, 1, 9 - w);
    } else {
      triggerFault("偏移目標!");
    }
  } else if (eff == 2) {
    float add = (currentDiff == 0) ? 1.38 : (currentDiff == 1 ? 1.18 : (currentDiff == 2 ? 1.02 : 0.90));
    surgeEnergy = min(10.0, surgeEnergy + add);
    int lvl = constrain(ceil(surgeEnergy), 1, 10);
    sendHwTone(400 + lvl * 80, 42);
    if (pcSfxEnabled) sfx.playTone(400 + lvl * 80, 0.04, 0, 0.38);
    spawnBurst(626, 350, 7, color(0, 215, 255), 4.0);
    if (surgeEnergy >= 9.95) {
      runHits++; totalHits++;
      completeCurrentMechanic();
    }
  } else if (eff == 3) {
    holdActive = true; holdVal = 0.2; lastHoldBeepStep = 0;
    sendHwTone(380, 45);
    if (pcSfxEnabled) sfx.playTone(380, 0.04, 0, 0.35);
  } else if (eff == 4) {
    float minHit = (currentDiff == 0) ? 3.20 : (currentDiff == 1 ? 3.45 : (currentDiff == 2 ? 3.60 : 3.72));
    float maxHit = (currentDiff == 0) ? 4.82 : (currentDiff == 1 ? 4.75 : (currentDiff == 2 ? 4.65 : 4.55));
    if (sonarPos >= minHit && sonarPos <= maxHit) {
      sonarPos = 0.0;
      registerStageHit(4);
    } else {
      sonarPos = 0.0;
      triggerFault("拍點失準!");
    }
  }
}

void onActionUp() {
  anyActionHeld = false;
  if (playPhase != PHASE_ACTIVE) return;
  if (getEffectiveMechanic() == 3 && holdActive) {
    holdActive = false;
    int tip = constrain(ceil(holdVal) - 1, 0, 9);
    if (tip >= targetStart && tip <= targetEnd) {
      holdVal = 0;
      registerStageHit(tip);
      int w = targetEnd - targetStart + 1;
      pickTargetZone(w, 4, 9 - w);
    } else {
      holdVal = 0;
      triggerFault("壓力失準!");
    }
  }
}

void registerStageHit(int ledIdx) {
  stageProgress++; runHits++; totalHits++;
  greenFlash = 65;
  spawnBurst(getLedX(ledIdx), 630, 24, color(0, 245, 165), 6.0);
  shockwaves.add(new Shockwave(626, 350, color(0, 235, 145), 220));
  sendHwTone(820 + stageProgress * 140, 85);
  if (pcSfxEnabled) sfx.playSweep(680, 1280, 0.12, 0, 0.55);

  if (stageProgress >= stageGoal) completeCurrentMechanic();
  else setNova("漂亮命中！(" + stageProgress + "/" + stageGoal + ") 保持這個手感！", 1, 1400);
}

void completeCurrentMechanic() {
  if (currentStage == 6 && bossPhase < 2) {
    bossPhase++;
    setupCurrentMechanic();
    greenFlash = 110;
    shockwaves.add(new Shockwave(626, 350, color(255, 210, 60), 420));
    sendHwTone(1320, 140);
    if (pcSfxEnabled) sfx.playSweep(600, 1500, 0.22, 0, 0.65);
    if (bossPhase == 1) setNova("BOSS 第一階段突破！！緊接著進入「壓力閥門」蓄力關！", 1, 2200);
    else                setNova("只剩最終階段！！極速核心剪線，一口氣解決它！！", 2, 2200);
    return;
  }
  triggerWin();
}

void triggerFault(String reason) {
  int pen = DIFF_PENALTY_MS[currentDiff];
  timeLeftMs = max(0, timeLeftMs - pen);
  runMisses++; totalMisses++;
  shakeMag = 20; redFlash = 155; glitchTimer = 14;
  penaltyAlpha = 255; penaltyY = 230;
  penaltyText = reason + " -" + nf(pen / 1000.0, 0, 1) + "s";

  sendHwTone(170, 210);
  if (pcSfxEnabled) sfx.playSweep(210, 75, 0.22, 1, 0.72);
  setNova("嗚哇 " + reason + " 扣了 " + nf(pen/1000.0, 0, 1) + " 秒！別慌，穩住下一發一定中！", 4, 1800);
  if (timeLeftMs <= 0) triggerLose();
}

void triggerWin() {
  playPhase = PHASE_WIN; phaseEnterMs = millis(); holdActive = false; totalClears++;

  float ratio = timeLeftMs / maxTimeMs;
  if (runMisses == 0 && ratio >= 0.38)      { lastEarnedStars = 3; lastRank = "S+"; }
  else if (runMisses <= 1 && ratio >= 0.25) { lastEarnedStars = 3; lastRank = "S";  }
  else if (ratio >= 0.15)                   { lastEarnedStars = 2; lastRank = "A";  }
  else                                      { lastEarnedStars = 1; lastRank = "B";  }

  int idx = currentStage - 1;
  stageStars[idx] = max(stageStars[idx], lastEarnedStars);
  if (int(timeLeftMs) > stageBestMs[idx]) { stageBestMs[idx] = int(timeLeftMs); stageBestRank[idx] = lastRank; }

  achUnlocked[0] = true;
  if (runMisses == 0) achUnlocked[1] = true;
  if (currentStage == 3 && runMisses == 0) achUnlocked[2] = true;
  if (currentStage == 4 && runMisses == 0) achUnlocked[3] = true;
  if (currentStage == 6) achUnlocked[4] = true;
  if (currentDiff == 3)  achUnlocked[5] = true;

  greenFlash = 160;
  spawnBurst(626, 260, 95, color(0, 245, 165), 10.0);
  shockwaves.add(new Shockwave(626, 260, color(0, 240, 155), 720));
  if (pcSfxEnabled) sfx.playVictoryChord();

  if (songOnEveryStage || currentStage == 6) {
    hwSongPlaying = true;
    sendHwLine("S");
    setNova("太神啦！！" + lastRank + " 級 " + lastEarnedStars + " 星完美拆彈！板子正為你演奏《說了再見》！", 5, 0);
  } else {
    setNova("拆彈成功！！獲得 " + lastRank + " 級評價！點「下一關」繼續挑戰吧！", 5, 0);
  }
}

void triggerLose() {
  playPhase = PHASE_LOSE; phaseEnterMs = millis(); holdActive = false;
  lastEarnedStars = 0; lastRank = "F";
  shakeMag = 36; redFlash = 225; glitchTimer = 30;
  spawnBurst(VW/2, VH/2, 150, color(255, 70, 35), 13.5);
  shockwaves.add(new Shockwave(VW/2, VH/2, color(255, 45, 65), 960));
  sendHwTone(120, 420);
  if (pcSfxEnabled) sfx.playExplosion();
  setNova("轟——！引爆了啦...別灰心，按 Pin 2 或點「再玩一次」馬上雪恥！", 6, 0);
}

void updateHardwareMirrorAndLA() {
  int mask = 0;
  int now = millis();
  boolean useIdle = (currentScreen != SCR_PLAY || playPhase == PHASE_READY);

  if (useIdle) {
    mask = (1 << ((now / 140) % 10));
  } else if (playPhase == PHASE_ACTIVE) {
    int eff = getEffectiveMechanic();
    if (eff == 1 || eff == 5)      mask = (1 << constrain(round(scanPos), 0, 9));
    else if (eff == 2)             for (int i = 0; i < constrain(ceil(surgeEnergy), 0, 10); i++) mask |= (1 << i);
    else if (eff == 3 && holdActive) for (int i = 0; i < constrain(ceil(holdVal), 1, 10); i++) mask |= (1 << i);
    else if (eff == 4)             { int st = constrain(int(sonarPos), 0, 4); mask = (1 << st) | (1 << (9 - st)); }
  } else if (playPhase == PHASE_WIN) {
    if (!hwSongPlaying) {
      boolean on = ((now / 220) % 2) == 0;
      for (int i = 0; i < 10; i++) if ((i % 2 == 0) == on) mask |= (1 << i);
    } else mask = hwLedMask;
  } else if (playPhase == PHASE_LOSE) {
    mask = ((now / 110) % 2 == 0) ? 0x3FF : 0;
  }

  syncHwLeds(mask, useIdle);

  int showMask = hwSongPlaying ? hwLedMask : mask;
  for (int i = 0; i < 10; i++) {
    if (((showMask >> i) & 1) == 1) ledGlow[i] = 1.0;
    else ledGlow[i] *= 0.74;
  }

  laDiv++;
  if (laDiv % 2 == 0) {
    laBuf[0][laHead] = (hwBtnDown == 1 || anyActionHeld) ? 1 : 0;
    laBuf[1][laHead] = (hwBuzFreq > 0 || buzzerWave > 0.25) ? 1 : 0;
    laBuf[2][laHead] = ((showMask & 0x007) != 0) ? 1 : 0;
    laBuf[3][laHead] = ((showMask & 0x018) != 0) ? 1 : 0;
    laBuf[4][laHead] = ((showMask & 0x060) != 0) ? 1 : 0;
    laBuf[5][laHead] = ((showMask & 0x380) != 0) ? 1 : 0;
    laHead = (laHead + 1) % LA_LEN;
  }
}

// =========================================================================
//  頁面 1：主選單
// =========================================================================
void drawTitleScreen() {
  drawBig3DCore(885, 375, 160, color(0, 220, 255));

  drawTechPanel(48, 24, 1184, 44, color(10, 16, 28, 225), color(40, 68, 98));
  textFont(monoFont); textAlign(LEFT, CENTER); fill(0, 220, 255); textSize(13);
  text("CHRONO BREAKER STUDIO // v6.1 FINAL", 68, 46);

  // 頂部連線與 Pin 2 即時指示燈
  drawPin2StatusBadge(1090, 33);

  textAlign(RIGHT, CENTER);
  if (hwAlive && !legacyFirmwareDetected) {
    fill(0, 235, 145);
    text("● MAKERUNO ONLINE [" + activePortName + " | " + nf(hwVccMv/1000.0,1,2) + "V]", 1072, 46);
  } else if (hwAlive && legacyFirmwareDetected) {
    fill(255, 185, 45);
    text("▲ 偵測到舊版韌體 (" + activePortName + ") 請上傳 v6.1 Arduino 程式", 1072, 46);
  } else {
    fill(255, 200, 50);
    text("● 鍵盤/滑鼠就緒 (等待 MakerUNO @ " + activePortName + ")", 1072, 46);
  }

  noStroke(); fill(0, 220, 255); rect(68, 112, 6, 98);
  textFont(monoFont); textAlign(LEFT, TOP);
  fill(0, 220, 255); textSize(13);
  text("TACTICAL HARDWARE-IN-THE-LOOP DEFUSAL GAME", 90, 112);
  fill(245, 250, 255); textSize(56);
  text("CHRONO BREAKER", 86, 132);
  textFont(cjkBold); fill(165, 198, 228); textSize(22);
  text("拆彈專家・六關獨立戰術版", 90, 202);

  bTitleSettings.sub = "VOLUME " + int(masterVolume*100) + "%  |  PORT: " + activePortName + (hwAlive ? " (OK)" : " (WAIT)");
  bTitleRecords.sub  = "STARS: " + countTotalStars() + "/18  |  BADGES: " + countBadges() + "/6";

  bTitlePlay.drawMenuStyle();
  bTitleQuick.drawMenuStyle();
  bTitleSettings.drawMenuStyle();
  bTitleRecords.drawMenuStyle();

  textFont(cjkFont); textAlign(LEFT, CENTER); fill(115, 145, 175); textSize(13);
  text("支援 MakerUNO 實體 Pin 2 / 鍵盤空白鍵與 Enter / 滑鼠直接點擊  |  視窗邊緣可自由拖曳縮放", 90, 668);
}

void drawPin2StatusBadge(float x, float y) {
  boolean lit = (hwBtnDown == 1 || millis() - hwTestFlashMs < 260);
  fill(lit ? color(0, 245, 165, 65) : color(18, 26, 40));
  stroke(lit ? color(0, 245, 165) : color(60, 82, 112)); strokeWeight(1.2);
  rect(x, y, 126, 26, 4);
  noStroke(); fill(lit ? color(0, 245, 165) : color(65, 85, 110));
  ellipse(x + 16, y + 13, 10, 10);
  textFont(monoFont); textAlign(LEFT, CENTER); textSize(11);
  fill(lit ? color(255) : color(145, 168, 195));
  text(lit ? "PIN2: HIT!" : "PIN2: IDLE", x + 28, y + 13);
}

// =========================================================================
//  頁面 2：關卡與難度選擇
// =========================================================================
void drawSelectScreen() {
  drawSubHeader("STAGE SELECT // 選擇難度與關卡 (共 6 關)", "上方自由切換 4 種難度，直接點擊任一關卡卡片即刻進入");

  for (int i = 0; i < 4; i++) bDiff[i].drawPill(currentDiff == i);

  for (int i = 0; i < 6; i++) {
    UIButton b = bStage[i];
    boolean hov = b.isHover();
    if (hov) anyBtnHover = true;
    checkHoverSfx(b);
    color c = b.accent;

    drawTechPanel(b.x, b.y, b.w, b.h,
      hov ? color(red(c), green(c), blue(c), 34) : color(11, 17, 29, 238),
      hov ? c : color(42, 64, 92));

    noStroke(); fill(c); rect(b.x + 14, b.y + 15, 5, 28);
    textFont(cjkBold); textAlign(LEFT, CENTER); fill(245); textSize(19);
    text(STG_TITLES[i], b.x + 28, b.y + 29);

    fill(red(c), green(c), blue(c), 38); stroke(c); strokeWeight(1);
    rect(b.x + b.w - 98, b.y + 16, 84, 24, 4);
    textFont(cjkFont); textAlign(CENTER, CENTER); fill(c); textSize(12);
    text(STG_TAGS[i], b.x + b.w - 56, b.y + 28);

    textFont(cjkFont); fill(182, 204, 224); textSize(13.5);
    drawWrappedCjkText(STG_DESCS[i], b.x + 22, b.y + 60, b.w - 44, 21);

    stroke(34, 52, 76); strokeWeight(1);
    line(b.x + 18, b.y + 134, b.x + b.w - 18, b.y + 134);

    int stars = stageStars[i];
    textFont(monoFont); textAlign(LEFT, CENTER); textSize(18);
    for (int s = 0; s < 3; s++) {
      fill(s < stars ? color(255, 215, 65) : color(48, 62, 84));
      text("★", b.x + 22 + s * 22, b.y + 158);
    }

    int previewSec = int(STG_BASE_TIME[i] * DIFF_TIME_MULT[currentDiff] / 1000.0);
    textAlign(RIGHT, CENTER); textSize(12); fill(DIFF_COLS[currentDiff]);
    text("TIME: " + previewSec + "s", b.x + b.w - 20, b.y + 156);

    textAlign(LEFT, CENTER); textSize(11.5);
    fill(stageBestMs[i] >= 0 ? color(0, 235, 145) : color(105, 130, 158));
    text(stageBestMs[i] >= 0 ? ("BEST: " + nf(stageBestMs[i]/1000.0, 2, 2) + "s [" + stageBestRank[i] + "]") : "BEST: --.--s",
         b.x + 22, b.y + 194);

    fill(hov ? c : color(130, 160, 190));
    textFont(cjkBold); textAlign(RIGHT, CENTER); textSize(13);
    text("▶ 點擊進入關卡", b.x + b.w - 20, b.y + 194);
  }

  bBack.drawStandard();
}

// =========================================================================
//  頁面 3：系統與硬體設定 (含即時原始封包診斷)
// =========================================================================
void drawSettingsScreen() {
  drawSubHeader("SYSTEM & HARDWARE SETTINGS // 音量、COM 埠與 Pin 2 現場測試", "所有設定即時生效；在此頁面按一下 MakerUNO Pin 2 可立刻驗證硬體通訊");

  float px = 150, pw = 980;

  // 音量滑桿
  drawTechPanel(px, 98, pw, 100, color(11, 17, 29, 240), color(45, 70, 102));
  textFont(cjkBold); textAlign(LEFT, CENTER); fill(242); textSize(18);
  text("PC 系統主音量 (MASTER VOLUME)", px + 28, 126);
  textFont(monoFont); textAlign(RIGHT, CENTER); fill(0, 235, 145); textSize(20);
  text(int(masterVolume * 100) + " %", px + pw - 210, 126);

  if (vx >= volX - 14 && vx <= volX + volW + 14 && vy >= volY - 16 && vy <= volY + volH + 16) anyBtnHover = true;
  noStroke(); fill(24, 34, 52); rect(volX, volY, volW, volH, 8);
  fill(0, 220, 255); rect(volX, volY, volW * masterVolume, volH, 8);
  fill(255); stroke(0, 220, 255); strokeWeight(3);
  ellipse(volX + volW * masterVolume, volY + volH/2, 26, 26);

  bSetTest.drawStandard();

  bSetSfx.label   = pcSfxEnabled ? "ON" : "OFF";
  bSetHwBuz.label = hwBuzzerEnabled ? "ON" : "OFF";
  bSetFx.label    = fxShakeEnabled ? "ON" : "OFF";
  bSetSong.label  = songOnEveryStage ? "每關通關播放" : "僅第6關BOSS";

  drawSettingRow(px, 212, pw, "PC 合成音效引擎 (UI & GAME SFX)", "由電腦喇叭即時合成點擊、火花、心跳與爆炸音效", bSetSfx, pcSfxEnabled);
  drawSettingRow(px, 294, pw, "MakerUNO 板載蜂鳴器 (PIN 8 BUZZER)", "透過序列埠即時控制開發板發聲與《說了再見》旋律", bSetHwBuz, hwBuzzerEnabled);
  drawSettingRow(px, 376, pw, "鏡頭震動與雜訊特效 (SHAKE & GLITCH)", "失誤扣秒與爆炸時觸發螢幕震動與訊號撕裂特效", bSetFx, fxShakeEnabled);
  drawSettingRow(px, 458, pw, "通關音樂《說了再見》播放時機", "可設定每一關過關都播，或留作第 6 關 BOSS 專屬彩蛋", bSetSong, songOnEveryStage);

  // 硬體 COM 埠與 Pin 2 即時診斷區
  drawTechPanel(px, 542, pw, 92, color(11, 17, 29, 240), hwAlive ? color(0, 235, 145, 165) : color(255, 195, 50, 150));
  textFont(cjkBold); textAlign(LEFT, CENTER); fill(242); textSize(16);
  text("MakerUNO 序列埠診斷與 Pin 2 即時測試", px + 28, 566);

  boolean testLit = (hwBtnDown == 1 || millis() - hwTestFlashMs < 350);
  fill(testLit ? color(0, 245, 165) : color(32, 46, 68));
  stroke(testLit ? color(255) : color(75, 98, 128)); strokeWeight(1.5);
  ellipse(475, 566, 20, 20);
  textFont(cjkBold); textAlign(LEFT, CENTER);
  fill(testLit ? color(0, 245, 165) : color(135, 160, 188)); textSize(13);
  text(testLit ? "Pin 2 已觸發！" : "請按 Pin 2 測試", 494, 566);

  textFont(monoFont); textSize(11.5);
  fill(hwAlive ? color(0, 235, 145) : color(255, 195, 50));
  text("PORT: " + activePortName + " | RX:" + totalRxPackets + " | " + (hwAlive ? (legacyFirmwareDetected ? "LEGACY FW" : "v6.1 OK") : "WAITING"), px + 28, 594);
  fill(135, 165, 195); textSize(10.5);
  String rawDisp = lastRawPacket.length() > 54 ? lastRawPacket.substring(0, 54) : lastRawPacket;
  text("LAST: " + rawDisp, px + 28, 616);

  bSetPort.label = "埠號: " + activePortName + " (" + availablePorts.length + ")";
  bSetPort.drawStandard();
  bSetReconn.drawStandard();

  bBack.drawStandard();
}

void drawSettingRow(float x, float y, float w, String title, String desc, UIButton btn, boolean active) {
  drawTechPanel(x, y, w, 70, color(11, 17, 29, 240), color(40, 62, 92));
  textFont(cjkBold); textAlign(LEFT, CENTER); fill(240); textSize(16.5);
  text(title, x + 28, y + 24);
  textFont(cjkFont); fill(140, 168, 198); textSize(12.5);
  text(desc, x + 28, y + 48);
  btn.drawToggle(active);
}

// =========================================================================
//  頁面 4：戰績與成就
// =========================================================================
void drawRecordsScreen() {
  drawSubHeader("AGENT DOSSIER // 個人戰績與 6 面榮譽勳章", "即時統計 6 大關卡最佳剩餘秒數、星級與成就解鎖進度");

  float acc = (totalHits + totalMisses > 0) ? (totalHits * 100.0 / (totalHits + totalMisses)) : 100.0;
  drawStatCard(48,  96, 280, 96, "總獲得星數", countTotalStars() + " / 18", color(255, 215, 65));
  drawStatCard(348, 96, 280, 96, "總拆彈成功", "" + totalClears, color(0, 235, 145));
  drawStatCard(648, 96, 280, 96, "總操作準確率", nf(acc, 0, 1) + "%", color(0, 215, 255));
  drawStatCard(948, 96, 280, 96, "解鎖勳章", countBadges() + " / 6", color(180, 140, 255));

  drawTechPanel(48, 208, 580, 424, color(10, 16, 26, 240), color(40, 64, 94));
  textFont(cjkBold); textAlign(LEFT, CENTER); fill(0, 220, 255); textSize(17);
  text("各關卡最佳通關紀錄 (STAGE RECORDS)", 72, 238);

  for (int i = 0; i < 6; i++) {
    float ry = 266 + i * 58;
    fill(15, 23, 38); stroke(34, 52, 78); rect(72, ry, 532, 46, 5);
    textFont(cjkBold); textAlign(LEFT, CENTER); fill(232); textSize(14);
    text(STG_TITLES[i], 88, ry + 23);
    textFont(monoFont); textAlign(CENTER, CENTER); textSize(15);
    for (int s = 0; s < 3; s++) {
      fill(s < stageStars[i] ? color(255, 215, 65) : color(48, 62, 84));
      text("★", 336 + s * 20, ry + 23);
    }
    textAlign(RIGHT, CENTER); textSize(14);
    fill(stageBestMs[i] >= 0 ? color(0, 235, 145) : color(98, 122, 150));
    text(stageBestMs[i] >= 0 ? (nf(stageBestMs[i]/1000.0, 2, 2) + "s [" + stageBestRank[i] + "]") : "--.--s", 588, ry + 23);
  }

  drawTechPanel(648, 208, 580, 424, color(10, 16, 26, 240), color(40, 64, 94));
  textFont(cjkBold); textAlign(LEFT, CENTER); fill(255, 205, 65); textSize(17);
  text("榮譽成就勳章 (ACHIEVEMENTS)", 672, 238);

  for (int i = 0; i < 6; i++) {
    float ry = 266 + i * 58;
    boolean u = achUnlocked[i];
    fill(u ? color(0, 235, 145, 24) : color(14, 20, 32));
    stroke(u ? color(0, 235, 145) : color(36, 52, 76));
    rect(672, ry, 532, 46, 5);
    textFont(cjkBold); textAlign(LEFT, CENTER);
    fill(u ? color(0, 245, 165) : color(108, 128, 155)); textSize(13.5);
    text((u ? "★ " : "🔒 ") + ACH_TITLES[i], 688, ry + 15);
    textFont(cjkFont); fill(u ? color(210, 235, 225) : color(90, 110, 136)); textSize(11.5);
    text(ACH_DESCS[i], 688, ry + 34);
  }

  bBack.drawStandard();
  bRecReset.drawStandard();
}

// =========================================================================
//  頁面 5：實戰工作站
// =========================================================================
void drawPlayScreen() {
  drawPlayTopBar();
  drawPlayLeftPanel();
  drawPlayCenterPanel();
  drawPlayRightPanel();
  drawMakerUnoDeck();

  if (paused) drawPauseModal();
  else if (playPhase == PHASE_WIN || playPhase == PHASE_LOSE) drawResultModal();
}

void drawPlayTopBar() {
  color acc = getPlayAccent();
  drawTechPanel(16, 10, 1248, 46, color(10, 16, 26, 242), color(red(acc), green(acc), blue(acc), 145));
  noStroke(); fill(acc); rect(26, 20, 5, 26);

  textFont(cjkBold); textAlign(LEFT, CENTER); fill(245); textSize(16.5);
  text(STG_TITLES[currentStage - 1], 42, 33);

  color dc = DIFF_COLS[currentDiff];
  fill(red(dc), green(dc), blue(dc), 36); stroke(dc); strokeWeight(1);
  rect(264, 20, 108, 26, 4);
  textFont(cjkBold); textAlign(CENTER, CENTER); fill(dc); textSize(12);
  text(DIFF_NAMES[currentDiff], 318, 33);

  drawMiniChip(392, 18, 86,  30, "VCC",  nf(hwVccMv/1000.0,1,2) + "V", color(180, 140, 255));
  drawMiniChip(486, 18, 92,  30, "SRAM", hwFreeRam + "B",              color(0, 235, 145));
  drawMiniChip(586, 18, 148, 30, "HW LINK", hwAlive ? (activePortName + (legacyFirmwareDetected ? " OLD" : " OK")) : "KEY/MOUSE",
               hwAlive ? (legacyFirmwareDetected ? color(255,185,45) : color(0, 235, 145)) : color(255, 200, 50));
  drawMiniChip(742, 18, 148, 30, "PROGRESS",
               (currentStage == 6 ? ("P" + (bossPhase+1) + "/3 ") : "") + stageProgress + " / " + stageGoal, acc);

  bPlayPause.drawStandard();
  bPlayRetry.drawStandard();
  bPlaySelect.drawStandard();
}

void drawPlayLeftPanel() {
  // 左上 3D 核心
  float px = 16, py = 66, pw = 310, ph = 232;
  color acc = getPlayAccent();
  drawTechPanel(px, py, pw, ph, color(10, 15, 24, 240), color(38, 58, 84));
  drawPanelHeader(px, py, pw, "3D CORE TELEMETRY", playPhase == PHASE_WIN ? "SAFE" : "ARMED", acc);

  float cx = px + pw/2.0, cy = py + 130;
  float urgency = (playPhase == PHASE_ACTIVE) ? constrain(1.0 - timeLeftMs / maxTimeMs, 0.15, 1.0) : 0.12;
  float spd = (playPhase == PHASE_WIN) ? 0.006 : (playPhase == PHASE_LOSE ? 0.08 : 0.012 + urgency * 0.055);
  rotX += spd * 0.7; rotY += spd * 1.05; rotZ += spd * 0.35;

  draw3DRing(cx, cy, 72, rotX*1.4, rotY*0.8, 0, color(red(acc), green(acc), blue(acc), 110));
  draw3DRing(cx, cy, 56, -rotY*1.1, rotX*1.2, HALF_PI, color(0, 215, 255, 90));
  float baseR = 44 + corePulse * 7;
  PVector[] proj = new PVector[12]; float[] zVals = new float[12]; float fov = 240;
  for (int i = 0; i < 12; i++) {
    PVector v = rotate3D(icoVerts[i], rotX, rotY, rotZ);
    float s = fov / (fov + v.z * baseR + 110);
    proj[i] = new PVector(cx + v.x * baseR * s, cy + v.y * baseR * s);
    zVals[i] = v.z * baseR;
  }
  for (int[] e : icoEdges) {
    float avgZ = (zVals[e[0]] + zVals[e[1]]) * 0.5;
    stroke(red(acc), green(acc), blue(acc), constrain(map(avgZ, -baseR, baseR, 240, 45), 40, 245));
    strokeWeight(avgZ < 0 ? 1.8 : 0.9);
    line(proj[e[0]].x, proj[e[0]].y, proj[e[1]].x, proj[e[1]].y);
  }

  // 左下 6 通道邏輯分析儀
  float lx = 16, ly = 308, lw = 310, lh = 224;
  drawTechPanel(lx, ly, lw, lh, color(9, 14, 22, 240), color(38, 58, 84));
  drawPanelHeader(lx, ly, lw, "LIVE GPIO LOGIC TRACE", "30Hz", color(0, 220, 255));

  float gx = lx + 64, gy = ly + 32, gw = lw - 76, gh = lh - 42;
  fill(5, 9, 15); stroke(26, 40, 58); rect(gx, gy, gw, gh);
  float rowH = gh / 6.0, dx = gw / (float)(LA_LEN - 1);
  for (int ch = 0; ch < 6; ch++) {
    float baseY = gy + ch * rowH + rowH * 0.78, hiY = gy + ch * rowH + rowH * 0.22;
    color c = (ch == 0) ? color(0, 235, 145) : (ch == 1 ? color(255, 195, 45) : color(0, 210, 255));
    textFont(monoFont); textAlign(RIGHT, CENTER); fill(c); textSize(9.5);
    text(LA_LABELS[ch], gx - 6, gy + ch * rowH + rowH * 0.5);
    stroke(c); strokeWeight(1.4);
    int prevBit = laBuf[ch][laHead];
    for (int s = 1; s < LA_LEN; s++) {
      int curBit = laBuf[ch][(laHead + s) % LA_LEN];
      float x0 = gx + (s - 1) * dx, x1 = gx + s * dx;
      float y0 = (prevBit == 1) ? hiY : baseY, y1 = (curBit == 1) ? hiY : baseY;
      if (curBit != prevBit) line(x0, y0, x0, y1);
      line(x0, y1, x1, y1);
      prevBit = curBit;
    }
  }
}

void drawPlayCenterPanel() {
  float px = 338, py = 66, pw = 576, ph = 466;
  color acc = getPlayAccent();
  drawTechPanel(px, py, pw, ph, color(10, 15, 24, 242), color(red(acc), green(acc), blue(acc), 165));
  drawPanelHeader(px, py, pw, "CHRONO DEFUSAL MODULE", STG_TAGS[currentStage - 1], acc);

  // 7 段計時器
  fill(4, 7, 13); stroke(30, 48, 72); rect(px + 20, py + 32, pw - 40, 112, 6);
  int ms = max(0, int(timeLeftMs));
  int sec = ms / 1000, centi = (ms % 1000) / 10;
  float sx = px + 102, dy = py + 43, dw = 68, dh = 90;
  drawSevenSegDigit(sx,       dy, dw, dh, (sec / 10) % 10, acc);
  drawSevenSegDigit(sx + 88,  dy, dw, dh, sec % 10,        acc);
  boolean colOn = (playPhase != PHASE_ACTIVE) || ((millis() / 320) % 2 == 0);
  drawColon(sx + 174, dy + dh/2, acc, colOn);
  drawSevenSegDigit(sx + 194, dy, dw, dh, (centi / 10) % 10, acc);
  drawSevenSegDigit(sx + 282, dy, dw, dh, centi % 10,        acc);

  // 時間進度條
  float ratio = constrain(timeLeftMs / maxTimeMs, 0, 1);
  noStroke(); fill(20, 30, 46); rect(px + 20, py + 152, pw - 40, 10, 3);
  fill(acc); rect(px + 20, py + 152, (pw - 40) * ratio, 10, 3);

  // 中央互動區 (可直接用滑鼠點擊/按住觸發！)
  float ix = px + 20, iy = py + 174, iw = pw - 40, ih = 224;
  boolean centerHov = (!paused && (playPhase == PHASE_READY || playPhase == PHASE_ACTIVE)
                       && vx >= ix && vx <= ix + iw && vy >= iy && vy <= iy + ih);
  if (centerHov) anyBtnHover = true;

  fill(6, 10, 18); stroke(centerHov ? acc : color(32, 50, 76)); strokeWeight(centerHov ? 1.8 : 1.2);
  rect(ix, iy, iw, ih, 8);

  if (playPhase == PHASE_READY) drawReadyPromptOverlay(ix, iy, iw, ih, acc);
  else drawStageMechanicWidget(ix, iy, iw, ih);

  // 底部指引條
  fill(14, 22, 36); stroke(red(acc), green(acc), blue(acc), 120);
  rect(px + 20, py + 408, pw - 40, 46, 6);
  textFont(cjkBold); textAlign(CENTER, CENTER); fill(acc); textSize(14.5);
  text(getLiveInstruction(), px + pw/2, py + 431);
}

void drawReadyPromptOverlay(float x, float y, float w, float h, color acc) {
  float pulse = 155 + 100 * sin(millis() * 0.008);
  noFill(); stroke(red(acc), green(acc), blue(acc), pulse); strokeWeight(2);
  ellipse(x + w/2, y + h/2 - 12, 86 + 12 * sin(millis() * 0.008), 86 + 12 * sin(millis() * 0.008));

  textFont(cjkBold); textAlign(CENTER, CENTER); fill(245); textSize(26);
  text("任務準備就緒", x + w/2, y + h/2 - 22);
  textFont(cjkFont); fill(acc); textSize(15);
  text("直接點擊此區域 / 按 MakerUNO [Pin 2] / 按 [空白鍵或 Enter] 開始！", x + w/2, y + h/2 + 24);
  fill(150, 178, 206); textSize(13);
  text(STG_DESCS[currentStage - 1], x + w/2, y + h - 26);
}

void drawStageMechanicWidget(float x, float y, float w, float h) {
  int eff = getEffectiveMechanic();
  float cx = x + w/2, cy = y + h/2;

  if (currentStage == 6) {
    String[] pNames = {"PHASE 1: 聲納共振", "PHASE 2: 壓力閥門", "PHASE 3: 極速剪線"};
    for (int i = 0; i < 3; i++) {
      float bx = x + 18 + i * 172;
      color pc = (i < bossPhase) ? color(0, 235, 145) : (i == bossPhase ? color(255, 55, 80) : color(55, 72, 98));
      fill(i == bossPhase ? color(255, 55, 80, 45) : color(14, 20, 32));
      stroke(pc); rect(bx, y + 10, 158, 24, 4);
      textFont(cjkBold); textAlign(CENTER, CENTER); fill(i <= bossPhase ? color(255) : color(110)); textSize(11);
      text(pNames[i], bx + 79, y + 22);
    }
  }

  if (eff == 1 || eff == 5) {
    float barX = x + 36, barW = w - 72, barY = cy + 6, barH = 38;
    fill(14, 22, 36); stroke(45, 70, 102); rect(barX, barY - barH/2, barW, barH, 6);
    float tx1 = barX + (targetStart / 10.0) * barW;
    float tw  = ((targetEnd - targetStart + 1) / 10.0) * barW;
    noStroke(); fill(0, 240, 155, 65); rect(tx1, barY - barH/2, tw, barH, 4);
    stroke(0, 245, 165); strokeWeight(2.5); noFill(); rect(tx1, barY - barH/2, tw, barH, 4);

    stroke(50, 74, 104); strokeWeight(1);
    for (int i = 1; i < 10; i++) line(barX + barW * (i/10.0), barY - barH/2, barX + barW * (i/10.0), barY + barH/2);

    float nx = barX + ((scanPos + 0.5) / 10.0) * barW;
    color nc = (eff == 5) ? color(255, 155, 40) : color(255, 55, 78);
    stroke(red(nc), green(nc), blue(nc), 85); strokeWeight(14); line(nx, barY - 30, nx, barY + 30);
    stroke(255); strokeWeight(3.5); line(nx, barY - 30, nx, barY + 30);
    drawLockPips(cx, y + h - 30, stageGoal, stageProgress, color(0, 235, 145));

  } else if (eff == 2) {
    float pct = constrain(surgeEnergy / 10.0, 0, 1);
    float bx = x + 48, bw = w - 96, by = cy - 12, bh = 50;
    fill(14, 22, 36); stroke(0, 215, 255); strokeWeight(2); rect(bx, by, bw, bh, 8);
    noStroke(); fill(0, 215, 255, 195); rect(bx + 4, by + 4, (bw - 8) * pct, bh - 8, 5);
    fill(255, 255, 255, 80); rect(bx + 4, by + 4, (bw - 8) * pct, 12, 4);
    textFont(monoFont); textAlign(CENTER, CENTER); fill(245); textSize(32); text(int(pct * 100) + "%", cx, cy - 42);
    textFont(cjkBold); fill(0, 220, 255); textSize(14); text("狂按觸發鈕灌滿能量！(停止會自動衰減)", cx, y + h - 26);

  } else if (eff == 3) {
    float bx = x + 36, bw = w - 72, by = cy + 6, bh = 42;
    fill(14, 22, 36); stroke(60, 82, 118); rect(bx, by - bh/2, bw, bh, 6);
    float tx1 = bx + (targetStart / 10.0) * bw, tw = ((targetEnd - targetStart + 1) / 10.0) * bw;
    int tip = holdActive ? constrain(ceil(holdVal) - 1, 0, 9) : -1;
    boolean inZone = (tip >= targetStart && tip <= targetEnd);
    fill(inZone ? color(255, 230, 70, 90) : color(0, 240, 155, 55));
    stroke(inZone ? color(255, 235, 75) : color(0, 245, 165)); strokeWeight(2.5);
    rect(tx1, by - bh/2, tw, bh, 4);

    float fillW = constrain(holdVal / 10.0, 0, 1) * bw;
    noStroke(); fill(inZone ? color(0, 245, 165) : (holdVal > targetEnd + 1 ? color(255, 50, 75) : color(185, 130, 255)));
    rect(bx + 2, by - bh/2 + 6, fillW, bh - 12, 4);

    textFont(cjkBold); textAlign(CENTER, CENTER); textSize(18);
    fill(inZone ? color(255, 235, 70) : color(210, 180, 255));
    text(inZone ? "★ 進入安全區！立刻放開！ ★" : (holdActive ? "持續加壓中... 準備放開" : "按住 Pin 2 / 空白鍵 / 滑鼠左鍵 開始加壓"), cx, cy - 40);
    drawLockPips(cx, y + h - 28, stageGoal, stageProgress, color(185, 135, 255));

  } else if (eff == 4) {
    float curR = map(constrain(sonarPos, 0, 4.8), 0, 4.2, 84, 26);
    boolean inSweet = (sonarPos >= 3.4 && sonarPos <= 4.7);
    noFill(); stroke(inSweet ? color(255, 235, 70) : color(0, 240, 155, 180)); strokeWeight(inSweet ? 5 : 3);
    ellipse(cx, cy + 4, 52, 52);
    stroke(inSweet ? color(255, 235, 70) : color(0, 215, 255)); strokeWeight(4);
    ellipse(cx, cy + 4, max(8, curR * 2), max(8, curR * 2));
    textFont(cjkBold); textAlign(CENTER, CENTER); fill(inSweet ? color(255, 235, 70) : color(185, 220, 245)); textSize(15);
    text(inSweet ? "NOW!!" : "SYNC", cx, cy + 4);
    drawLockPips(cx, y + h - 22, stageGoal, stageProgress, color(0, 235, 145));
  }
}

void drawLockPips(float cx, float y, int total, int done, color c) {
  float gap = 28, startX = cx - (total - 1) * gap * 0.5;
  for (int i = 0; i < total; i++) {
    fill(i < done ? c : color(22, 32, 48)); stroke(i < done ? color(255) : color(65, 88, 118)); strokeWeight(1.5);
    ellipse(startX + i * gap, y, 16, 16);
  }
}

String getLiveInstruction() {
  if (playPhase == PHASE_READY) return "點擊中央畫面 / 按 Pin 2 / 按空白鍵或 Enter 立刻啟動本關";
  if (playPhase == PHASE_WIN)   return "拆彈成功！已解鎖紀錄與評級";
  if (playPhase == PHASE_LOSE)  return "時間歸零引爆！按 Pin 2 或點擊「再玩一次」";
  int eff = getEffectiveMechanic();
  if (eff == 1) return "相位校準：光點跑進綠色 LOCK 框瞬間按下觸發！";
  if (eff == 2) return "電容超載：連續狂按觸發鈕，把 10 顆燈全按滿！";
  if (eff == 3) return "壓力閥門：按住不放讓燈條爬升，進入綠框瞬間放開！";
  if (eff == 4) return "聲納共振：雙側光點匯聚到中間 D9/D7 瞬間按下！";
  return "防火牆連破：目標會瞬移反轉加速，連續命中所有鎖定區！";
}

// === 右側 NOVA 支援官 ===
void drawPlayRightPanel() {
  float px = 926, py = 66, pw = 338, ph = 466;
  color mc = getMoodColor();
  drawTechPanel(px, py, pw, ph, color(10, 15, 24, 244), color(red(mc), green(mc), blue(mc), 175));
  drawPanelHeader(px, py, pw, "LIVE COMMS // NOVA", "HR: " + int(operatorBpm) + " BPM", mc);

  float vx0 = px + 12, vy0 = py + 32, vw = pw - 24, vh = 222;
  fill(7, 13, 24); stroke(red(mc), green(mc), blue(mc), 120); rect(vx0, vy0, vw, vh, 6);
  drawTacticalOperator(vx0 + vw/2.0, vy0 + 108, vy0 + vh - 1, mc);

  boolean talking = (novaChars < novaLine.length());
  for (int i = 0; i < 12; i++) {
    float h = talking ? random(4, 22) : (2 + 2 * sin(millis() * 0.008 + i));
    noStroke(); fill(red(mc), green(mc), blue(mc), talking ? 220 : 90);
    rect(vx0 + 10 + i * 6, vy0 + vh - 8 - h, 4, h, 1);
  }

  float dx = px + 12, dy = py + 264, dw = pw - 24, dh = 128;
  fill(6, 11, 20, 245); stroke(red(mc), green(mc), blue(mc), 165); rect(dx, dy, dw, dh, 6);
  noStroke(); fill(mc); rect(dx + 10, dy + 10, 4, 16, 1);
  textFont(cjkBold); textAlign(LEFT, CENTER); fill(mc); textSize(13);
  text("NOVA // 戰術支援官", dx + 20, dy + 18);

  String vis = novaLine.substring(0, constrain(int(novaChars), 0, novaLine.length()));
  if (talking && (millis() / 200) % 2 == 0) vis += "_";
  textFont(cjkFont); fill(236, 245, 255); textSize(15);
  drawWrappedCjkText(vis, dx + 14, dy + 42, dw - 28, 22);

  fill(14, 21, 34); stroke(36, 54, 78); rect(px + 12, py + 402, pw - 24, 52, 6);
  textFont(monoFont); textAlign(LEFT, CENTER); textSize(11.5);
  fill(0, 235, 145); text("HITS: " + runHits, px + 24, py + 419);
  fill(255, 80, 95); text("MISS: " + runMisses, px + 24, py + 439);
  textAlign(RIGHT, CENTER);
  fill(255, 210, 70); text("VOL: " + int(masterVolume*100) + "%", px + pw - 24, py + 419);
  fill(0, 215, 255);  text("BUZ: " + (hwBuzzerEnabled ? "ON" : "MUTE"), px + pw - 24, py + 439);
}

// === 底部 1:1 MakerUNO 甲板 ===
float getLedX(int i) { return (i < 5) ? (186 + i * 82) : (704 + (i - 5) * 82); }

void drawMakerUnoDeck() {
  float px = 16, py = 542, pw = 1248, ph = 166;
  color acc = getPlayAccent();
  drawTechPanel(px, py, pw, ph, color(16, 12, 28, 244), color(120, 82, 205, 165));
  drawPanelHeader(px, py, pw, "CYTRON MAKER UNO // 1:1 REAL-TIME HARDWARE DECK (D13 -> D3)",
                  hwSongPlaying ? "♪ PLAYING 《說了再見》" : ("MASK: 0x" + hex(hwLedMask, 3)), color(185, 150, 255));

  float cy = py + 88;
  stroke(130, 95, 210, 46); strokeWeight(1.5);
  line(px + 118, cy, px + pw - 140, cy);

  // USB + RX/TX
  fill(78, 92, 112); stroke(148, 165, 190); rect(px + 2, py + 58, 34, 58, 3);
  fill(18, 24, 34); noStroke(); rect(px + 8, py + 68, 18, 38, 2);
  textFont(monoFont); textAlign(CENTER, CENTER); fill(170, 190, 215); textSize(10);
  text("USB", px + 66, py + 70);
  fill(rxPulse > 0 ? color(0, 245, 155) : color(35, 62, 52)); ellipse(px + 56, py + 92, 9, 9);
  fill(txPulse > 0 ? color(255, 195, 50) : color(65, 55, 35)); ellipse(px + 76, py + 92, 9, 9);
  fill(135, 155, 180); textSize(9); text("RX  TX", px + 66, py + 108);

  // D8 蜂鳴器
  if (buzzerWave > 0.04) {
    noFill(); stroke(red(acc), green(acc), blue(acc), buzzerWave * 210); strokeWeight(2);
    float r = 42 + (1.0 - buzzerWave) * 60;
    ellipse(606, cy, r, r);
  }
  fill(18, 20, 32); stroke(buzzerWave > 0.2 ? acc : color(125, 105, 185)); strokeWeight(1.8);
  rectMode(CENTER); rect(606, cy, 50, 50, 8); rectMode(CORNER);
  noStroke(); fill(8, 10, 16); ellipse(606, cy, 18, 18);
  fill(190, 175, 235); textSize(10.5); text("D8 BUZ", 606, cy + 42);

  int eff = getEffectiveMechanic();
  boolean showZone = (playPhase == PHASE_ACTIVE && (eff == 1 || eff == 3 || eff == 5));
  boolean showCenter = (playPhase == PHASE_ACTIVE && eff == 4);

  for (int i = 0; i < 10; i++) {
    float x = getLedX(i);
    boolean isTarget = (showZone && i >= targetStart && i <= targetEnd) || (showCenter && (i == 4 || i == 5));
    if (isTarget) {
      float pulse = 180 + 75 * sin(millis() * 0.015);
      drawTargetBrackets(x, cy, 56, color(0, 245, 155, pulse));
      fill(0, 245, 155, pulse); textSize(9);
      text(eff == 3 ? "HOLD" : (eff == 4 ? "SYNC" : "LOCK"), x, cy - 38);
    }

    fill(24, 18, 40); stroke(74, 56, 118); strokeWeight(1.3);
    ellipse(x, cy, 38, 38);

    float g = ledGlow[i];
    noStroke();
    if (g > 0.04) {
      color lc = (playPhase == PHASE_WIN) ? color(0, 235, 145) :
                 (eff == 2) ? color(0, 215, 255) :
                 (eff == 3) ? color(185, 130, 255) :
                 (eff == 4) ? color(0, 235, 165) : color(255, 52, 74);
      fill(red(lc), green(lc), blue(lc), 42 * g);  ellipse(x, cy, 62, 62);
      fill(red(lc), green(lc), blue(lc), 115 * g); ellipse(x, cy, 42, 42);
      fill(red(lc), green(lc), blue(lc), 255 * g); ellipse(x, cy, 24, 24);
      fill(255, 255, 255, 210 * g);                ellipse(x - 3, cy - 3, 7, 7);
    } else {
      fill(36, 30, 56); ellipse(x, cy, 20, 20);
    }

    fill(isTarget ? color(80, 255, 175) : color(175, 165, 210));
    textSize(11.5); text("D" + PIN_LABELS[i], x, cy + 42);
  }

  // 右下實體觸發鈕
  boolean trigHov = bPlayTrigger.isHover();
  if (trigHov && !paused) anyBtnHover = true;
  boolean pressedVis = (hwBtnDown == 1 || anyActionHeld || mouseTriggerHeld);
  color tc = pressedVis ? color(0, 245, 165) : (trigHov ? color(0, 220, 255) : color(140, 105, 215));
  drawTechPanel(bPlayTrigger.x, bPlayTrigger.y, bPlayTrigger.w, bPlayTrigger.h,
                pressedVis ? color(0, 235, 145, 70) : color(28, 22, 48), tc);
  fill(pressedVis ? color(0, 245, 165) : color(55, 42, 88)); noStroke();
  ellipse(bPlayTrigger.x + bPlayTrigger.w/2, bPlayTrigger.y + 38, 42, 42);
  textFont(monoFont); textAlign(CENTER, CENTER);
  fill(pressedVis ? color(8, 20, 14) : color(245)); textSize(10.5);
  text(pressedVis ? "HOLD" : "PUSH", bPlayTrigger.x + bPlayTrigger.w/2, bPlayTrigger.y + 38);
  fill(tc); textSize(10);
  text("PIN2/SPC", bPlayTrigger.x + bPlayTrigger.w/2, bPlayTrigger.y + 78);
}

// === 暫停與結算彈窗 ===
void drawPauseModal() {
  noStroke(); fill(4, 8, 15, 185); rect(0, 0, VW, VH);
  drawTechPanel(410, 132, 460, 452, color(11, 17, 29, 252), color(0, 215, 255));
  textFont(cjkBold); textAlign(CENTER, CENTER); fill(0, 220, 255); textSize(28);
  text("任務暫停 // PAUSED", 640, 178);
  bPauseResume.drawStandard(); bPauseRetry.drawStandard();
  bPauseSettings.drawStandard(); bPauseSelect.drawStandard(); bPauseTitle.drawStandard();
}

void drawResultModal() {
  boolean win = (playPhase == PHASE_WIN);
  color c = win ? color(0, 240, 155) : color(255, 50, 75);

  noStroke(); fill(4, 8, 15, 180); rect(0, 0, VW, VH);
  drawTechPanel(356, 118, 568, 484, color(11, 17, 29, 252), c);
  noStroke(); fill(red(c), green(c), blue(c), 42); rect(358, 120, 564, 60);

  textFont(cjkBold); textAlign(CENTER, CENTER); fill(c); textSize(29);
  text(win ? "拆彈成功 // STAGE CLEAR" : "引爆失敗 // DETONATED", 640, 150);

  textFont(monoFont); textSize(40);
  for (int i = 0; i < 3; i++) {
    fill((win && i < lastEarnedStars) ? color(255, 215, 65) : color(42, 54, 74));
    text("★", 580 + i * 60, 220);
  }

  fill(14, 22, 36); stroke(c); strokeWeight(2.5);
  ellipse(472, 340, 120, 120);
  fill(c); textSize(50); text(lastRank, 472, 334);
  textSize(11); fill(185); text("GRADE", 472, 374);

  textFont(cjkFont); textAlign(LEFT, CENTER); textSize(15.5);
  fill(150, 180, 210); text("挑戰關卡：", 566, 288); fill(245); text(STG_TITLES[currentStage - 1], 656, 288);
  fill(150, 180, 210); text("難度等級：", 566, 322); fill(DIFF_COLS[currentDiff]); text(DIFF_NAMES[currentDiff], 656, 322);
  fill(150, 180, 210); text("剩餘時間：", 566, 356); fill(c); text(nf(timeLeftMs/1000.0, 2, 2) + " 秒", 656, 356);
  fill(150, 180, 210); text("本局失誤：", 566, 390); fill(runMisses == 0 ? color(0,245,165) : color(255,180,60)); text(runMisses + " 次", 656, 390);
  fill(150, 180, 210); text("音樂彩蛋：", 566, 424); fill(hwSongPlaying ? color(255,215,70) : color(135));
  text(hwSongPlaying ? "♪ 正在演奏《說了再見》" : (win ? "已完成" : "未觸發"), 656, 424);

  if (win && currentStage < 6) {
    bResNext.x = 390; bResRetry.x = 562; bResSelect.x = 734;
    bResNext.drawStandard(); bResRetry.drawStandard(); bResSelect.drawStandard();
  } else {
    bResRetry.x = 468; bResSelect.x = 654;
    bResRetry.drawStandard(); bResSelect.drawStandard();
  }
  bResTitle.drawStandard();
}

// =========================================================================
//  滑鼠與鍵盤事件 (使用自適應虛擬座標 vx, vy，全鍵盤相容免受輸入法干擾)
// =========================================================================
void mousePressed() {
  updateViewportScale();
  if (millis() - lastScreenSwitchMs < 130) return;

  if (currentScreen == SCR_TITLE) {
    if (bTitlePlay.isHover())          switchScreen(SCR_SELECT);
    else if (bTitleQuick.isHover())    startStageSession(1);
    else if (bTitleSettings.isHover()) switchScreen(SCR_SETTINGS);
    else if (bTitleRecords.isHover())  switchScreen(SCR_RECORDS);
    return;
  }

  if (currentScreen == SCR_SELECT) {
    for (int i = 0; i < 4; i++) {
      if (bDiff[i].isHover()) { currentDiff = i; playUiSfx(1); return; }
    }
    for (int i = 0; i < 6; i++) {
      if (bStage[i].isHover()) { startStageSession(i + 1); return; }
    }
    if (bBack.isHover()) { switchScreen(SCR_TITLE); return; }
    return;
  }

  if (currentScreen == SCR_SETTINGS) {
    if (vx >= volX - 14 && vx <= volX + volW + 14 && vy >= volY - 16 && vy <= volY + volH + 16) {
      draggingVol = true; updateVolFromMouse(); return;
    }
    if (bSetTest.isHover())   { playUiSfx(2); sendHwTone(880, 120); return; }
    if (bSetSfx.isHover())    { pcSfxEnabled = !pcSfxEnabled; playUiSfx(1); return; }
    if (bSetHwBuz.isHover())  { hwBuzzerEnabled = !hwBuzzerEnabled; sendHwLine(hwBuzzerEnabled ? "B,1" : "B,0"); playUiSfx(1); return; }
    if (bSetFx.isHover())     { fxShakeEnabled = !fxShakeEnabled; playUiSfx(1); return; }
    if (bSetSong.isHover())   { songOnEveryStage = !songOnEveryStage; playUiSfx(1); return; }
    if (bSetPort.isHover())   { cycleSerialPort(); playUiSfx(1); return; }
    if (bSetReconn.isHover()) { scanAndConnectSerial(); playUiSfx(2); return; }
    if (bBack.isHover())      { switchScreen(SCR_TITLE); return; }
    return;
  }

  if (currentScreen == SCR_RECORDS) {
    if (bRecReset.isHover()) {
      for (int i = 0; i < 6; i++) { stageStars[i] = 0; stageBestMs[i] = -1; stageBestRank[i] = "-"; achUnlocked[i] = false; }
      totalClears = 0; totalAttempts = 0; totalHits = 0; totalMisses = 0;
      playUiSfx(1); return;
    }
    if (bBack.
