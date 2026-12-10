import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://votesecure-api-90g7.onrender.com');

void main() => runApp(const VoteSecureApp());

class VoteSecureApp extends StatelessWidget {
  const VoteSecureApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VoteSecure',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E), primary: const Color(0xFF102A43)),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFF4F7FB),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
    ),
    home: const AuthGate(),
  );
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool isRegister = false, busy = false, apiOnline = false, messageIsError = false;
  String? token, message;
  Map<String, dynamic>? voter;
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  @override
  void initState() { super.initState(); checkApi(); }
  @override
  void dispose() { nameController.dispose(); emailController.dispose(); passwordController.dispose(); super.dispose(); }

  Future<void> checkApi() async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/health')).timeout(const Duration(seconds: 20));
      if (mounted) setState(() => apiOnline = r.statusCode == 200);
    } catch (_) { if (mounted) setState(() => apiOnline = false); }
  }

  Future<void> submit() async {
    final email = emailController.text.trim(), password = passwordController.text, name = nameController.text.trim();
    if (email.isEmpty || password.length < 8 || (isRegister && name.length < 2)) {
      setState(() { message = isRegister ? 'Enter your name, email and a password of at least 8 characters.' : 'Enter your email and password (minimum 8 characters).'; messageIsError = true; });
      return;
    }
    setState(() { busy = true; message = null; });
    try {
      final endpoint = isRegister ? 'register' : 'login';
      final body = <String, dynamic>{'email': email, 'password': password, if (isRegister) 'full_name': name};
      final r = await http.post(Uri.parse('$apiBaseUrl/api/auth/$endpoint'), headers: {'Content-Type': 'application/json'}, body: jsonEncode(body)).timeout(const Duration(seconds: 30));
      final data = jsonDecode(r.body);
      if (r.statusCode == (isRegister ? 201 : 200)) {
        if (!mounted) return;
        setState(() { token = data['access_token'] as String; voter = Map<String, dynamic>.from(data['voter'] as Map); message = null; });
      } else {
        final detail = data is Map ? data['detail'] : null;
        throw Exception(detail?.toString() ?? 'Request failed (${r.statusCode}).');
      }
    } catch (e) {
      if (mounted) setState(() { message = e.toString().replaceFirst('Exception: ', ''); messageIsError = true; });
    } finally { if (mounted) setState(() => busy = false); }
  }

  void signOut() => setState(() { token = null; voter = null; passwordController.clear(); message = null; });

  @override
  Widget build(BuildContext context) {
    if (token != null && voter != null) return VoterHome(voter: voter!, onSignOut: signOut);
    return Scaffold(
      appBar: AppBar(backgroundColor: const Color(0xFF102A43), foregroundColor: Colors.white, title: const Row(children: [Icon(Icons.how_to_vote_rounded), SizedBox(width: 10), Text('VoteSecure', style: TextStyle(fontWeight: FontWeight.bold))])),
      body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 470),
        child: Card(child: Padding(padding: const EdgeInsets.all(26), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.verified_user_rounded, size: 48, color: Color(0xFF0F766E)),
          const SizedBox(height: 12),
          const Text('A safer way to participate', textAlign: TextAlign.center, style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Privacy-aware digital voting academic prototype', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 22),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(apiOnline ? Icons.cloud_done : Icons.cloud_off, color: apiOnline ? Colors.green : Colors.orange, size: 18),
            const SizedBox(width: 8), Text(apiOnline ? 'Backend connected' : 'Backend unavailable'),
            IconButton(tooltip: 'Check connection', onPressed: checkApi, icon: const Icon(Icons.refresh, size: 18)),
          ]),
          const SizedBox(height: 14),
          if (isRegister) ...[
            TextField(controller: nameController, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 14),
          ],
          TextField(controller: emailController, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.email_outlined))),
          const SizedBox(height: 14),
          TextField(controller: passwordController, obscureText: true, onSubmitted: (_) { if (!busy) submit(); }, decoration: const InputDecoration(labelText: 'Password', helperText: 'At least 8 characters', prefixIcon: Icon(Icons.lock_outline))),
          if (message != null) ...[const SizedBox(height: 14), Text(message!, style: TextStyle(color: messageIsError ? Colors.red.shade700 : Colors.green.shade700))],
          const SizedBox(height: 20),
          FilledButton(onPressed: busy ? null : submit, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E), padding: const EdgeInsets.symmetric(vertical: 15)), child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(isRegister ? 'Create account' : 'Sign in')),
          TextButton(onPressed: busy ? null : () => setState(() { isRegister = !isRegister; message = null; }), child: Text(isRegister ? 'Already registered? Sign in' : 'New voter? Create an account')),
          const Divider(height: 28),
          const Text('Demo notice: This prototype currently supports account registration and sign-in only. Election, ballot and vote-counting features are not yet enabled. Do not use for real elections.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54)),
        ]))),
      ))),
    );
  }
}

class VoterHome extends StatelessWidget {
  const VoterHome({super.key, required this.voter, required this.onSignOut});
  final Map<String, dynamic> voter;
  final VoidCallback onSignOut;
  @override
  Widget build(BuildContext context) {
    final name = voter['full_name']?.toString() ?? 'Voter';
    final email = voter['email']?.toString() ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('VoteSecure'), backgroundColor: const Color(0xFF102A43), foregroundColor: Colors.white, actions: [IconButton(tooltip: 'Sign out', onPressed: onSignOut, icon: const Icon(Icons.logout))]),
      body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(child: Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const CircleAvatar(radius: 28, backgroundColor: Color(0xFFE0F2F1), child: Icon(Icons.person, color: Color(0xFF0F766E), size: 30)),
          const SizedBox(height: 16),
          Text('Welcome, $name', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5), Text(email, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 14),
          const Chip(avatar: Icon(Icons.verified_user, size: 17, color: Colors.green), label: Text('Account authenticated')),
        ]))),
        const SizedBox(height: 16),
        const StatusCard(icon: Icons.fact_check_outlined, title: 'Voter account', detail: 'Your account is registered and authenticated.', state: 'Available'),
        const StatusCard(icon: Icons.how_to_vote_outlined, title: 'Election and ballot', detail: 'Election and candidate APIs are still under development.', state: 'Coming next'),
        const StatusCard(icon: Icons.receipt_long_outlined, title: 'Vote confirmation', detail: 'No ballot has been submitted. Voting is not enabled yet.', state: 'Not enabled'),
        const SizedBox(height: 14),
        const Text('VoteSecure academic prototype — not approved or intended for real-world elections.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54)),
      ])))),
    );
  }
}

class StatusCard extends StatelessWidget {
  const StatusCard({super.key, required this.icon, required this.title, required this.detail, required this.state});
  final IconData icon;
  final String title, detail, state;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      leading: Icon(icon, color: const Color(0xFF0F766E), size: 30),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(detail),
      trailing: Text(state, style: const TextStyle(fontSize: 11, color: Colors.black54)),
    ),
  );
}
