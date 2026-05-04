#include <WiFi.h>
#include <PubSubClient.h>
#include <ArduinoJson.h>
#include <WiFiClientSecure.h>
#include <DHT.h>

const char* ssid        = "KANA BAY";
const char* password    = "BoardingHouseWifi";
const char* mqtt_server = "38883ad8f8524ff5ac2ce49ff2faf9a8.s1.eu.hivemq.cloud";
const char* mqtt_user   = "bantay_user";
const char* mqtt_pass   = "Bantay_pass123";
const char* mqtt_topic  = "bantay/node1/telemetry";
const int   mqtt_port   = 8883;

#define SOIL_PIN    6
#define DHT_PIN     4
#define DHT_TYPE    DHT22
#define BUZZER_PIN  5
#define NODE_ID     "node_1"

DHT dht(DHT_PIN, DHT_TYPE);
WiFiClientSecure espClient;
PubSubClient client(espClient);

void connectWiFi() {
  Serial.print("Connecting to WiFi");
  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println("");
  Serial.println("WiFi connected!");
  Serial.print("IP Address: ");
  Serial.println(WiFi.localIP());
}

void connectMQTT() {
  espClient.setInsecure();
  client.setServer(mqtt_server, mqtt_port);
  Serial.print("Connecting to HiveMQ");
  while (!client.connected()) {
    String clientId = "bantay-node1-";
    clientId += String(random(0xffff), HEX);
    if (client.connect(clientId.c_str(), mqtt_user, mqtt_pass)) {
      Serial.println("");
      Serial.println("HiveMQ connected!");
    } else {
      Serial.print(".");
      delay(1000);
    }
  }
}

void beep(int times, int duration) {
  for (int i = 0; i < times; i++) {
    digitalWrite(BUZZER_PIN, LOW);  // LOW = ON (5V trick)
    delay(duration);
    digitalWrite(BUZZER_PIN, HIGH); // HIGH = OFF
    delay(100);
  }
}

void setup() {
  Serial.begin(115200);
  pinMode(BUZZER_PIN, OUTPUT);
  digitalWrite(BUZZER_PIN, HIGH); // OFF by default
  delay(3000);
  dht.begin();
  delay(2000);
  connectWiFi();
  connectMQTT();
  beep(2, 100); // startup beep
}

void loop() {
  if (!client.connected()) {
    connectMQTT();
  }
  client.loop();

  // Read soil sensor
  int soilRaw = analogRead(SOIL_PIN);
  int soilPct = map(soilRaw, 4095, 0, 0, 100);

  // Read DHT22
  float temp     = dht.readTemperature();
  float humidity = dht.readHumidity();

  Serial.println("Soil Raw: " + String(soilRaw));
  Serial.println("Soil %:   " + String(soilPct));

  // Buzzer pattern based on soil status
  if (soilPct <= 20) {
    beep(3, 200);
    Serial.println("Status: CRITICAL");
  } else if (soilPct <= 40) {
    beep(2, 200);
    Serial.println("Status: LOW");
  } else if (soilPct <= 65) {
    beep(1, 100);
    Serial.println("Status: NORMAL");
  } else if (soilPct <= 80) {
    beep(2, 400);
    Serial.println("Status: HIGH");
  } else {
    beep(4, 100);
    Serial.println("Status: DANGER");
  }

  // Build JSON
  StaticJsonDocument<200> doc;
  doc["node_id"] = NODE_ID;
  doc["soil"]    = soilPct;

  // Only add temp/humidity if valid
  if (!isnan(temp) && !isnan(humidity)) {
    doc["temp"]     = temp;
    doc["humidity"] = humidity;
    Serial.println("Temp: " + String(temp) + "°C");
    Serial.println("Humidity: " + String(humidity) + "%");
  } else {
    Serial.println("DHT22 reading failed!");
  }

  char payload[200];
  serializeJson(doc, payload);

  client.publish(mqtt_topic, payload);
  Serial.println("Published: " + String(payload));

  delay(3000);
}