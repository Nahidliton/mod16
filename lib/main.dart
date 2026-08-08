import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String firebaseDatabaseUrl = 'https://<YOUR_FIREBASE_PROJECT>.firebaseio.com';
const String firebaseMatchPath = '/matches/ban-vs-eng-t20.json';

void main() {
  runApp(const LiveScoreApp());
}

class LiveScoreApp extends StatelessWidget {
  const LiveScoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BAN vs ENG T20 Live Score',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const LiveScorePage(),
    );
  }
}

class LiveScorePage extends StatefulWidget {
  const LiveScorePage({super.key});

  @override
  State<LiveScorePage> createState() => _LiveScorePageState();
}

class _LiveScorePageState extends State<LiveScorePage> {
  late final LiveScore _fallbackScore;
  late Future<LiveScore> _remoteScoreFuture;
  bool _isSaving = false;
  String? _remoteError;
  bool get _isFirebaseConfigured => !firebaseDatabaseUrl.contains('<YOUR_FIREBASE_PROJECT>');

  @override
  void initState() {
    super.initState();
    _fallbackScore = LiveScore.example();
    _remoteScoreFuture = _loadRemoteScore();
  }

  Future<LiveScore> _loadRemoteScore() async {
    if (!_isFirebaseConfigured) {
      return _fallbackScore;
    }

    final uri = Uri.parse(firebaseDatabaseUrl.replaceFirst(RegExp(r'/$'), '') + firebaseMatchPath);
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body);
        if (json is Map<String, dynamic>) {
          return LiveScore.fromMap(json);
        }
        throw Exception('Unexpected response format from Firebase.');
      }
      throw Exception('Failed to load score: HTTP ${response.statusCode}');
    } catch (error) {
      debugPrint('Error fetching remote score: $error');
      rethrow;
    }
  }

  Future<void> _saveSampleScore() async {
    if (!_isFirebaseConfigured) return;

    setState(() {
      _isSaving = true;
      _remoteError = null;
    });

    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final uri = Uri.parse(firebaseDatabaseUrl.replaceFirst(RegExp(r'/$'), '') + firebaseMatchPath);
    try {
      final response = await http.put(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(_fallbackScore.toMap()),
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        setState(() {
          _remoteScoreFuture = _loadRemoteScore();
        });
      } else {
        throw Exception('Failed to save score: HTTP ${response.statusCode}');
      }
    } catch (error) {
      debugPrint('Error saving sample score: $error');
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(content: Text('Could not save score: $error')),
        );
        setState(() {
          _remoteError = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Widget _buildStatusBanner() {
    if (_isFirebaseConfigured) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
        child: Card(
          color: Colors.green.shade50,
          child: const ListTile(
            leading: Icon(Icons.cloud_done, color: Colors.green),
            title: Text('Firebase configured'),
            subtitle: Text('Live score data can be pushed and loaded from Firebase Realtime Database.'),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
      child: Card(
        color: Colors.orange.shade50,
        child: const ListTile(
          leading: Icon(Icons.warning_amber_rounded, color: Colors.orange),
          title: Text('Firebase setup required'),
          subtitle: Text('Set your Firebase Realtime Database URL in lib/main.dart and allow read/write access for development.'),
        ),
      ),
    );
  }

  Widget _buildScoreCard(LiveScore score) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      margin: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(score.matchName, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 14.0),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTeamInfo(score.teamAName, score.teamAScore, score.teamAWickets, score.teamAOvers, Colors.green),
                _buildTeamInfo(score.teamBName, score.teamBScore, score.teamBWickets, score.teamBOvers, Colors.blue),
              ],
            ),
            const SizedBox(height: 16.0),
            Text('Match status: ${score.status}'),
            const SizedBox(height: 8.0),
            Text('Venue: ${score.venue} • ${score.matchTime}'),
            const SizedBox(height: 8.0),
            Text('Last over: ${score.lastOver}'),
            const SizedBox(height: 8.0),
            Text('Top batters: ${score.topBatsmen}'),
            const SizedBox(height: 8.0),
            Text('Current bowler: ${score.currentBowler}'),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamInfo(String name, String score, String wickets, String overs, Color accentColor) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: TextStyle(color: accentColor, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8.0),
          Text(score, style: const TextStyle(fontSize: 28.0, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4.0),
          Text('$wickets • $overs overs', style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _buildActionSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: _isFirebaseConfigured && !_isSaving ? _saveSampleScore : null,
            icon: _isSaving
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.0, color: Colors.white))
                : const Icon(Icons.cloud_upload),
            label: const Text('Save sample score to Firebase'),
          ),
          const SizedBox(height: 12.0),
          ElevatedButton.icon(
            onPressed: _isFirebaseConfigured
                ? () {
                    setState(() {
                      _remoteScoreFuture = _loadRemoteScore();
                    });
                  }
                : null,
            icon: const Icon(Icons.refresh),
            label: const Text('Load latest score from Firebase'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade800),
          ),
          if (_remoteError != null) ...[
            const SizedBox(height: 12.0),
            Text('Remote error: $_remoteError', style: const TextStyle(color: Colors.redAccent)),
          ]
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BAN vs ENG T20 Live Score')),
      body: SafeArea(
        child: Column(
          children: [
            _buildStatusBanner(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20.0),
                children: [
                  FutureBuilder<LiveScore>(
                    future: _remoteScoreFuture,
                    builder: (context, snapshot) {
                      if (!_isFirebaseConfigured) {
                        return _buildScoreCard(_fallbackScore);
                      }
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 40.0),
                          child: Column(
                            children: const [
                              CircularProgressIndicator(),
                              SizedBox(height: 16.0),
                              Text('Loading score from Firebase...'),
                            ],
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Unable to load remote score: ${snapshot.error}', style: const TextStyle(color: Colors.redAccent)),
                              const SizedBox(height: 16.0),
                              _buildScoreCard(_fallbackScore),
                            ],
                          ),
                        );
                      }
                      if (snapshot.hasData) {
                        return _buildScoreCard(snapshot.data!);
                      }
                      return _buildScoreCard(_fallbackScore);
                    },
                  ),
                  _buildActionSection(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LiveScore {
  final String matchName;
  final String teamAName;
  final String teamBName;
  final String teamAScore;
  final String teamAWickets;
  final String teamAOvers;
  final String teamBScore;
  final String teamBWickets;
  final String teamBOvers;
  final String status;
  final String lastOver;
  final String topBatsmen;
  final String currentBowler;
  final String venue;
  final String matchTime;

  const LiveScore({
    required this.matchName,
    required this.teamAName,
    required this.teamBName,
    required this.teamAScore,
    required this.teamAWickets,
    required this.teamAOvers,
    required this.teamBScore,
    required this.teamBWickets,
    required this.teamBOvers,
    required this.status,
    required this.lastOver,
    required this.topBatsmen,
    required this.currentBowler,
    required this.venue,
    required this.matchTime,
  });

  factory LiveScore.example() {
    return const LiveScore(
      matchName: 'BAN vs ENG T20 Live Score',
      teamAName: 'Bangladesh',
      teamBName: 'England',
      teamAScore: '159/7',
      teamAWickets: '7',
      teamAOvers: '20.0',
      teamBScore: '160/4',
      teamBWickets: '4',
      teamBOvers: '18.2',
      status: 'England needs 0 runs to win',
      lastOver: '4, 0, 1, 2, W, 1',
      topBatsmen: 'Jos Buttler 79*, Jonny Bairstow 34',
      currentBowler: 'Mustafizur Rahman',
      venue: 'Sher-e-Bangla National Stadium',
      matchTime: 'April 13, 2026 • 19:30 GMT+6',
    );
  }

  factory LiveScore.fromMap(Map<String, dynamic> data) {
    return LiveScore(
      matchName: data['matchName'] as String? ?? 'BAN vs ENG T20 Live Score',
      teamAName: data['teamAName'] as String? ?? 'Bangladesh',
      teamBName: data['teamBName'] as String? ?? 'England',
      teamAScore: data['teamAScore'] as String? ?? '0/0',
      teamAWickets: data['teamAWickets'] as String? ?? '0',
      teamAOvers: data['teamAOvers'] as String? ?? '0.0',
      teamBScore: data['teamBScore'] as String? ?? '0/0',
      teamBWickets: data['teamBWickets'] as String? ?? '0',
      teamBOvers: data['teamBOvers'] as String? ?? '0.0',
      status: data['status'] as String? ?? 'Waiting for match updates',
      lastOver: data['lastOver'] as String? ?? 'No ball-by-ball data yet',
      topBatsmen: data['topBatsmen'] as String? ?? 'Not available',
      currentBowler: data['currentBowler'] as String? ?? 'Not available',
      venue: data['venue'] as String? ?? 'Sher-e-Bangla National Stadium',
      matchTime: data['matchTime'] as String? ?? 'April 13, 2026 • 19:30 GMT+6',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'matchName': matchName,
      'teamAName': teamAName,
      'teamBName': teamBName,
      'teamAScore': teamAScore,
      'teamAWickets': teamAWickets,
      'teamAOvers': teamAOvers,
      'teamBScore': teamBScore,
      'teamBWickets': teamBWickets,
      'teamBOvers': teamBOvers,
      'status': status,
      'lastOver': lastOver,
      'topBatsmen': topBatsmen,
      'currentBowler': currentBowler,
      'venue': venue,
      'matchTime': matchTime,
    };
  }
}
