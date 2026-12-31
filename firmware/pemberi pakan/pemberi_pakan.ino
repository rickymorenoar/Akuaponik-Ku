/*
 * Akuaponik Galon - Firmware Pemberi Pakan (Tahap 1: Lokal + NTP)
 * Board: ESP32 (Arduino IDE)
 *
 * Fitur:
 * - Koneksi Wi-Fi via WiFiManager (non-blocking, tanpa hardcoded SSID/password)
 * - Sinkronisasi waktu NTP (WIB / UTC+7)
 * - Jadwal makan otomatis (ditunda jika waktu NTP belum valid)
 * - Proteksi NVS: catat sebelum servo bergerak agar tidak pakan dobel saat restart
 * - Pakan manual via Serial Monitor dengan batas maksimum harian
 * - Tampilan LCD I2C 16x2 (tetap jalan walau LCD belum dipasang)
 */

#include <WiFi.h>
#include <WiFiManager.h>
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#include <ESP32Servo.h>
#include <Preferences.h>
#include <time.h>

// ============================================================================
// PENGATURAN UTAMA (Ubah sesuai kebutuhan)
// ============================================================================

struct FeedSchedule {
  uint8_t hour;
  uint8_t minute;
};

// Jadwal pakan harian dalam WIB (format 24 jam)
const FeedSchedule FEED_SCHEDULES[] = {
  {7, 0},   // Pagi 07:00 WIB
  {17, 0}   // Sore 17:00 WIB
};
const uint8_t SCHEDULE_COUNT = sizeof(FEED_SCHEDULES) / sizeof(FEED_SCHEDULES[0]);

// Pengaturan Servo
const int SERVO_PIN            = 18;
const int SERVO_CLOSED_ANGLE   = 0;     // Sudut saat katup pakan tertutup
const int SERVO_OPEN_ANGLE     = 90;    // Sudut saat katup pakan terbuka
const unsigned long FEED_OPEN_DURATION_MS = 800; // Lama katup terbuka (ms)

// Batas pemberian pakan manual per hari
const uint8_t MAX_MANUAL_FEEDS_PER_DAY = 3;

// Pengaturan LCD I2C 16x2
const int LCD_SDA_PIN          = 21;
const int LCD_SCL_PIN          = 22;
const uint8_t LCD_I2C_ADDR     = 0x27;  // Umumnya 0x27 atau 0x3F

// Pengaturan NTP (WIB = UTC+7)
const long GMT_OFFSET_SEC      = 7L * 3600L;
const int DAYLIGHT_OFFSET_SEC  = 0;
const char* NTP_SERVER_1       = "pool.ntp.org";
const char* NTP_SERVER_2       = "time.nist.gov";

// Nama Access Point untuk portal WiFiManager
const char* AP_PORTAL_NAME     = "Akuaponik-Pakan";

// ============================================================================
// OBJEK & VARIABEL GLOBAL
// ============================================================================

WiFiManager wm;
LiquidCrystal_I2C lcd(LCD_I2C_ADDR, 16, 2);
Servo feederServo;
Preferences prefs;

bool lcdAvailable   = false;
bool ntpConfigured  = false;
bool timeValid      = false;
bool lastTimeValid  = false;

// State mesin untuk servo non-blocking
bool servoIsOpen = false;
unsigned long servoOpenedAtMs = 0;

// Data NVS
uint32_t nvsLastDateYMD = 0;   // Format YYYYMMDD, misal 20261231
uint32_t nvsFedMask     = 0;   // Bit ke-i = 1 jika jadwal ke-i hari ini sudah jalan
uint8_t  nvsManualCount = 0;   // Jumlah pakan manual hari ini

// Timer non-blocking
unsigned long lastLcdUpdateMs   = 0;
unsigned long lastScheduleCheck = 0;
String statusLine = "Siap";

// ============================================================================
// FUNGSI BANTU: LCD
// ============================================================================

bool probeI2C(uint8_t addr) {
  Wire.beginTransmission(addr);
  return (Wire.endTransmission() == 0);
}

void initLcdIfPresent() {
  Wire.begin(LCD_SDA_PIN, LCD_SCL_PIN);
  if (probeI2C(LCD_I2C_ADDR)) {
    lcdAvailable = true;
    lcd.init();
    lcd.backlight();
    lcd.clear();
    Serial.printf("[LCD] Terdeteksi di alamat 0x%02X.\n", LCD_I2C_ADDR);
  } else {
    lcdAvailable = false;
    Serial.printf("[LCD] Tidak terdeteksi di 0x%02X. Mode tanpa LCD aktif.\n", LCD_I2C_ADDR);
    // Bantu deteksi jika modul ternyata memakai 0x3F / 0x27
    uint8_t altAddr = (LCD_I2C_ADDR == 0x27) ? 0x3F : 0x27;
    if (probeI2C(altAddr)) {
      Serial.printf("[LCD] Info: ditemukan perangkat di 0x%02X, ubah LCD_I2C_ADDR jika itu LCD.\n", altAddr);
    }
  }
}

void printLcdLine(uint8_t row, const String& text) {
  if (!lcdAvailable) return;
  String padded = text;
  if (padded.length() > 16) {
    padded = padded.substring(0, 16);
  }
  while (padded.length() < 16) {
    padded += ' ';
  }
  lcd.setCursor(0, row);
  lcd.print(padded);
}

// ============================================================================
// FUNGSI BANTU: NVS (Penyimpanan Tahan Restart)
// ============================================================================

void loadNvsState() {
  prefs.begin("feeder", false);
  nvsLastDateYMD = prefs.getUInt("lastDate", 0);
  nvsFedMask     = prefs.getUInt("fedMask", 0);
  nvsManualCount = prefs.getUChar("manualCnt", 0);
  Serial.printf("[NVS] Dimuat -> lastDate=%lu, fedMask=0x%lX, manualCnt=%u\n",
                (unsigned long)nvsLastDateYMD,
                (unsigned long)nvsFedMask,
                nvsManualCount);
}

void saveNvsState() {
  prefs.putUInt("lastDate", nvsLastDateYMD);
  prefs.putUInt("fedMask", nvsFedMask);
  prefs.putUChar("manualCnt", nvsManualCount);
}

void resetDailyCountersIfNewDay(uint32_t todayYMD) {
  if (todayYMD == 0) return;
  if (nvsLastDateYMD != todayYMD) {
    Serial.printf("[NVS] Hari baru (%lu -> %lu). Reset jadwal & batas manual.\n",
                  (unsigned long)nvsLastDateYMD, (unsigned long)todayYMD);
    nvsLastDateYMD = todayYMD;
    nvsFedMask     = 0;
    nvsManualCount = 0;
    saveNvsState();
  }
}

// ============================================================================
// FUNGSI BANTU: WAKTU NTP (WIB)
// ============================================================================

bool getWibTime(struct tm& timeinfo) {
  if (!getLocalTime(&timeinfo, 10)) {
    return false;
  }
  // Anggap valid jika tahun >= 2024
  return (timeinfo.tm_year + 1900 >= 2024);
}

uint32_t makeYMD(const struct tm& t) {
  return (uint32_t)(t.tm_year + 1900) * 10000UL +
         (uint32_t)(t.tm_mon + 1) * 100UL +
         (uint32_t)t.tm_mday;
}

void handleWifiAndNtp() {
  wm.process();

  if (WiFi.status() == WL_CONNECTED && !ntpConfigured) {
    configTime(GMT_OFFSET_SEC, DAYLIGHT_OFFSET_SEC, NTP_SERVER_1, NTP_SERVER_2);
    ntpConfigured = true;
    Serial.print("[WIFI] Terhubung. IP: ");
    Serial.println(WiFi.localIP());
    Serial.println("[NTP] Sinkronisasi waktu WIB dimulai...");
  }

  struct tm now;
  timeValid = getWibTime(now);

  if (timeValid && !lastTimeValid) {
    Serial.printf("[NTP] Waktu valid: %04d-%02d-%02d %02d:%02d:%02d WIB\n",
                  now.tm_year + 1900, now.tm_mon + 1, now.tm_mday,
                  now.tm_hour, now.tm_min, now.tm_sec);
    resetDailyCountersIfNewDay(makeYMD(now));
    statusLine = "Siap";
  } else if (!timeValid && lastTimeValid) {
    Serial.println("[WARN] Waktu tidak valid. Jadwal pakan ditunda.");
  }
  lastTimeValid = timeValid;
}

// ============================================================================
// FUNGSI BANTU: SERVO & PEMBERIAN PAKAN
// ============================================================================

void startServoFeed(const String& reason) {
  if (servoIsOpen) {
    Serial.println("[PAKAN] Servo masih terbuka, abaikan pemicu baru.");
    return;
  }
  Serial.println("[PAKAN] Memberi pakan (" + reason + ")...");
  statusLine = "Beri pakan...";
  printLcdLine(1, statusLine);

  feederServo.write(SERVO_OPEN_ANGLE);
  servoIsOpen = true;
  servoOpenedAtMs = millis();
}

void updateServoState() {
  if (servoIsOpen && (millis() - servoOpenedAtMs >= FEED_OPEN_DURATION_MS)) {
    feederServo.write(SERVO_CLOSED_ANGLE);
    servoIsOpen = false;
    statusLine = "Pakan selesai";
    Serial.println("[PAKAN] Servo kembali tertutup.");
  }
}

void triggerManualFeed() {
  if (servoIsOpen) {
    Serial.println("[MANUAL] Sedang memberi pakan, tunggu selesai.");
    return;
  }

  struct tm now;
  if (getWibTime(now)) {
    resetDailyCountersIfNewDay(makeYMD(now));
  }

  if (nvsManualCount >= MAX_MANUAL_FEEDS_PER_DAY) {
    Serial.printf("[MANUAL] Ditolak: batas harian (%u/%u) sudah tercapai.\n",
                  nvsManualCount, MAX_MANUAL_FEEDS_PER_DAY);
    statusLine = "Batas manual!";
    return;
  }

  // Wajib simpan ke NVS SEBELUM servo bergerak
  nvsManualCount++;
  saveNvsState();
  Serial.printf("[NVS] Manual count disimpan (%u/%u).\n",
                nvsManualCount, MAX_MANUAL_FEEDS_PER_DAY);

  startServoFeed("Manual");
}

void checkScheduledFeed() {
  if (millis() - lastScheduleCheck < 1000) return;
  lastScheduleCheck = millis();

  struct tm now;
  if (!getWibTime(now)) {
    // Aturan keselamatan: waktu belum valid -> jangan jalankan jadwal
    return;
  }

  uint32_t todayYMD = makeYMD(now);
  resetDailyCountersIfNewDay(todayYMD);

  for (uint8_t i = 0; i < SCHEDULE_COUNT; i++) {
    if (i >= 32) break; // Batas bitmask uint32_t
    bool alreadyFed = (nvsFedMask & (1UL << i)) != 0;

    if (!alreadyFed &&
        now.tm_hour == FEED_SCHEDULES[i].hour &&
        now.tm_min  == FEED_SCHEDULES[i].minute) {

      // Wajib simpan ke NVS SEBELUM servo bergerak agar restart tidak bikin pakan dobel
      nvsLastDateYMD = todayYMD;
      nvsFedMask |= (1UL << i);
      saveNvsState();

      Serial.printf("[NVS] Jadwal #%u (%02d:%02d) ditandai sebelum servo gerak.\n",
                    i + 1, FEED_SCHEDULES[i].hour, FEED_SCHEDULES[i].minute);

      startServoFeed("Jadwal #" + String(i + 1));
      break;
    }
  }
}

// ============================================================================
// FUNGSI BANTU: SERIAL MONITOR & TAMPILAN LCD
// ============================================================================

void printStatus() {
  struct tm now;
  Serial.println("---------- STATUS ALAT ----------");
  Serial.print("Wi-Fi     : ");
  Serial.println(WiFi.status() == WL_CONNECTED ? WiFi.localIP().toString() : "Terputus / Portal AP aktif");

  if (getWibTime(now)) {
    Serial.printf("Waktu WIB : %04d-%02d-%02d %02d:%02d:%02d\n",
                  now.tm_year + 1900, now.tm_mon + 1, now.tm_mday,
                  now.tm_hour, now.tm_min, now.tm_sec);
  } else {
    Serial.println("Waktu WIB : BELUM VALID (jadwal ditunda)");
  }

  Serial.printf("LCD I2C   : %s\n", lcdAvailable ? "Terpasang" : "Tidak terdeteksi");
  Serial.printf("Manual    : %u / %u hari ini\n", nvsManualCount, MAX_MANUAL_FEEDS_PER_DAY);
  Serial.printf("Fed Mask  : 0x%lX (tanggal %lu)\n",
                (unsigned long)nvsFedMask, (unsigned long)nvsLastDateYMD);
  Serial.println("---------------------------------");
}

void handleSerialCommands() {
  if (!Serial.available()) return;

  String cmd = Serial.readStringUntil('\n');
  cmd.trim();
  cmd.toLowerCase();
  if (cmd.length() == 0) return;

  if (cmd == "feed" || cmd == "pakan") {
    triggerManualFeed();
  } else if (cmd == "status") {
    printStatus();
  } else if (cmd == "resetwifi") {
    Serial.println("[WIFI] Pengaturan Wi-Fi dihapus. Restart ESP32...");
    wm.resetSettings();
    delay(500);
    ESP.restart();
  } else if (cmd == "help") {
    Serial.println("Perintah Serial: feed | pakan | status | resetwifi | help");
  } else {
    Serial.println("Perintah tidak dikenal. Ketik 'help' untuk daftar perintah.");
  }
}

void updateLcdDisplay() {
  if (!lcdAvailable) return;
  if (millis() - lastLcdUpdateMs < 500) return;
  lastLcdUpdateMs = millis();

  struct tm now;
  if (getWibTime(now)) {
    char line1[17];
    snprintf(line1, sizeof(line1), "%02d:%02d:%02d WIB", now.tm_hour, now.tm_min, now.tm_sec);
    printLcdLine(0, String(line1));
    if (!servoIsOpen) {
      printLcdLine(1, statusLine);
    }
  } else {
    if (WiFi.status() == WL_CONNECTED) {
      printLcdLine(0, "Sinkron NTP...");
    } else {
      printLcdLine(0, "WiFi Portal AP");
    }
    printLcdLine(1, "Warn: Wkt blm ok");
  }
}

// ============================================================================
// SETUP & LOOP
// ============================================================================

void setup() {
  Serial.begin(115200);
  delay(200);
  Serial.println("\n=== Akuaponik Galon: Pemberi Pakan ===");

  // 1. Keselamatan: pastikan servo langsung ke posisi tertutup saat baru menyala
  feederServo.attach(SERVO_PIN);
  feederServo.write(SERVO_CLOSED_ANGLE);
  Serial.printf("[SERVO] Pin GPIO %d siap, posisi tertutup (%d deg).\n",
                SERVO_PIN, SERVO_CLOSED_ANGLE);

  // 2. Muat catatan NVS
  loadNvsState();

  // 3. Cek LCD (program tetap lanjut jika LCD belum terpasang)
  initLcdIfPresent();
  printLcdLine(0, "Akuaponik Pakan");
  printLcdLine(1, "Menghubungkan...");

  // 4. WiFiManager non-blocking
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  wm.setConfigPortalBlocking(false);
  wm.setConfigPortalTimeout(180);

  if (wm.autoConnect(AP_PORTAL_NAME)) {
    Serial.println("[WIFI] Terhubung ke jaringan tersimpan.");
  } else {
    Serial.printf("[WIFI] Portal konfigurasi aktif: SSID '%s' (non-blocking).\n", AP_PORTAL_NAME);
  }

  Serial.println("Ketik 'feed' untuk tes pakan manual, 'status' untuk cek kondisi, 'help' untuk bantuan.");
}

void loop() {
  handleWifiAndNtp();
  updateServoState();
  checkScheduledFeed();
  handleSerialCommands();
  updateLcdDisplay();
}
