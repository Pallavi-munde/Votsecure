import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    if (token != null && voter != null) return VoterHome(voter: voter!, token: token!, onSignOut: signOut);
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
          const Text('Demo notice: This academic prototype supports account access, simulated KYC/OTP, eligibility, one demo ballot, receipt verification and closed-election tallies. It is not approved for real elections.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54)),
        ]))),
      ))),
    );
  }
}

class VoterHome extends StatefulWidget {
  const VoterHome({super.key, required this.voter, required this.token, required this.onSignOut});
  final Map<String, dynamic> voter;
  final String token;
  final VoidCallback onSignOut;
  @override
  State<VoterHome> createState() => _VoterHomeState();
}

class _VoterHomeState extends State<VoterHome> {
  final referenceController = TextEditingController();
  final regionController = TextEditingController();
  final receiptController = TextEditingController();
  String? lastReceipt;
  Map<String, dynamic>? receiptStatus;
  final Map<int, Map<String, dynamic>> eligibilityByElection = {};
  final Map<int, int> selectedCandidateByElection = {};
  final Map<int, Map<String, dynamic>> resultsByElection = {};
  final otpController = TextEditingController();
  bool busy = false;
  String kycStatus = 'Loading';
  bool otpVerified = false;
  bool electionsLoading = false;
  bool isAdmin = false;
  List<Map<String, dynamic>> adminElections = [];
  Map<String, dynamic>? adminReport;
  Map<String, dynamic>? adminActivity;
  List<Map<String, dynamic>> auditEvents = [];
  int? selectedAdminElectionId;
  final adminTitle = TextEditingController();
  final adminRegion = TextEditingController();
  final adminDescription = TextEditingController();
  final adminCandidateName = TextEditingController();
  final adminCandidateParty = TextEditingController();
  final adminCandidateSymbol = TextEditingController();
  final adminCandidateManifesto = TextEditingController();
  List<Map<String, dynamic>> elections = [];
  final Map<int, List<Map<String, dynamic>>> candidatesByElection = {};
  String? demoOtp;
  String? message;
  bool messageIsError = false;

  @override
  void initState() { super.initState(); loadStatus(); loadElections(); loadAdminAccess(); }
  @override
  void dispose() { referenceController.dispose(); regionController.dispose(); receiptController.dispose(); otpController.dispose(); adminTitle.dispose(); adminRegion.dispose(); adminDescription.dispose(); adminCandidateName.dispose(); adminCandidateParty.dispose(); adminCandidateSymbol.dispose(); adminCandidateManifesto.dispose(); super.dispose(); }

  Map<String, String> get headers => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer ${widget.token}',
  };

  Future<void> loadStatus() async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/verification/status'), headers: headers).timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (r.statusCode == 200 && mounted) {
        setState(() {
          kycStatus = data['kyc_status']?.toString() ?? 'not_submitted';
          otpVerified = data['otp_verified'] == true;
          if ((data['region'] ?? '').toString().isNotEmpty) regionController.text = data['region'].toString();
        });
      }
    } catch (_) { if (mounted) setState(() => message = 'Could not load verification status.'); }
  }

  Future<void> loadAdminAccess() async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/admin/access'), headers: headers).timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body);
        if (mounted) setState(() => isAdmin = data['is_admin'] == true);
        if (data['is_admin'] == true) { loadAdminElections(); loadAdminReports(); }
      }
    } catch (_) {}
  }

  Future<void> loadAdminReports() async {
    try {
      final responses = await Future.wait([
        http.get(Uri.parse('$apiBaseUrl/api/admin/reports/overview'), headers: headers).timeout(const Duration(seconds: 25)),
        http.get(Uri.parse('$apiBaseUrl/api/admin/reports/audit?limit=20'), headers: headers).timeout(const Duration(seconds: 25)),
        http.get(Uri.parse('$apiBaseUrl/api/admin/reports/activity'), headers: headers).timeout(const Duration(seconds: 25)),
      ]);
      if (responses[0].statusCode == 200 && responses[1].statusCode == 200 && responses[2].statusCode == 200 && mounted) {
        final report = jsonDecode(responses[0].body);
        final audit = jsonDecode(responses[1].body);
        final activity = jsonDecode(responses[2].body);
        setState(() {
          adminReport = Map<String, dynamic>.from(report as Map);
          adminActivity = Map<String, dynamic>.from(activity as Map);
          auditEvents = (audit['events'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> copyElectionCsv(int id) async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/admin/reports/elections/$id.csv'), headers: headers).timeout(const Duration(seconds: 25));
      if (r.statusCode != 200) throw Exception('Could not generate report (' + r.statusCode.toString() + ').');
      await Clipboard.setData(ClipboardData(text: r.body));
      if (mounted) setState(() { message = 'Election CSV report copied. Paste it into a .csv file or spreadsheet.'; messageIsError = false; });
    } catch (e) {
      if (mounted) setState(() { message = e.toString().replaceFirst('Exception: ', ''); messageIsError = true; });
    }
  }
  Future<void> loadAdminElections() async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/admin/elections'), headers: headers).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode == 200 && mounted) {
        setState(() {
          adminElections = (data['elections'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          final draftIds = adminElections.where((e) => e['status'] == 'draft').map((e) => e['id'] as int).toSet();
          if (selectedAdminElectionId == null || !draftIds.contains(selectedAdminElectionId)) {
            selectedAdminElectionId = draftIds.isEmpty ? null : draftIds.first;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> createAdminElection() async {
    if (adminTitle.text.trim().length < 3 || adminRegion.text.trim().length < 2) {
      setState(() { message = 'Enter an election title and region.'; messageIsError = true; });
      return;
    }
    await perform(() async {
      final r = await http.post(Uri.parse('$apiBaseUrl/api/admin/elections'), headers: headers, body: jsonEncode({
        'title': adminTitle.text.trim(), 'region': adminRegion.text.trim(),
        'description': adminDescription.text.trim(), 'election_type': 'local',
      })).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 201) throw Exception(data['detail'] ?? 'Could not create election.');
      setState(() { selectedAdminElectionId = data['id'] as int; adminTitle.clear(); adminRegion.clear(); adminDescription.clear(); message = 'Draft election created.'; messageIsError = false; });
      await loadAdminElections();
    });
  }

  Future<void> addAdminCandidate() async {
    if (selectedAdminElectionId == null || adminCandidateName.text.trim().length < 2 || adminCandidateParty.text.trim().length < 2 || adminCandidateSymbol.text.trim().isEmpty) {
      setState(() { message = 'Select a draft election and enter candidate name, party and symbol.'; messageIsError = true; });
      return;
    }
    await perform(() async {
      final r = await http.post(Uri.parse('$apiBaseUrl/api/admin/elections/$selectedAdminElectionId/candidates'), headers: headers, body: jsonEncode({
        'full_name': adminCandidateName.text.trim(), 'party_name': adminCandidateParty.text.trim(),
        'symbol': adminCandidateSymbol.text.trim(), 'manifesto': adminCandidateManifesto.text.trim(),
      })).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 201) throw Exception(data['detail'] ?? 'Could not add candidate.');
      setState(() { adminCandidateName.clear(); adminCandidateParty.clear(); adminCandidateSymbol.clear(); adminCandidateManifesto.clear(); message = 'Candidate added to draft election.'; messageIsError = false; });
      await loadAdminElections();
    });
  }

  Future<void> publishAdminElection(int id) async {
    await perform(() async {
      final r = await http.patch(Uri.parse('$apiBaseUrl/api/admin/elections/$id'), headers: headers, body: jsonEncode({'status': 'published'})).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'Could not publish election.');
      setState(() { message = 'Election published and visible to voters.'; messageIsError = false; });
      await loadAdminElections();
      await loadElections();
    });
  }

  Future<void> closeAdminElection(int id) async {
    await perform(() async {
      final r = await http.patch(Uri.parse('$apiBaseUrl/api/admin/elections/$id'), headers: headers, body: jsonEncode({'status': 'closed'})).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'Could not close election.');
      setState(() { message = 'Election closed. Final results are now visible to voters.'; messageIsError = false; });
      await loadAdminElections();
      await loadElections();
    });
  }

  Widget buildAdminSection() {
    if (!isAdmin) return const SizedBox.shrink();
    final drafts = adminElections.where((e) => e['status'] == 'draft').toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Administrator · Election management', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const Text('Create a draft, add at least two candidates, then publish it for voter browsing.', style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 14),
          TextField(controller: adminTitle, decoration: const InputDecoration(labelText: 'Election title')),
          const SizedBox(height: 10),
          TextField(controller: adminRegion, decoration: const InputDecoration(labelText: 'Region / constituency')),
          const SizedBox(height: 10),
          TextField(controller: adminDescription, maxLines: 2, decoration: const InputDecoration(labelText: 'Description (optional)')),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: busy ? null : createAdminElection, child: const Text('Create draft election')),
          const Divider(height: 28),
          const Text('Add candidate to draft', style: TextStyle(fontWeight: FontWeight.bold)),
          DropdownButtonFormField<int>(
            value: selectedAdminElectionId,
            decoration: const InputDecoration(labelText: 'Select draft election'),
            items: drafts.map((e) => DropdownMenuItem<int>(value: e['id'] as int, child: Text(e['title'].toString(), overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (value) => setState(() => selectedAdminElectionId = value),
          ),
          const SizedBox(height: 10),
          TextField(controller: adminCandidateName, decoration: const InputDecoration(labelText: 'Candidate full name')),
          const SizedBox(height: 10),
          TextField(controller: adminCandidateParty, decoration: const InputDecoration(labelText: 'Party / group')),
          const SizedBox(height: 10),
          TextField(controller: adminCandidateSymbol, decoration: const InputDecoration(labelText: 'Election symbol')),
          const SizedBox(height: 10),
          TextField(controller: adminCandidateManifesto, maxLines: 2, decoration: const InputDecoration(labelText: 'Manifesto (optional)')),
          const SizedBox(height: 10),
          FilledButton(onPressed: busy || selectedAdminElectionId == null ? null : addAdminCandidate, child: const Text('Add candidate')),
          const Divider(height: 28),
          ...adminElections.map((e) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e['title'].toString()),
            subtitle: Text('${e['region']} · ${e['candidate_count']} candidates · ${e['status']}'),
            trailing: e['status'] == 'draft'
                ? TextButton(onPressed: busy ? null : () => publishAdminElection(e['id'] as int), child: const Text('Publish'))
                : e['status'] == 'published'
                    ? TextButton(onPressed: busy ? null : () => closeAdminElection(e['id'] as int), child: const Text('Close'))
                    : const Icon(Icons.check_circle_outline, color: Colors.green),
          )),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () { loadAdminElections(); loadAdminReports(); }, icon: const Icon(Icons.refresh), label: const Text('Refresh'))),
          const Divider(height: 30),
          const Text('Voter activity · privacy-preserving aggregates', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Text('Monitoring shows totals and election-level participation only. It does not reveal voter identities or candidate choices.', style: TextStyle(color: Colors.black54)),
          if (adminActivity != null) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _reportMetric('Registered accounts', adminActivity!['registered_accounts']),
              _reportMetric('KYC submitted', adminActivity!['kyc_submitted_accounts']),
              _reportMetric('OTP verified', adminActivity!['otp_verified_accounts']),
            ]),
            ...(adminActivity!['participation_by_election'] as List).map((raw) {
              final item = Map<String, dynamic>.from(raw as Map);
              return ListTile(dense: true, contentPadding: EdgeInsets.zero,
                title: Text(item['election_title'].toString()),
                subtitle: Text('Status: ${item['status']} · Region-verified: ${item['verified_voters_in_region']} · Participated: ${item['authorized_participants']} · Not yet participated: ${item['not_yet_authorized']}'),
                trailing: Text('${item['ballot_count']} ballots'),
              );
            }),
            Text(adminActivity!['privacy_note'].toString(), style: const TextStyle(fontSize: 11, color: Colors.black54)),
          ] else const Text('Activity metrics are loading. Use Refresh to try again.', style: TextStyle(color: Colors.black54)),
          const Divider(height: 30),
          const Text('Admin reports & audit trail', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          if (adminReport != null) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _reportMetric('Elections', adminReport!['election_count']),
              _reportMetric('Published', adminReport!['published_count']),
              _reportMetric('Closed', adminReport!['closed_count']),
              _reportMetric('Total ballots', adminReport!['total_ballots']),
            ]),
            const SizedBox(height: 12),
            ...(adminReport!['elections'] as List).map((raw) {
              final item = Map<String, dynamic>.from(raw as Map);
              return ListTile(contentPadding: EdgeInsets.zero,
                title: Text(item['title'].toString()),
                subtitle: Text(item['status'].toString() + ' · ' + item['ballot_count'].toString() + ' ballots · ' + item['candidate_count'].toString() + ' candidates · ' + item['region'].toString()),
                trailing: IconButton(tooltip: 'Copy CSV report', onPressed: busy ? null : () => copyElectionCsv(item['id'] as int), icon: const Icon(Icons.file_download_outlined)),
              );
            }),
          ] else const Text('Reports are loading. Use Refresh to try again.', style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 8),
          const Text('Recent admin activity', style: TextStyle(fontWeight: FontWeight.bold)),
          if (auditEvents.isEmpty) const Text('No admin activity recorded yet.', style: TextStyle(color: Colors.black54))
          else ...auditEvents.take(8).map((event) => ListTile(dense: true, contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history, size: 18), title: Text(event['action'].toString()),
            subtitle: Text(event['detail'].toString()),
            trailing: Text(event['created_at'].toString().replaceFirst('T', ' ').split('.').first, style: const TextStyle(fontSize: 10)),
          )),
        ]),
      ),
    );
  }

  Future<void> loadElections() async {
    setState(() => electionsLoading = true);
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/elections'), headers: headers).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'Could not load elections.');
      if (mounted) setState(() => elections = (data['elections'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (e) {
      if (mounted) setState(() => message = 'Election list: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally { if (mounted) setState(() => electionsLoading = false); }
  }

  Future<void> loadEligibility(int electionId) async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/voting/elections/$electionId/eligibility'), headers: headers).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'Could not check eligibility.');
      if (mounted) setState(() => eligibilityByElection[electionId] = Map<String, dynamic>.from(data as Map));
    } catch (e) {
      if (mounted) setState(() => message = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> castDemoBallot(int electionId) async {
    final candidateId = selectedCandidateByElection[electionId];
    if (candidateId == null) {
      setState(() { message = 'Select one candidate before submitting.'; messageIsError = true; });
      return;
    }
    await perform(() async {
      final r = await http.post(
        Uri.parse('$apiBaseUrl/api/voting/elections/$electionId/ballot'),
        headers: headers,
        body: jsonEncode({'candidate_id': candidateId}),
      ).timeout(const Duration(seconds: 30));
      final data = jsonDecode(r.body);
      if (r.statusCode != 201) throw Exception(data['detail'] ?? 'Ballot submission failed.');
      setState(() {
        lastReceipt = data['receipt_code']?.toString();
        receiptController.text = lastReceipt ?? '';
        receiptStatus = null;
        message = 'Your demo ballot was accepted. Save the receipt code now.';
        messageIsError = false;
      });
      await loadEligibility(electionId);
      await loadElections();
    });
  }

  Future<void> checkReceipt() async {
    final code = receiptController.text.trim();
    if (code.length < 30) {
      setState(() { message = 'Paste the complete receipt code.'; messageIsError = true; });
      return;
    }
    await perform(() async {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/voting/receipts/${Uri.encodeComponent(code)}')).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'Receipt not found.');
      setState(() { receiptStatus = Map<String, dynamic>.from(data as Map); message = 'Receipt verified: ballot accepted.'; messageIsError = false; });
    });
  }

  Future<void> loadResults(int electionId) async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/voting/elections/$electionId/results'), headers: headers).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode == 200 && mounted) setState(() => resultsByElection[electionId] = Map<String, dynamic>.from(data as Map));
    } catch (_) {}
  }

  Future<void> loadCandidates(int electionId) async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl/api/elections/$electionId/candidates'), headers: headers).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'Could not load candidates.');
      if (mounted) setState(() => candidatesByElection[electionId] = (data['candidates'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (e) {
      if (mounted) setState(() => message = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Widget buildElectionSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('Published elections', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
            IconButton(tooltip: 'Refresh elections', onPressed: electionsLoading ? null : loadElections, icon: const Icon(Icons.refresh)),
          ]),
          const Text('Browse election information and candidate profiles. This screen does not cast a vote.', style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 10),
          if (electionsLoading) const Center(child: Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator())),
          if (!electionsLoading && elections.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No published elections yet. An authorised administrator must publish an election.')),
          ...elections.map((e) {
            final id = e['id'] as int;
            final candidates = candidatesByElection[id] ?? [];
            return Card(
              margin: const EdgeInsets.only(top: 8),
              child: ExpansionTile(
                onExpansionChanged: (expanded) {
                  if (expanded) {
                    if (!candidatesByElection.containsKey(id)) loadCandidates(id);
                    if (!eligibilityByElection.containsKey(id) && e['status'] == 'published') loadEligibility(id);
                    if (e['status'] == 'closed' && !resultsByElection.containsKey(id)) loadResults(id);
                  }
                },
                leading: const Icon(Icons.how_to_vote_outlined, color: Color(0xFF0F766E)),
                title: Text(e['title']?.toString() ?? 'Election', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${e['region'] ?? ''} · ${e['election_type'] ?? 'local'} · ${e['candidate_count'] ?? 0} candidates'),
                children: [
                  if (!candidatesByElection.containsKey(id)) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()),
                  if (candidatesByElection.containsKey(id) && candidates.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No candidate profiles available.')),
                  ...candidates.map((candidate) => ListTile(
                    leading: CircleAvatar(child: Text((candidate['symbol']?.toString().isNotEmpty ?? false) ? candidate['symbol'].toString().substring(0, 1).toUpperCase() : '•')),
                    title: Text(candidate['full_name']?.toString() ?? 'Candidate'),
                    subtitle: Text('${candidate['party_name'] ?? ''} · Symbol: ${candidate['symbol'] ?? ''}${(candidate['manifesto'] ?? '').toString().isNotEmpty ? '\n${candidate['manifesto']}' : ''}'),
                    isThreeLine: (candidate['manifesto'] ?? '').toString().isNotEmpty,
                  )),
                  if (e['status'] == 'published') ...[
                    const Divider(),
                    if (!eligibilityByElection.containsKey(id))
                      OutlinedButton.icon(onPressed: busy ? null : () => loadEligibility(id), icon: const Icon(Icons.fact_check_outlined), label: const Text('Check voter eligibility')),
                    if (eligibilityByElection.containsKey(id)) ...[
                      Text(
                        eligibilityByElection[id]!['reason']?.toString() ?? 'Eligibility not checked',
                        style: TextStyle(
                          color: eligibilityByElection[id]!['eligible'] == true ? Colors.green.shade700 : Colors.orange.shade800,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (eligibilityByElection[id]!['eligible'] == true) ...[
                        const SizedBox(height: 8),
                        ...candidates.map((candidate) => RadioListTile<int>(
                          value: candidate['id'] as int,
                          groupValue: selectedCandidateByElection[id],
                          onChanged: (value) => setState(() => selectedCandidateByElection[id] = value!),
                          title: Text(candidate['full_name'].toString()),
                          subtitle: Text('${candidate['party_name']} · ${candidate['symbol']}'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        )),
                        FilledButton.icon(
                          onPressed: busy || candidates.isEmpty ? null : () => castDemoBallot(id),
                          icon: const Icon(Icons.how_to_vote),
                          label: const Text('Submit one demo ballot'),
                        ),
                      ],
                    ],
                  ],
                  if (e['status'] == 'closed') ...[
                    const Divider(),
                    if (!resultsByElection.containsKey(id))
                      TextButton(onPressed: () => loadResults(id), child: const Text('Load final results')),
                    if (resultsByElection.containsKey(id)) ...[
                      Text('Final tally · ${resultsByElection[id]!['total_ballots']} ballots', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ...((resultsByElection[id]!['results'] as List).map((row) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(row['full_name'].toString()),
                        subtitle: Text('${row['party_name']} · ${row['symbol']}'),
                        trailing: Text(row['votes'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                      ))),
                    ],
                  ],
                ],
              ),
            );
          }),
        ]),
      ),
    );
  }

  Future<void> submitKyc() async {
    final reference = referenceController.text.trim();
    if (reference.length < 6 || regionController.text.trim().length < 2) {
      setState(() { message = 'Enter a demo reference and your demo region (at least 2 characters).'; messageIsError = true; });
      return;
    }
    await perform(() async {
      final r = await http.post(Uri.parse('$apiBaseUrl/api/verification/kyc'), headers: headers, body: jsonEncode({'demo_reference': reference, 'region': regionController.text.trim()})).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'KYC submission failed.');
      setState(() { message = data['message']?.toString(); messageIsError = false; demoOtp = null; });
      await loadStatus();
    });
  }

  Future<void> requestOtp() async {
    await perform(() async {
      final r = await http.post(Uri.parse('$apiBaseUrl/api/verification/otp/request'), headers: headers, body: '{}').timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'OTP request failed.');
      setState(() {
        demoOtp = data['demo_otp']?.toString();
        message = data['message']?.toString();
        messageIsError = demoOtp == null;
      });
    });
  }

  Future<void> verifyOtp() async {
    final code = otpController.text.trim();
    if (code.length != 6) {
      setState(() { message = 'Enter the 6-digit OTP.'; messageIsError = true; });
      return;
    }
    await perform(() async {
      final r = await http.post(Uri.parse('$apiBaseUrl/api/verification/otp/verify'), headers: headers, body: jsonEncode({'code': code})).timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) throw Exception(data['detail'] ?? 'OTP verification failed.');
      setState(() { otpVerified = true; demoOtp = null; otpController.clear(); message = data['message']?.toString(); messageIsError = false; });
      await loadStatus();
    });
  }

  Future<void> perform(Future<void> Function() action) async {
    setState(() { busy = true; message = null; });
    try { await action(); }
    catch (e) { if (mounted) setState(() { message = e.toString().replaceFirst('Exception: ', ''); messageIsError = true; }); }
    finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.voter['full_name']?.toString() ?? 'Voter';
    final email = widget.voter['email']?.toString() ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('VoteSecure'), backgroundColor: const Color(0xFF102A43), foregroundColor: Colors.white, actions: [IconButton(tooltip: 'Sign out', onPressed: widget.onSignOut, icon: const Icon(Icons.logout))]),
      body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 650), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(child: Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const CircleAvatar(radius: 28, backgroundColor: Color(0xFFE0F2F1), child: Icon(Icons.person, color: Color(0xFF0F766E), size: 30)),
          const SizedBox(height: 16),
          Text('Welcome, $name', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5), Text(email, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 14),
          const Chip(avatar: Icon(Icons.verified_user, size: 17, color: Colors.green), label: Text('Account authenticated')),
        ]))),
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Step 1 · Demo KYC', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Enter a synthetic voter reference for this academic demonstration. Do not enter Aadhaar, PAN, or real identity-document numbers.'),
          const SizedBox(height: 14),
          TextField(controller: referenceController, decoration: const InputDecoration(labelText: 'Demo voter reference', hintText: 'e.g. DEMO-2026-001')),
          const SizedBox(height: 10),
          TextField(controller: regionController, decoration: const InputDecoration(labelText: 'Demo region / constituency', hintText: 'Must match the election region')),
          const SizedBox(height: 12),
          FilledButton(onPressed: busy ? null : submitKyc, child: const Text('Submit demo KYC')),
          const SizedBox(height: 6),
          Text('KYC status: $kycStatus', style: const TextStyle(fontWeight: FontWeight.w600)),
        ]))),
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Step 2 · OTP verification', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('This project currently uses a simulated OTP. It does not send an SMS.'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: busy || kycStatus != 'submitted' || otpVerified ? null : requestOtp, child: const Text('Generate demo OTP')),
          if (demoOtp != null) ...[
            const SizedBox(height: 10),
            SelectableText('Demo OTP: $demoOtp', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 2, color: Color(0xFF0F766E))),
            const Text('For testing only — not an SMS or a real authentication factor.', style: TextStyle(fontSize: 12, color: Colors.black54)),
          ],
          const SizedBox(height: 12),
          TextField(controller: otpController, keyboardType: TextInputType.number, maxLength: 6, decoration: const InputDecoration(labelText: 'Enter 6-digit OTP', counterText: '')),
          const SizedBox(height: 10),
          FilledButton(onPressed: busy || demoOtp == null || otpVerified ? null : verifyOtp, child: const Text('Verify OTP')),
          const SizedBox(height: 6),
          Text(otpVerified ? 'OTP status: Verified' : 'OTP status: Not verified', style: const TextStyle(fontWeight: FontWeight.w600)),
        ]))),
        buildAdminSection(),
        buildElectionSection(),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Vote receipt verification', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Text('Paste the receipt code shown after a successful demo ballot. Verification confirms acceptance only; it never displays the selected candidate.'),
          const SizedBox(height: 10),
          TextField(controller: receiptController, decoration: const InputDecoration(labelText: 'Receipt code')),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: busy ? null : checkReceipt, child: const Text('Verify receipt')),
          if (lastReceipt != null) ...[
            const SizedBox(height: 12),
            const Text('Your new receipt — copy and keep it safe:', style: TextStyle(fontWeight: FontWeight.w600)),
            SelectableText(lastReceipt!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            Align(alignment: Alignment.centerRight, child: TextButton.icon(
              onPressed: () { Clipboard.setData(ClipboardData(text: lastReceipt!)); setState(() { message = 'Receipt copied.'; messageIsError = false; }); },
              icon: const Icon(Icons.copy), label: const Text('Copy receipt'),
            )),
          ],
          if (receiptStatus != null) Text('Verified · ${receiptStatus!['election_title']} · ${receiptStatus!['cast_at']}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w600)),
        ]))),
        if (message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(message!, style: TextStyle(color: messageIsError ? Colors.red.shade700 : Colors.green.shade700))),
        if (busy) const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator())),
        const StatusCard(icon: Icons.privacy_tip_outlined, title: 'Demo ballot privacy', detail: 'The voter one-vote guard is stored separately from the ballot choice. The prototype is not a cryptographic anonymity guarantee.', state: 'Prototype'),
        const SizedBox(height: 14),
        const Text('VoteSecure academic prototype — not approved or intended for real-world elections.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54)),
      ])))),
    );
  }
}

Widget _reportMetric(String label, dynamic value) => Chip(avatar: const Icon(Icons.analytics_outlined, size: 16), label: Text(label + ': ' + (value ?? 0).toString()));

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
