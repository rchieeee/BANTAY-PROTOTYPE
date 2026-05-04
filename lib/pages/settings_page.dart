import 'package:flutter/material.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F8E9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2E7D32),
        title: const Text('Settings',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [

          // App info card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF2E7D32),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              children: [
                Icon(Icons.shield, color: Colors.white, size: 50),
                SizedBox(height: 8),
                Text('BANTAY',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 4)),
                SizedBox(height: 4),
                Text('IoT · AI · CORN PROTECTION',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        letterSpacing: 2)),
                SizedBox(height: 8),
                Text('Version 1.0.0 — Prototype',
                    style: TextStyle(
                        color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // System info
          _settingsSection('System Info', [
            _settingsItem(Icons.cloud, 'MQTT Broker',
                '38883ad8f...hivemq.cloud', Colors.blue),
            _settingsItem(Icons.storage, 'Database',
                'Firebase Firestore', Colors.orange),
            _settingsItem(Icons.smart_toy, 'AI Model',
                'YOLOv8s — FAW Detection v4', Colors.purple),
            _settingsItem(Icons.sensors, 'Node',
                'Node 1 — ESP32-S3', Colors.green),
          ]),

          const SizedBox(height: 16),

          // Detection settings
          _settingsSection('Detection Settings', [
            _settingsItem(Icons.speed, 'Confidence Threshold',
                '55% minimum', Colors.teal),
            _settingsItem(Icons.timer, 'Confirm Frames',
                '3 consecutive frames', Colors.indigo),
            _settingsItem(Icons.crop_square, 'Min Box Size',
                '60x60 pixels', Colors.brown),
          ]),

          const SizedBox(height: 16),

          // Alert settings
          _settingsSection('Alert Settings', [
            _settingsItem(Icons.telegram, 'Telegram Alerts',
                'Enabled for HIGH/DANGER/CRITICAL', Colors.blue),
            _settingsItem(Icons.notifications, 'Alert Cooldown',
                '60 seconds between alerts', Colors.orange),
          ]),

          const SizedBox(height: 16),

          // About
          _settingsSection('About', [
            _settingsItem(Icons.school, 'Capstone Project',
                'BS Information Technology', Colors.green),
            _settingsItem(Icons.location_on, 'Target Area',
                'Davao Region Corn Farms', Colors.red),
            _settingsItem(Icons.bug_report, 'Target Pest',
                'Fall Armyworm (FAW)', Colors.brown),
          ]),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _settingsSection(String title, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Color(0xFF2E7D32))),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(children: items),
        ),
      ],
    );
  }

  Widget _settingsItem(
      IconData icon, String title, String subtitle, Color color) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title,
          style: const TextStyle(
              fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(subtitle,
          style: const TextStyle(fontSize: 12, color: Colors.grey)),
    );
  }
}