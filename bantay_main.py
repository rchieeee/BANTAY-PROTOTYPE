import cv2
import json
import threading
import time
import paho.mqtt.client as mqtt
import requests
from ultralytics import YOLO
from datetime import datetime

import firebase_admin
from firebase_admin import credentials, firestore

# Initialize Firebase
cred = credentials.Certificate('C:/BANTAY/bantay-ac990-firebase-adminsdk-fbsvc-2c3aa119f2.json')
firebase_admin.initialize_app(cred)
db = firestore.client()
print("✅ Firebase connected!")

# ─────────────────────────────────────
# SETTINGS
# ─────────────────────────────────────
BROKER     = "38883ad8f8524ff5ac2ce49ff2faf9a8.s1.eu.hivemq.cloud"
PORT       = 8883
USERNAME   = "bantay_user"
PASSWORD   = "Bantay_pass123"
SUB_TOPIC  = "bantay/node1/telemetry"
PUB_TOPIC  = "bantay/node1/result"
STREAM     = "http://192.168.254.191:8080/video"
MODEL_PATH = "C:/BANTAY/faw_model_v4.pt"

TELEGRAM_TOKEN   = "8645718524:AAEOw5rgQ99fJG3QoYAQQ7pu8H_ebPsLDnA"
TELEGRAM_CHAT_ID = "7037320327"

# ─────────────────────────────────────
# GLOBAL SENSOR DATA
# ─────────────────────────────────────
sensor_data = {
    "soil": 0,
    "temp": 0.0,
    "humidity": 0.0
}

# ─────────────────────────────────────
# RECOMMENDATION ENGINE
# ─────────────────────────────────────
def get_recommendation(soil, temp, humidity, faw_detected, faw_class, faw_conf):
    risk         = "NORMAL"
    prescription = ""
    urgency      = ""
    chemical     = ""
    bio_option   = ""

    if faw_detected:
        if faw_class == "fall-armyworm-larva":
            if soil > 70 or temp > 30 or humidity > 80:
                risk         = "DANGER"
                prescription = "Critical FAW infestation with high-risk environmental conditions detected!"
                urgency      = "Act within 24 hours"
                chemical     = "Chlorantraniliprole (Prevathon®) — apply to whorl"
                bio_option   = "Bt spray (Bacillus thuringiensis) as backup"
            else:
                risk         = "HIGH"
                prescription = "FAW larva detected on corn plant."
                urgency      = "Act within 48 hours"
                chemical     = "Emamectin Benzoate as primary treatment"
                bio_option   = "Bt spray or Neem oil as bio-option"
        elif faw_class == "fall-armyworm-egg":
            risk         = "HIGH"
            prescription = "FAW egg mass detected — early stage infestation!"
            urgency      = "Act within 48 hours"
            chemical     = "Spinetoram on standby"
            bio_option   = "Manual egg mass removal + Trichogramma release"
        elif faw_class == "fall-armyworm-larval-damage":
            risk         = "HIGH"
            prescription = "FAW larval damage detected on corn leaves."
            urgency      = "Act within 48-72 hours"
            chemical     = "Chlorantraniliprole (Prevathon®)"
            bio_option   = "Bt spray + scout for remaining larvae"
        elif faw_class == "fall-armyworm-frass":
            risk         = "MEDIUM" if faw_conf < 0.75 else "HIGH"
            prescription = "FAW frass detected — signs of active infestation."
            urgency      = "Monitor closely, act within 72 hours"
            chemical     = "Bt spray preventive application"
            bio_option   = "Neem oil weekly spray"
    elif soil <= 20:
        risk         = "CRITICAL"
        prescription = "Soil moisture critically low — corn at risk of death!"
        urgency      = "Irrigate immediately"
        chemical     = "No pesticide needed"
        bio_option   = "Focus on irrigation first"
    elif soil <= 40:
        risk         = "LOW"
        prescription = "Soil moisture below optimal level."
        urgency      = "Water within 24 hours"
        chemical     = "No pesticide needed"
        bio_option   = "Check irrigation system"
    elif soil > 80:
        risk         = "DANGER"
        prescription = "Soil waterlogged — risk of root rot and fungal disease!"
        urgency      = "Improve drainage immediately"
        chemical     = "No pesticide needed"
        bio_option   = "Install drainage channels"
    elif temp > 30 and humidity > 75:
        risk         = "LOW"
        prescription = "High temp + humidity creates favorable FAW outbreak conditions."
        urgency      = "Increase monitoring frequency"
        chemical     = "Preventive Bt spray recommended"
        bio_option   = "Install pheromone traps"
    else:
        risk         = "NORMAL"
        prescription = "All conditions normal. Continue routine monitoring."
        urgency      = "No immediate action needed"
        chemical     = "No treatment needed"
        bio_option   = "Weekly field scouting recommended"

    return {
        "risk":         risk,
        "prescription": prescription,
        "urgency":      urgency,
        "chemical":     chemical,
        "bio_option":   bio_option
    }

# ─────────────────────────────────────
# TELEGRAM ALERT
# ─────────────────────────────────────
last_alert_time = None

def send_telegram(rec, soil, temp, humidity, faw_class, faw_conf):
    global last_alert_time
    now = datetime.now()
    if last_alert_time and (now - last_alert_time).seconds < 60:
        return
    last_alert_time = now

    risk = rec["risk"]
    emojis = {
        "DANGER":   "🚨🚨🚨",
        "HIGH":     "⚠️⚠️",
        "MEDIUM":   "🟠",
        "LOW":      "🟡",
        "NORMAL":   "✅",
        "CRITICAL": "🔴🔴"
    }
    emoji = emojis.get(risk, "ℹ️")

    message = (
        f"{emoji} BANTAY ALERT {emoji}\n"
        f"━━━━━━━━━━━━━━━━━━\n"
        f"📍 Node: Node 1 (Field A)\n"
        f"⚠️ Risk Level: {risk}\n"
        f"━━━━━━━━━━━━━━━━━━\n"
        f"📊 Sensor Readings:\n"
        f"  🌱 Soil: {soil}%\n"
        f"  🌡️ Temp: {temp}°C\n"
        f"  💧 Humidity: {humidity}%\n"
        f"━━━━━━━━━━━━━━━━━━\n"
        f"🔍 FAW Detection:\n"
        f"  Class: {faw_class}\n"
        f"  Confidence: {faw_conf:.0%}\n"
        f"━━━━━━━━━━━━━━━━━━\n"
        f"📋 Assessment:\n"
        f"  {rec['prescription']}\n"
        f"━━━━━━━━━━━━━━━━━━\n"
        f"⏰ Urgency: {rec['urgency']}\n"
        f"━━━━━━━━━━━━━━━━━━\n"
        f"💊 Chemical: {rec['chemical']}\n"
        f"🌿 Bio-option: {rec['bio_option']}\n"
        f"━━━━━━━━━━━━━━━━━━\n"
        f"🕐 {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n"
        f"— BANTAY Monitoring System"
    )

    try:
        requests.post(
            f"https://api.telegram.org/bot{TELEGRAM_TOKEN}/sendMessage",
            data={"chat_id": TELEGRAM_CHAT_ID, "text": message},
            timeout=5
        )
        print("✅ Telegram alert sent!")
    except Exception as e:
        print(f"Telegram error: {e}")

# ─────────────────────────────────────
# FIREBASE SAVE
# ─────────────────────────────────────
def save_to_firebase(rec, soil, temp, humidity,
                     faw_detected, faw_class, faw_conf):
    try:
        db.collection('sensor_logs').add({
            'node_id':   'node_1',
            'soil':      soil,
            'temp':      temp,
            'humidity':  humidity,
            'timestamp': datetime.now()
        })
        db.collection('faw_detections').add({
            'node_id':      'node_1',
            'faw_detected': faw_detected,
            'faw_class':    faw_class,
            'faw_conf':     round(faw_conf, 2),
            'risk':         rec['risk'],
            'prescription': rec['prescription'],
            'urgency':      rec['urgency'],
            'chemical':     rec['chemical'],
            'bio_option':   rec['bio_option'],
            'timestamp':    datetime.now()
        })
        print("✅ Saved to Firebase!")
    except Exception as e:
        print(f"Firebase error: {e}")

# ─────────────────────────────────────
# INFESTATION FORECAST ENGINE
# ✅ FIX 2: Added 5-minute cooldown
# ─────────────────────────────────────
last_forecast_time = None

def generate_forecast():
    global last_forecast_time

    # ✅ Don't run more than once every 5 minutes
    now = datetime.now()
    if last_forecast_time is not None:
        elapsed = (now - last_forecast_time).total_seconds()
        if elapsed < 300:
            print(f"⏳ Forecast skipped — {int(300 - elapsed)}s remaining")
            return None
    last_forecast_time = now

    try:
        from datetime import timedelta
        cutoff = datetime.now() - timedelta(hours=24)

        sensor_docs = db.collection('sensor_logs') \
            .where('timestamp', '>=', cutoff) \
            .get()

        faw_docs = db.collection('faw_detections') \
            .where('timestamp', '>=', cutoff) \
            .get()

        if not sensor_docs:
            print("⚠️ Not enough data for forecast")
            return None

        soils      = []
        temps      = []
        humidities = []

        for doc in sensor_docs:
            d = doc.to_dict()
            soils.append(d.get('soil', 0))
            temps.append(d.get('temp', 0))
            humidities.append(d.get('humidity', 0))

        avg_soil     = sum(soils) / len(soils)
        avg_temp     = sum(temps) / len(temps)
        avg_humidity = sum(humidities) / len(humidities)
        max_temp     = max(temps)
        max_humidity = max(humidities)

        faw_count       = 0
        faw_larva_count = 0

        for doc in faw_docs:
            d = doc.to_dict()
            if d.get('faw_detected'):
                faw_count += 1
                cls = d.get('faw_class', '')
                if 'larva' in cls:
                    faw_larva_count += 1

        score = 0
        if avg_temp > 28:        score += 20
        if avg_humidity > 70:    score += 15
        if avg_soil > 65:        score += 10
        if avg_soil < 30:        score += 10
        if max_temp > 32:        score += 10
        if max_humidity > 85:    score += 10
        if faw_count > 0:        score += 15
        if faw_larva_count > 2:  score += 20
        if faw_count > 5:        score += 20
        score = min(score, 100)

        if score >= 75:
            forecast_level  = "VERY HIGH"
            forecast_msg    = "High probability of FAW outbreak in next 24hrs!"
            forecast_action = "Immediate field scouting. Prepare Prevathon® application."
            forecast_color  = "DANGER"
        elif score >= 55:
            forecast_level  = "HIGH"
            forecast_msg    = "Favorable conditions for FAW activity detected."
            forecast_action = "Apply preventive Bt spray. Increase monitoring."
            forecast_color  = "HIGH"
        elif score >= 35:
            forecast_level  = "MODERATE"
            forecast_msg    = "Some risk factors present. Monitor closely."
            forecast_action = "Daily field scouting recommended."
            forecast_color  = "LOW"
        else:
            forecast_level  = "LOW"
            forecast_msg    = "Conditions not favorable for FAW outbreak."
            forecast_action = "Continue routine weekly monitoring."
            forecast_color  = "NORMAL"

        forecast = {
            "forecast_level":     forecast_level,
            "forecast_score":     score,
            "forecast_msg":       forecast_msg,
            "forecast_action":    forecast_action,
            "forecast_color":     forecast_color,
            "avg_soil":           round(avg_soil, 1),
            "avg_temp":           round(avg_temp, 1),
            "avg_humidity":       round(avg_humidity, 1),
            "faw_detections_24h": faw_count,
            "forecast_time":      datetime.now().strftime("%Y-%m-%d %H:%M:%S")
        }

        db.collection('forecasts').add(forecast)
        print(f"📊 Forecast: {forecast_level} (score: {score}) — saved!")
        return forecast

    except Exception as e:
        print(f"Forecast error: {e}")
        return None

# ─────────────────────────────────────
# MQTT PUBLISHER
# ─────────────────────────────────────
mqtt_client = None

def publish_result(rec, soil, temp, humidity,
                   faw_detected, faw_class, faw_conf):
    if mqtt_client is None:
        return
    payload = json.dumps({
        "node_id":      "node_1",
        "soil":         soil,
        "temp":         temp,
        "humidity":     humidity,
        "faw_detected": faw_detected,
        "faw_class":    faw_class,
        "faw_conf":     round(faw_conf, 2),
        "risk":         rec["risk"],
        "prescription": rec["prescription"],
        "urgency":      rec["urgency"],
        "chemical":     rec["chemical"],
        "bio_option":   rec["bio_option"],
        "timestamp":    datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    })
    mqtt_client.publish(PUB_TOPIC, payload)
    print(f"📤 Published: {rec['risk']}")

# ─────────────────────────────────────
# MQTT SUBSCRIBER
# ─────────────────────────────────────
def on_message(client, userdata, msg):
    global sensor_data
    try:
        data = json.loads(msg.payload.decode())
        sensor_data["soil"]     = data.get("soil", 0)
        sensor_data["temp"]     = data.get("temp", 0.0)
        sensor_data["humidity"] = data.get("humidity", 0.0)
        print(f"📡 Sensor: soil={sensor_data['soil']}% "
              f"temp={sensor_data['temp']}°C "
              f"hum={sensor_data['humidity']}%")
    except Exception as e:
        print(f"MQTT error: {e}")

def on_connect(client, userdata, flags, rc):
    global mqtt_client
    if rc == 0:
        print("✅ MQTT Connected!")
        client.subscribe(SUB_TOPIC)
        mqtt_client = client
    else:
        print(f"MQTT failed: {rc}")

def start_mqtt():
    client = mqtt.Client()
    client.username_pw_set(USERNAME, PASSWORD)
    client.tls_set()
    client.on_connect = on_connect
    client.on_message = on_message
    client.connect(BROKER, PORT)
    client.loop_forever()

mqtt_thread = threading.Thread(target=start_mqtt, daemon=True)
mqtt_thread.start()

# ─────────────────────────────────────
# LOAD MODEL
# ─────────────────────────────────────
print("Loading FAW model...")
model = YOLO(MODEL_PATH)
print("✅ FAW model loaded!")

# ─────────────────────────────────────
# DETECTION SETTINGS
# ─────────────────────────────────────
FAW_ONLY = [
    'fall-armyworm-egg',
    'fall-armyworm-frass',
    'fall-armyworm-larva',
    'fall-armyworm-larval-damage',
]

CONFIDENCE     = 0.55
MIN_BOX_SIZE   = 60
CONFIRM_FRAMES = 3
SKIP_FRAMES    = 8

colors = {
    'fall-armyworm-larva':        (0, 0, 255),
    'fall-armyworm-egg':          (0, 165, 255),
    'fall-armyworm-frass':        (0, 255, 255),
    'fall-armyworm-larval-damage':(255, 0, 0),
}

counters         = {cls: 0 for cls in FAW_ONLY}
confirmed_cls    = {cls: False for cls in FAW_ONLY}
frame_count      = 0
last_annotated   = None
forecast_counter = 0
FORECAST_EVERY   = 600

# ─────────────────────────────────────
# MAIN DETECTION LOOP
# ─────────────────────────────────────
print("Starting BANTAY camera detection...")
print("Press Q to quit")

cap = cv2.VideoCapture(STREAM)
cap.set(cv2.CAP_PROP_FRAME_WIDTH, 480)
cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 360)
cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)

while cap.isOpened():
    ret, frame = cap.read()
    if not ret:
        # ✅ FIX 3: Auto reconnect on camera timeout
        print("⚠️ Camera disconnected! Reconnecting...")
        time.sleep(2)
        cap.release()
        cap = cv2.VideoCapture(STREAM)
        cap.set(cv2.CAP_PROP_FRAME_WIDTH, 480)
        cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 360)
        cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
        continue

    frame_count += 1

    if frame_count % SKIP_FRAMES == 0:

        small = cv2.resize(frame, (416, 320))
        frame_detections = {cls: [] for cls in FAW_ONLY}
        results = model(small, verbose=False, conf=CONFIDENCE)

        sx = frame.shape[1] / 416
        sy = frame.shape[0] / 320

        for r in results:
            for box in r.boxes:
                cls_id = int(box.cls[0])
                conf   = float(box.conf[0])
                label  = model.names[cls_id]

                if label not in FAW_ONLY:
                    continue

                x1, y1, x2, y2 = map(int, box.xyxy[0])
                x1, y1 = int(x1*sx), int(y1*sy)
                x2, y2 = int(x2*sx), int(y2*sy)

                if (x2-x1) < MIN_BOX_SIZE or (y2-y1) < MIN_BOX_SIZE:
                    continue

                frame_detections[label].append((conf, x1, y1, x2, y2))

        any_confirmed  = False
        best_faw_class = "none"
        best_faw_conf  = 0.0

        for cls in FAW_ONLY:
            if frame_detections[cls]:
                counters[cls] += 1
            else:
                counters[cls] = 0
                confirmed_cls[cls] = False

            if counters[cls] >= CONFIRM_FRAMES:
                confirmed_cls[cls] = True

            if confirmed_cls[cls]:
                any_confirmed = True
                for conf, x1, y1, x2, y2 in frame_detections[cls]:
                    color = colors.get(cls, (255, 255, 255))
                    cv2.rectangle(frame, (x1,y1), (x2,y2), color, 2)
                    cv2.putText(frame, f"{cls} {conf:.0%}",
                        (x1, y1-10),
                        cv2.FONT_HERSHEY_SIMPLEX,
                        0.5, color, 2)
                    if conf > best_faw_conf:
                        best_faw_class = cls
                        best_faw_conf  = conf

        rec = get_recommendation(
            sensor_data["soil"],
            sensor_data["temp"],
            sensor_data["humidity"],
            any_confirmed,
            best_faw_class,
            best_faw_conf
        )

        publish_result(
            rec,
            sensor_data["soil"],
            sensor_data["temp"],
            sensor_data["humidity"],
            any_confirmed,
            best_faw_class,
            best_faw_conf
        )

        if rec["risk"] in ["HIGH", "DANGER", "CRITICAL"]:
            send_telegram(
                rec,
                sensor_data["soil"],
                sensor_data["temp"],
                sensor_data["humidity"],
                best_faw_class,
                best_faw_conf
            )

        save_to_firebase(
            rec,
            sensor_data["soil"],
            sensor_data["temp"],
            sensor_data["humidity"],
            any_confirmed,
            best_faw_class,
            best_faw_conf
        )

        # Run forecast
        forecast_counter += 1
        if forecast_counter >= FORECAST_EVERY:
            forecast_counter = 0
            forecast = generate_forecast()
            if forecast and mqtt_client:
                mqtt_client.publish(
                    "bantay/node1/forecast",
                    json.dumps(forecast)
                )
                print("📤 Forecast published!")

        risk_colors = {
            "CRITICAL": (0, 0, 139),
            "LOW":      (0, 165, 255),
            "NORMAL":   (0, 200, 0),
            "MEDIUM":   (0, 165, 255),
            "HIGH":     (0, 165, 255),
            "DANGER":   (128, 0, 128)
        }
        rc = risk_colors.get(rec["risk"], (255,255,255))

        if any_confirmed:
            cv2.rectangle(frame, (0,0),
                (frame.shape[1], frame.shape[0]),
                (0,0,255), 3)
            cv2.putText(frame, "FAW DETECTED!",
                (10, 35), cv2.FONT_HERSHEY_SIMPLEX,
                0.9, (0,0,255), 2)
        else:
            cv2.putText(frame, "No FAW detected",
                (10, 35), cv2.FONT_HERSHEY_SIMPLEX,
                0.8, (0,200,0), 2)

        cv2.putText(frame, f"Risk: {rec['risk']}",
            (10, 65), cv2.FONT_HERSHEY_SIMPLEX,
            0.7, rc, 2)

        cv2.putText(frame,
            f"Soil:{sensor_data['soil']}% "
            f"Temp:{sensor_data['temp']}C "
            f"Hum:{sensor_data['humidity']}%",
            (10, 90), cv2.FONT_HERSHEY_SIMPLEX,
            0.45, (255,255,255), 1)

        last_annotated = frame.copy()

    else:
        if last_annotated is not None:
            cv2.imshow("BANTAY - FAW Detection", last_annotated)
        else:
            cv2.imshow("BANTAY - FAW Detection", frame)
        if cv2.waitKey(1) & 0xFF == ord('q'):
            break
        continue

    cv2.imshow("BANTAY - FAW Detection", frame)
    if cv2.waitKey(1) & 0xFF == ord('q'):
        break

cap.release()
cv2.destroyAllWindows()
print("BANTAY stopped!")