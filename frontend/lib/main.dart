import 'package:flutter/material.dart';

void main() {
  runApp(const VoteSecureApp());
}

class VoteSecureApp extends StatelessWidget {
  const VoteSecureApp({super.key});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF102A43);
    const teal = Color(0xFF0F766E);

    return MaterialApp(
      title: 'VoteSecure',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: teal,
          primary: navy,
          secondary: teal,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('VoteSecure'),
        backgroundColor: const Color(0xFF102A43),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Secure participation starts here.',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'A privacy-aware voting prototype for academic demonstration.',
          ),
          const SizedBox(height: 24),
          _FeatureTile(
            icon: Icons.verified_user_outlined,
            title: 'Voter verification',
            subtitle: 'KYC and verification workflow',
            status: 'Planned',
          ),
          _FeatureTile(
            icon: Icons.how_to_vote_outlined,
            title: 'Elections',
            subtitle: 'Browse eligible Panchayat and State elections',
            status: 'Planned',
          ),
          _FeatureTile(
            icon: Icons.receipt_long_outlined,
            title: 'Vote receipt',
            subtitle: 'View a confirmation after a test vote',
            status: 'Planned',
          ),
          const SizedBox(height: 20),
          const Text(
            'Development prototype only. Do not use for real elections.',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.status,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String status;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, size: 30),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: Text(
          status,
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
      ),
    );
  }
}
