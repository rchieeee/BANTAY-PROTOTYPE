import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  Color getRiskColor(String risk) {
    switch (risk) {
      case 'CRITICAL': return const Color(0xFFB71C1C);
      case 'LOW':      return Colors.orange;
      case 'NORMAL':   return Colors.green;
      case 'HIGH':     return Colors.deepOrange;
      case 'DANGER':   return const Color(0xFF6A1B9A);
      default:         return Colors.grey;
    }
  }

  Color getForecastColor(String level) {
    switch (level) {
      case 'VERY HIGH': return const Color(0xFF6A1B9A);
      case 'HIGH':      return Colors.deepOrange;
      case 'MODERATE':  return Colors.orange;
      default:          return Colors.green;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F8E9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2E7D32),
        title: const Text('Detection History',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: DefaultTabController(
        length: 3,
        child: Column(
          children: [
            Container(
              color: const Color(0xFF2E7D32),
              child: const TabBar(
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white54,
                indicatorColor: Colors.white,
                tabs: [
                  Tab(text: 'FAW Detections'),
                  Tab(text: 'Sensor Logs'),
                  Tab(text: 'Forecasts'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [

                  // ── FAW DETECTIONS TAB ──
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('faw_detections')
                        .orderBy('timestamp', descending: true)
                        .limit(50)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return const Center(child: Text('No detections yet'));
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: snapshot.data!.docs.length,
                        itemBuilder: (context, index) {
                          final doc  = snapshot.data!.docs[index];
                          final data = doc.data() as Map<String, dynamic>;
                          final risk = data['risk'] ?? '--';
                          final ts   = data['timestamp'] as Timestamp?;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border(
                                  left: BorderSide(color: getRiskColor(risk), width: 4)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: getRiskColor(risk).withOpacity(0.15),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Text(risk,
                                                style: TextStyle(
                                                    color: getRiskColor(risk),
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12)),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              data['faw_class'] ?? '--',
                                              style: const TextStyle(fontWeight: FontWeight.w600),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(data['prescription'] ?? '--',
                                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 4),
                                      Text(
                                          ts != null ? ts.toDate().toString() : '--',
                                          style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${((data['faw_conf'] ?? 0) * 100).toStringAsFixed(0)}%',
                                  style: TextStyle(
                                      color: getRiskColor(risk),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),

                  // ── SENSOR LOGS TAB ──
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('sensor_logs')
                        .orderBy('timestamp', descending: true)
                        .limit(50)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(
                            child: Text('Error: ${snapshot.error}',
                                style: const TextStyle(color: Colors.red)));
                      }
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.sensors_off, size: 48, color: Colors.grey),
                              SizedBox(height: 12),
                              Text('No sensor logs yet',
                                  style: TextStyle(color: Colors.grey)),
                            ],
                          ),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: snapshot.data!.docs.length,
                        itemBuilder: (context, index) {
                          final doc  = snapshot.data!.docs[index];
                          final data = doc.data() as Map<String, dynamic>;
                          final ts   = data['timestamp'] as Timestamp?;
                          final dt   = ts?.toDate();

                          String timeStr = '--';
                          if (dt != null) {
                            final h = dt.hour.toString().padLeft(2, '0');
                            final m = dt.minute.toString().padLeft(2, '0');
                            final s = dt.second.toString().padLeft(2, '0');
                            timeStr =
                                '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}  $h:$m:$s';
                          }

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: const Border(
                                  left: BorderSide(color: Color(0xFF2E7D32), width: 4)),
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2))
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.sensors,
                                              size: 14, color: Color(0xFF2E7D32)),
                                          const SizedBox(width: 4),
                                          Text(data['node_id'] ?? '--',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13,
                                                  color: Color(0xFF2E7D32))),
                                        ],
                                      ),
                                      Text(timeStr,
                                          style: const TextStyle(
                                              fontSize: 11, color: Colors.grey)),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _sensorChip('🌱 Soil  ${data['soil'] ?? '--'}%', Colors.brown),
                                      _sensorChip(
                                          '🌡️ Temp  ${data['temp'] != null ? (data['temp'] as num).toStringAsFixed(1) : '--'}°C',
                                          Colors.orange),
                                      _sensorChip(
                                          '💧 Humidity  ${data['humidity'] != null ? (data['humidity'] as num).toStringAsFixed(1) : '--'}%',
                                          Colors.blue),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),

                  // ── FORECASTS TAB ──
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('forecasts')
                        .orderBy('forecast_time', descending: true)
                        .limit(30)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.trending_up, size: 48, color: Colors.grey),
                              SizedBox(height: 12),
                              Text('No forecasts yet',
                                  style: TextStyle(color: Colors.grey)),
                              SizedBox(height: 4),
                              Text('Run bantay_main.py to generate forecasts',
                                  style: TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: snapshot.data!.docs.length,
                        itemBuilder: (context, index) {
                          final data  = snapshot.data!.docs[index].data()
                              as Map<String, dynamic>;
                          final level = data['forecast_level'] ?? '--';
                          final score = (data['forecast_score'] as num?)?.toInt() ?? 0;
                          final time  = data['forecast_time'] ?? '--';
                          final color = getForecastColor(level);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border(left: BorderSide(color: color, width: 4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: color.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(level,
                                          style: TextStyle(
                                              color: color,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12)),
                                    ),
                                    const SizedBox(width: 8),
                                    Text('Score: $score/100',
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.grey)),
                                    const Spacer(),
                                    // Score bar
                                    SizedBox(
                                      width: 80,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: score / 100,
                                          minHeight: 6,
                                          backgroundColor: Colors.grey.shade200,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(color),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(data['forecast_msg'] ?? '--',
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.black87),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Wrap(
                                      spacing: 6,
                                      children: [
                                        _sensorChip(
                                            '🌱 ${data['avg_soil'] ?? '--'}%',
                                            Colors.brown),
                                        _sensorChip(
                                            '🌡️ ${data['avg_temp'] ?? '--'}°C',
                                            Colors.orange),
                                        _sensorChip(
                                            '🐛 ${data['faw_detections_24h'] ?? 0}x',
                                            Colors.red),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(time,
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),

                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sensorChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}