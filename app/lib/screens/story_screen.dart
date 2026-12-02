import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:html_unescape/html_unescape.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/story.dart';
import '../services/analytics_service.dart';

class StoryScreen extends StatefulWidget {
  final Story story;

  const StoryScreen({super.key, required this.story});

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  // In-memory cache so revisiting a story never re-fetches its text
  static final Map<String, String> _contentCache = {};

  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final HtmlUnescape _unescape = HtmlUnescape();

  bool _isRecording = false;
  bool _isPlaying = false;
  bool _isUploading = false;
  String? _recordedFilePath;

  String _storyContent = '';
  bool _isLoadingContent = false;
  String? _contentError;

  Timer? _recordTimer;
  int _recordedSeconds = 0;

  @override
  void initState() {
    super.initState();
    AnalyticsService().trackStoryView(widget.story.id, widget.story.title);

    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
        });
      }
    });

    _initStoryContent();
  }

  Future<void> _initStoryContent() async {
    final cleanId = widget.story.id.replaceFirst('s', '');
    if (widget.story.hasContent) {
      _storyContent = widget.story.content;
      _contentCache[cleanId] = _storyContent;
      return;
    }

    if (_contentCache.containsKey(cleanId)) {
      setState(() {
        _storyContent = _contentCache[cleanId]!;
      });
      return;
    }

    await _fetchStoryContent();
  }

  Future<void> _fetchStoryContent() async {
    final cleanId = widget.story.id.replaceFirst('s', '');
    setState(() {
      _isLoadingContent = true;
      _contentError = null;
    });

    try {
      final String baseUrl =
          dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';
      final String url =
          baseUrl.replaceAll('upload.php', 'get_stories.php?id=$cleanId');

      final response = await http
          .get(
            Uri.parse(url),
            headers: const {
              'Accept': 'application/json',
              'Accept-Encoding': 'gzip',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['success'] == true && data['data'] != null) {
          final text = (data['data']['content'] ??
                  data['data']['content_text'] ??
                  '')
              .toString();
          _contentCache[cleanId] = text;
          if (mounted) {
            setState(() {
              _storyContent = text;
              _isLoadingContent = false;
            });
          }
          return;
        }
      }
      throw Exception('دریافت متن داستان ناموفق بود');
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _contentError = 'زمان دریافت متن داستان به پایان رسید. دوباره تلاش کنید.';
          _isLoadingContent = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading story content: $e');
      if (mounted) {
        setState(() {
          _contentError = 'خطا در بارگذاری متن داستان. لطفاً اتصال اینترنت را بررسی کنید.';
          _isLoadingContent = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _startRecording() async {
    final status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('دسترسی به میکروفون داده نشده است')),
        );
      }
      return;
    }

    try {
      if (_isPlaying) {
        await _audioPlayer.stop();
      }

      final directory = await getApplicationDocumentsDirectory();
      final filePath =
          '${directory.path}/recording_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: filePath,
      );

      AnalyticsService().trackRecordStart(widget.story.id, widget.story.title);

      _recordTimer?.cancel();
      _recordedSeconds = 0;
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {
            _recordedSeconds++;
          });
        }
      });

      if (mounted) {
        setState(() {
          _isRecording = true;
          _recordedFilePath = null;
        });
      }
    } catch (e) {
      debugPrint('Error starting recording: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('امکان شروع ضبط صدا وجود ندارد. دسترسی میکروفون را بررسی کنید.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    try {
      final path = await _audioRecorder.stop();
      if (mounted) {
        setState(() {
          _isRecording = false;
          _recordedFilePath = path;
        });
      }
    } catch (e) {
      debugPrint('Error stopping recording: $e');
      if (mounted) {
        setState(() {
          _isRecording = false;
        });
      }
    }
  }

  Future<void> _playRecording() async {
    if (_recordedFilePath != null) {
      if (_isPlaying) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.play(DeviceFileSource(_recordedFilePath!));
      }
    }
  }

  Future<void> _submitRecording() async {
    if (_recordedFilePath == null) return;

    setState(() {
      _isUploading = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final int? userId = prefs.getInt('user_id');

      final String baseUrl =
          dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';

      final request = http.MultipartRequest('POST', Uri.parse(baseUrl));
      request.fields['story_id'] = widget.story.id.replaceFirst('s', '');
      request.fields['story_name'] = _unescape.convert(widget.story.title);

      final String userName = prefs.getString('user_name') ?? 'کاربر مهمان';
      request.fields['user_name'] = userName;

      if (userId != null) {
        request.fields['user_id'] = userId.toString();
      }

      request.files.add(
        await http.MultipartFile.fromPath('audio', _recordedFilePath!),
      );

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 90),
      );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final cleanId = widget.story.id.replaceFirst('s', '');
        await prefs.setBool('recorded_$cleanId', true);

        if (!mounted) return;
        setState(() {
          _recordedFilePath = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'صدای شما با موفقیت ارسال شد و پس از بررسی و تایید مدیر منتشر خواهد شد.',
            ),
            backgroundColor: Color(0xFF15803D),
          ),
        );
        Navigator.of(context).pop();
      } else if (response.statusCode == 413) {
        throw Exception('حجم فایل صوتی از سقف مجاز سرور بیشتر است (خطای ۴۱۳).');
      } else {
        throw Exception('خطای سرور (کد ${response.statusCode}). لطفاً دوباره تلاش کنید.');
      }
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'زمان ارسال صدا به پایان رسید. فایل ضبط‌شده حفظ شده است؛ می‌توانید دوباره دکمه ارسال را بزنید.',
            ),
            backgroundColor: Color(0xFFDC2626),
            duration: Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      // Note: _recordedFilePath is intentionally preserved on failure so the user can retry!
      if (mounted) {
        final message = e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'خطا در ارسال صدا: $message (صدای ضبط‌شده شما حفظ شده است)',
            ),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  Widget _buildContentSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List.generate(
        8,
        (index) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Container(
            height: 16,
            width: index % 3 == 2 ? 180 : double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFE7E5E4),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFF3E0),
        title: Text(
          _unescape.convert(widget.story.title),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontFamily: 'Vazirmatn',
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.story.imageUrl != null &&
                        widget.story.imageUrl!.isNotEmpty)
                      Container(
                        height: 220,
                        margin: const EdgeInsets.only(bottom: 24),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.hardEdge,
                        child: Image.network(
                          widget.story.imageUrl!.startsWith('http')
                              ? widget.story.imageUrl!
                              : 'https://haftroz.ir/api/${widget.story.imageUrl}',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const Center(
                            child: Icon(
                              Icons.broken_image_rounded,
                              size: 48,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    if (_isLoadingContent)
                      _buildContentSkeleton()
                    else if (_contentError != null)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: Color(0xFFDC2626),
                              size: 40,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _contentError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 15),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: _fetchStoryContent,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('تلاش مجدد'),
                            ),
                          ],
                        ),
                      )
                    else
                      Text(
                        _unescape.convert(_storyContent),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 18,
                          height: 2.0,
                          letterSpacing: 0.2,
                          color: const Color(0xFF1C1917),
                          fontFamily: 'Vazirmatn',
                        ),
                        textAlign: TextAlign.justify,
                      ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),

            // Bottom Audio Studio Action Bar
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 15,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isRecording) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.fiber_manual_record_rounded,
                          color: Color(0xFFDC2626),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'در حال ضبط: ${_formatDuration(_recordedSeconds)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Color(0xFFDC2626),
                            fontFamily: 'Vazirmatn',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_recordedFilePath != null && !_isRecording) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'پیش‌نمایش صدای ضبط‌شده (${_formatDuration(_recordedSeconds)}):',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Vazirmatn',
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton.filledTonal(
                          icon: Icon(
                            _isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          iconSize: 30,
                          onPressed: _playRecording,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isRecording
                          ? const Color(0xFFDC2626)
                          : colorScheme.primaryContainer,
                      foregroundColor: _isRecording
                          ? Colors.white
                          : colorScheme.onPrimaryContainer,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                    ),
                    icon: Icon(
                      _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                      size: 26,
                    ),
                    label: Text(
                      _isRecording
                          ? 'پایان ضبط'
                          : (_recordedFilePath != null
                              ? 'ضبط مجدد داستان'
                              : 'شروع ضبط داستان'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontFamily: 'Vazirmatn',
                      ),
                    ),
                    onPressed: _isUploading
                        ? null
                        : (_isRecording ? _stopRecording : _startRecording),
                  ),
                  if (_recordedFilePath != null && !_isRecording) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorScheme.primary,
                        foregroundColor: colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                      ),
                      icon: _isUploading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.2,
                              ),
                            )
                          : const Icon(Icons.cloud_upload_rounded, size: 26),
                      label: Text(
                        _isUploading
                            ? 'در حال ارسال به سرور...'
                            : 'تایید و ارسال نهایی',
                        style: const TextStyle(
                          fontSize: 17,
                          fontFamily: 'Vazirmatn',
                        ),
                      ),
                      onPressed: _isUploading ? null : _submitRecording,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
