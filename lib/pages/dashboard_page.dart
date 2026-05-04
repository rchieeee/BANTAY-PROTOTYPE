import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'dart:convert';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final String broker        = '38883ad8f8524ff5ac2ce49ff2faf9a8.s1.eu.hivemq.cloud';
  final int    port          = 8883;
  final String username      = 'bantay_user';
  final String password      = 'Bantay_pass123';
  final String resultTopic   = 'bantay/node1/result';
  final String forecastTopic = 'bantay/node1/forecast';

  MqttServerClient? client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _mqttSub;

  int    soilPct      = 0;
  double temp         = 0.0;
  double humidity     = 0.0;
  bool   hasDHT       = false;
  bool   fawDetected  = false;
  String fawClass     = '--';
  double fawConf      = 0.0;
  String risk         = '--';
  String prescription = 'Waiting for data...';
  String urgency      = '--';
  String chemical     = '--';
  String bioOption    = '--';
  String timestamp    = '--';
  String status       = 'Connecting...';
  String soilStatus   = '--';
  Color  soilColor    = Colors.grey;
  List<int> history   = [];
  String lastUpdated  = '--';
  bool   connected    = false;

  // Forecast
  String forecastLevel  = '--';
  int    forecastScore  = 0;
  String forecastMsg    = 'Waiting for forecast data...';
  String forecastAction = '--';
  String forecastColor  = '--';
  String forecastTime   = '--';
  int    fawCount24h    = 0;

  @override
  void initState() {
    super.initState();
    connectMQTT();
    loadLatestForecast();
  }

  // ✅ Load latest forecast from Firebase on app open
  void loadLatestForecast() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('forecasts')
          .orderBy('forecast_time', descending: true)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final data = snapshot.docs.first.data();
        if (!mounted) return;
        setState(() {
          forecastLevel  = data['forecast_level'] ?? '--';
          forecastScore  = (data['forecast_score'] as num?)?.toInt() ?? 0;
          forecastMsg    = data['forecast_msg'] ?? '--';
          forecastAction = data['forecast_action'] ?? '--';
          forecastColor  = data['forecast_color'] ?? '--';
          forecastTime   = data['forecast_time'] ?? '--';
          fawCount24h    = (data['faw_detections_24h'] as num?)?.toInt() ?? 0;
        });
        print("✅ Latest forecast loaded from Firebase!");
      }
    } catch (e) {
      print("Forecast load error: $e");
    }
  }

  Future<void> connectMQTT() async {
    client = MqttServerClient.withPort(broker, 'bantay_flutter', port);
    client!.secure = true;
    client!.keepAlivePeriod = 60;
    client!.onDisconnected = onDisconnected;
    client!.onConnected = onConnected;
    client!.logging(on: false);

    final connMessage = MqttConnectMessage()
        .withClientIdentifier('bantay_flutter')
        .authenticateAs(username, password)
        .startClean();
    client!.connectionMessage = connMessage;

    try {
      if (mounted) setState(() => status = 'Connecting to HiveMQ...');
      await client!.connect();
    } catch (e) {
      if (mounted) setState(() => status = 'Connection failed: $e');
      client!.disconnect();
      return;
    }

    if (client!.connectionStatus!.state == MqttConnectionState.connected) {
      client!.subscribe(resultTopic, MqttQos.atLeastOnce);
      client!.subscribe(forecastTopic, MqttQos.atLeastOnce);
      _mqttSub = client!.updates!.listen(onMessage);
    }
  }

  void onConnected() {
    if (!mounted) return;
    setState(() {
      status    = 'Connected to HiveMQ ✓';
      connected = true;
    });
  }

  void onDisconnected() {
    if (!mounted) return;
    setState(() {
      status    = 'Disconnected!';
      connected = false;
    });
  }

  Color getRiskColor(String r) {
    switch (r) {
      case 'CRITICAL': return const Color(0xFFB71C1C);
      case 'LOW':      return Colors.orange;
      case 'NORMAL':   return Colors.green;
      case 'MEDIUM':   return Colors.orange;
      case 'HIGH':     return Colors.deepOrange;
      case 'DANGER':   return const Color(0xFF6A1B9A);
      default:         return Colors.grey;
    }
  }

  void onMessage(List<MqttReceivedMessage<MqttMessage>> messages) {
    final msg     = messages[0].payload as MqttPublishMessage;
    final payload = MqttPublishPayload
        .bytesToStringAsString(msg.payload.message);

    try {
      // Handle forecast topic
      if (messages[0].topic == forecastTopic) {
        final fData = jsonDecode(payload);
        if (!mounted) return;
        setState(() {
          forecastLevel  = fData['forecast_level'] ?? '--';
          forecastScore  = (fData['forecast_score'] as num?)?.toInt() ?? 0;
          forecastMsg    = fData['forecast_msg'] ?? '--';
          forecastAction = fData['forecast_action'] ?? '--';
          forecastColor  = fData['forecast_color'] ?? '--';
          forecastTime   = fData['forecast_time'] ?? '--';
          fawCount24h    = (fData['faw_detections_24h'] as num?)?.toInt() ?? 0;
        });
        return;
      }

      // Handle result topic
      final data = jsonDecode(payload);
      final now  = TimeOfDay.now();

      if (!mounted) return;
      setState(() {
        soilPct     = (data['soil'] as num).toInt();
        lastUpdated = '${now.hour}:${now.minute.toString().padLeft(2, '0')}';

        if (data.containsKey('temp')) {
          temp     = (data['temp'] as num).toDouble();
          humidity = (data['humidity'] as num).toDouble();
          hasDHT   = true;
        }

        fawDetected  = data['faw_detected'] ?? false;
        fawClass     = data['faw_class'] ?? '--';
        fawConf      = (data['faw_conf'] as num?)?.toDouble() ?? 0.0;
        risk         = data['risk'] ?? '--';
        prescription = data['prescription'] ?? '--';
        urgency      = data['urgency'] ?? '--';
        chemical     = data['chemical'] ?? '--';
        bioOption    = data['bio_option'] ?? '--';
        timestamp    = data['timestamp'] ?? '--';

        soilColor = getRiskColor(risk);
        if (soilPct <= 20) {
          soilStatus = 'CRITICAL';
        } else if (soilPct <= 40) {
          soilStatus = 'LOW';
        } else if (soilPct <= 65) {
          soilStatus = 'NORMAL';
        } else if (soilPct <= 80) {
          soilStatus = 'HIGH';
        } else {
          soilStatus = 'DANGER';
        }

        history.add(soilPct);
        if (history.length > 10) history.removeAt(0);
      });
    } catch (e) {
      debugPrint('Parse error: $e');
    }
  }

  @override
  void dispose() {
    _mqttSub?.cancel();
    client?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F8E9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2E7D32),
        title: const Text(
          'BANTAY — Field Monitor',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Icon(
              connected ? Icons.wifi : Icons.wifi_off,
              color: connected ? Colors.greenAccent : Colors.redAccent,
            ),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [

            // Connection status
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: connected ? Colors.green.shade50 : Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: connected ? Colors.green : Colors.red),
              ),
              child: Row(
                children: [
                  Icon(
                    connected ? Icons.check_circle : Icons.error,
                    color: connected ? Colors.green : Colors.red,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(status,
                        style: TextStyle(
                            color: connected ? Colors.green : Colors.red,
                            fontWeight: FontWeight.w600)),
                  ),
                  Text(lastUpdated,
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Risk level card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: getRiskColor(risk),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: getRiskColor(risk).withOpacity(0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Column(
                children: [
                  const Text('OVERALL RISK LEVEL',
                      style: TextStyle(
                          color: Colors.white70, fontSize: 12, letterSpacing: 2)),
                  const SizedBox(height: 8),
                  Text(risk,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 48,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(timestamp,
                      style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Sensor cards
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)],
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.grass, color: Colors.brown, size: 28),
                        const SizedBox(height: 6),
                        Text('$soilPct%',
                            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: soilColor)),
                        Text(soilStatus,
                            style: TextStyle(color: soilColor, fontSize: 11, fontWeight: FontWeight.w600)),
                        const Text('Soil Moisture',
                            style: TextStyle(color: Colors.grey, fontSize: 11)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (hasDHT)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)],
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.thermostat, color: Colors.orange, size: 28),
                          const SizedBox(height: 6),
                          Text('${temp.toStringAsFixed(1)}°C',
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.orange)),
                          const Text('Temperature',
                              style: TextStyle(color: Colors.grey, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                if (hasDHT)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)],
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.water_drop, color: Colors.blue, size: 28),
                          const SizedBox(height: 6),
                          Text('${humidity.toStringAsFixed(1)}%',
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.blue)),
                          const Text('Humidity',
                              style: TextStyle(color: Colors.grey, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // FAW detection card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: fawDetected ? Colors.red.shade50 : Colors.green.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: fawDetected ? Colors.red : Colors.green),
              ),
              child: Row(
                children: [
                  Icon(
                    fawDetected ? Icons.bug_report : Icons.check_circle,
                    color: fawDetected ? Colors.red : Colors.green,
                    size: 36,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fawDetected ? 'FAW DETECTED!' : 'No FAW Detected',
                          style: TextStyle(
                              color: fawDetected ? Colors.red : Colors.green,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                        if (fawDetected) ...[
                          Text('Class: $fawClass',
                              style: const TextStyle(fontSize: 12, color: Colors.red)),
                          Text('Confidence: ${(fawConf * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(fontSize: 12, color: Colors.red)),
                        ] else
                          const Text('Field is clear',
                              style: TextStyle(fontSize: 12, color: Colors.green)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Prescription card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.medical_services, color: Color(0xFF2E7D32)),
                      const SizedBox(width: 8),
                      const Text('Prescription',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 4),
                  _recRow(Icons.info_outline, 'Assessment', prescription, Colors.blueGrey),
                  const SizedBox(height: 8),
                  _recRow(Icons.access_time, 'Urgency', urgency,
                      urgency.contains('immediate') || urgency.contains('24')
                          ? Colors.red : Colors.orange),
                  const SizedBox(height: 8),
                  _recRow(Icons.science, 'Chemical Treatment', chemical, Colors.purple),
                  const SizedBox(height: 8),
                  _recRow(Icons.eco, 'Bio-option', bioOption, Colors.green),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── FORECAST CARD ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.trending_up, color: Color(0xFF2E7D32)),
                      const SizedBox(width: 8),
                      const Text('24-Hour FAW Forecast',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: getRiskColor(forecastColor).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(forecastLevel,
                            style: TextStyle(
                                color: getRiskColor(forecastColor),
                                fontWeight: FontWeight.bold,
                                fontSize: 16)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Risk Score: $forecastScore / 100',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: forecastScore / 100,
                                minHeight: 8,
                                backgroundColor: Colors.grey.shade200,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    getRiskColor(forecastColor)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(forecastMsg,
                        style: const TextStyle(fontSize: 13, color: Colors.black87)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.recommend, color: Colors.green, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(forecastAction,
                            style: const TextStyle(fontSize: 12, color: Colors.green)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('FAW detected (24h): $fawCount24h times',
                          style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      Text('Updated: $forecastTime',
                          style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Soil progress bar
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Soil Moisture Level',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: soilPct / 100,
                      minHeight: 20,
                      backgroundColor: Colors.grey.shade200,
                      valueColor: AlwaysStoppedAnimation<Color>(soilColor),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _legendDot(const Color(0xFFB71C1C), 'CRITICAL'),
                      _legendDot(Colors.orange, 'LOW'),
                      _legendDot(Colors.green, 'NORMAL'),
                      _legendDot(Colors.blue, 'HIGH'),
                      _legendDot(const Color(0xFF6A1B9A), 'DANGER'),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // History
            if (history.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Last 10 Soil Readings',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: history.reversed.map((val) {
                        Color c;
                        if (val <= 20) c = const Color(0xFFB71C1C);
                        else if (val <= 40) c = Colors.orange;
                        else if (val <= 65) c = Colors.green;
                        else if (val <= 80) c = Colors.blue;
                        else c = const Color(0xFF6A1B9A);
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: c.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text('$val%',
                              style: TextStyle(color: c, fontWeight: FontWeight.bold)),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _recRow(IconData icon, String label, String value, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
              Text(value,
                  style: const TextStyle(fontSize: 13, color: Colors.black87)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 3),
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey)),
      ],
    );
  }
}