import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class RecordingsScreen extends StatefulWidget {
  const RecordingsScreen({super.key});

  @override
  State<RecordingsScreen> createState() => _RecordingsScreenState();
}

class _RecordingsScreenState extends State<RecordingsScreen> {
  final AudioPlayer _player = AudioPlayer();

  List<Map<String, dynamic>> _recordings = [];
  bool _isLoading = true;
  String? _error;
  String _sort = 'latest';
  int? _playingId;
  bool _isPlaying = false;
  Map<int, int> _userVotes = {};

  @override
  void initState() {
    super.initState();
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
          if (state == PlayerState.completed || state == PlayerState.stopped) {
            _playingId = null;
          }
        });
      }
    });
    _loadSavedVotes();
    _fetchRecordings();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadSavedVotes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('app_user_votes');
    if (raw != null && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> decoded = jsonDecode(raw);
        if (mounted) {
          setState(() {
            _userVotes = decoded.map(
              (k, v) => MapEntry(int.tryParse(k) ?? 0, int.tryParse('$v') ?? 0),
            );
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _saveVoteLocally(int recId, int rating) async {
    _userVotes[recId] = rating;
    final prefs = await SharedPreferences.getInstance();
    final encoded = _userVotes.map((k, v) => MapEntry(k.toString(), v));
    await prefs.setString('app_user_votes', jsonEncode(encoded));
  }

  Future<String> _getVoterToken() async {
    final prefs = await SharedPreferences.getInstance();
    String? tok = prefs.getString('app_unique_device_id');
    if (tok == null || tok.isEmpty) {
      tok = 'app_${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString('app_unique_device_id', tok);
    }
    return tok;
  }

  Future<void> _fetchRecordings() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final String baseUrl =
          dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';
      final String url = baseUrl.replaceAll(
        'upload.php',
        'get_recordings.php?page=1&limit=20&sort=$_sort',
      );

      final response = await http
          .get(Uri.parse(url), headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['success'] == true && data['data'] != null) {
          final List<dynamic> list = data['data'];
          if (mounted) {
            setState(() {
              _recordings = list
                  .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
                  .toList();
              _isLoading = false;
            });
          }
          return;
        }
      }
      throw Exception('دریافت لیست قصه‌های صوتی ناموفق بود.');
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'خطا در دریافت قصه‌های صوتی از سرور. لطفاً دوباره تلاش کنید.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _togglePlay(Map<String, dynamic> rec) async {
    final int id = rec['id'] is int ? rec['id'] : int.tryParse('${rec['id']}') ?? 0;
    final String filePath = (rec['file_path'] ?? '').toString();
    if (filePath.isEmpty) return;

    if (_playingId == id && _isPlaying) {
      await _player.pause();
      return;
    }

    try {
      final String audioUrl = filePath.startsWith('http')
          ? filePath
          : 'https://haftroz.ir/api/${Uri.encodeFull(filePath)}';
      setState(() {
        _playingId = id;
      });
      await _player.play(UrlSource(audioUrl));
    } catch (e) {
      if (mounted) {
        setState(() {
          _playingId = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('امکان پخش این فایل صوتی در حال حاضر وجود ندارد.'),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Future<void> _submitVote(int recId, int rating) async {
    final prev = _userVotes[recId];
    setState(() {
      _userVotes[recId] = rating;
    });

    try {
      final String baseUrl =
          dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';
      final String url = baseUrl.replaceAll('upload.php', 'vote_recording.php');
      final token = await _getVoterToken();

      final response = await http
          .post(
            Uri.parse(url),
            headers: const {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode({
              'recording_id': recId,
              'rating': rating,
              'voter_token': token,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['success'] == true) {
          await _saveVoteLocally(recId, rating);
          if (mounted) {
            setState(() {
              for (final rec in _recordings) {
                if ((rec['id'] is int ? rec['id'] : int.tryParse('${rec['id']}')) ==
                    recId) {
                  rec['avg_rating'] = data['avg_rating'];
                  rec['votes_count'] = data['votes_count'];
                }
              }
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('امتیاز $rating ستاره شما با موفقیت ثبت شد.'),
                backgroundColor: const Color(0xFF15803D),
                duration: const Duration(seconds: 2),
              ),
            );
          }
          return;
        }
      }
      throw Exception('Failed');
    } catch (_) {
      if (mounted) {
        setState(() {
          if (prev != null) {
            _userVotes[recId] = prev;
          } else {
            _userVotes.remove(recId);
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در ثبت رای. لطفاً اتصال اینترنت را بررسی کنید.'),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Future<void> _openWebsiteRecordings() async {
    final uri = Uri.parse('https://haftroz.ir/#recordings');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F3),
      appBar: AppBar(
        backgroundColor: colorScheme.primary,
        foregroundColor: Colors.white,
        title: const Text(
          'قصه‌های صوتی کاربران',
          style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Vazirmatn'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchRecordings,
            tooltip: 'به‌روزرسانی',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchRecordings,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Open Website Player Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF131826), Color(0xFF1F2937)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.public_rounded, color: Color(0xFFF59E0B), size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'پخش کامل قصه‌ها در وب‌سایت هفت روز',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            fontFamily: 'Vazirmatn',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'همه قصه‌های تاییدشده با صدای والدین را می‌توانید در اینجا یا روی سایت haftroz.ir بشنوید و به آن‌ها امتیاز دهید.',
                    style: TextStyle(
                      color: Color(0xFFCBD5E1),
                      fontSize: 13,
                      fontFamily: 'Vazirmatn',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _openWebsiteRecordings,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('ورود به بخش پخش داستان‌ها در سایت'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      foregroundColor: const Color(0xFF0F172A),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Sort toggle
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('جدیدترین‌ها')),
                    selected: _sort == 'latest',
                    onSelected: (_) {
                      if (_sort != 'latest') {
                        setState(() => _sort = 'latest');
                        _fetchRecordings();
                      }
                    },
                    selectedColor: colorScheme.primary,
                    labelStyle: TextStyle(
                      color: _sort == 'latest' ? Colors.white : const Color(0xFF44403C),
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Vazirmatn',
                    ),
                    showCheckmark: false,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('محبوب‌ترین‌ها')),
                    selected: _sort == 'top',
                    onSelected: (_) {
                      if (_sort != 'top') {
                        setState(() => _sort = 'top');
                        _fetchRecordings();
                      }
                    },
                    selectedColor: colorScheme.primary,
                    labelStyle: TextStyle(
                      color: _sort == 'top' ? Colors.white : const Color(0xFF44403C),
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Vazirmatn',
                    ),
                    showCheckmark: false,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(36),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.cloud_off_rounded, color: Color(0xFFDC2626), size: 42),
                    const SizedBox(height: 10),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _fetchRecordings,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('تلاش مجدد'),
                    ),
                  ],
                ),
              )
            else if (_recordings.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE7E5E4)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.mic_rounded, size: 48, color: Color(0xFFEA580C)),
                    SizedBox(height: 12),
                    Text(
                      'اولین قصه‌گوی تاییدشده شما باشید!',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Color(0xFF1C1917),
                        fontFamily: 'Vazirmatn',
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'از تب «داستان‌ها» یک قصه را انتخاب و با صدای گرم خودتان ضبط کنید تا پس از تایید مدیریت در اینجا و سایت منتشر شود.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF57534E),
                        fontSize: 13.5,
                        height: 1.7,
                        fontFamily: 'Vazirmatn',
                      ),
                    ),
                  ],
                ),
              )
            else
              ..._recordings.map((rec) {
                final int recId =
                    rec['id'] is int ? rec['id'] : int.tryParse('${rec['id']}') ?? 0;
                final bool active = _playingId == recId && _isPlaying;
                final int userRating = _userVotes[recId] ?? 0;
                final double avg = double.tryParse('${rec['avg_rating'] ?? 0}') ?? 0;
                final int votes = int.tryParse('${rec['votes_count'] ?? 0}') ?? 0;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: Colors.white,
                  elevation: 0.5,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE7E5E4)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            IconButton.filled(
                              onPressed: () => _togglePlay(rec),
                              icon: Icon(
                                active
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              style: IconButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (rec['story_title'] ?? 'قصه صوتی').toString(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: Color(0xFF1C1917),
                                      fontFamily: 'Vazirmatn',
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'گوینده: ${rec['user_name'] ?? 'کاربر مهمان'}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF57534E),
                                      fontFamily: 'Vazirmatn',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              textDirection: TextDirection.ltr,
                              children: List.generate(5, (i) {
                                final star = i + 1;
                                final filled = star <=
                                    (userRating > 0 ? userRating : avg.round());
                                return InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => _submitVote(recId, star),
                                  child: Padding(
                                    padding: const EdgeInsets.all(3),
                                    child: Icon(
                                      filled
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 24,
                                      color: filled
                                          ? const Color(0xFFF59E0B)
                                          : const Color(0xFF94A3B8),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            Text(
                              votes > 0
                                  ? 'امتیاز ${avg.toStringAsFixed(1)} ($votes رای)'
                                  : 'اولین رای را بدهید',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF57534E),
                                fontFamily: 'Vazirmatn',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
