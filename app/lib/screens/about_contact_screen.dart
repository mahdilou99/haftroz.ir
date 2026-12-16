import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/analytics_service.dart';
import 'login_screen.dart';

class AboutContactScreen extends StatefulWidget {
  const AboutContactScreen({super.key});

  @override
  State<AboutContactScreen> createState() => _AboutContactScreenState();
}

class _AboutContactScreenState extends State<AboutContactScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();

  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _prefillUser();
  }

  Future<void> _prefillUser() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name') ?? '';
    final email = prefs.getString('user_email') ?? '';
    if (mounted) {
      if (name.isNotEmpty && name != 'کاربر مهمان' && name != 'کاربر میهمان') {
        _nameCtrl.text = name;
      }
      if (email.isNotEmpty) {
        _contactCtrl.text = email;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _sendFeedback() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSending = true);

    try {
      final String baseUrl =
          dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';
      final String url = baseUrl.replaceAll('upload.php', 'send_telegram.php');

      final response = await http
          .post(
            Uri.parse(url),
            headers: const {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode({
              'name': _nameCtrl.text.trim(),
              'contact': _contactCtrl.text.trim().isEmpty
                  ? 'ارسال‌شده از اپلیکیشن هفت روز'
                  : _contactCtrl.text.trim(),
              'message': _messageCtrl.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['success'] == true) {
          _messageCtrl.clear();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'نظر و پیام شما با موفقیت برای تیم هفت روز ارسال شد. سپاسگزاریم!',
                ),
                backgroundColor: Color(0xFF15803D),
              ),
            );
          }
          return;
        }
      }
      throw Exception('خطا در ارسال پیام');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'خطا در ارسال پیام. متن شما حفظ شده است؛ لطفاً دوباره تلاش کنید.',
            ),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_name');
    await prefs.remove('user_email');
    await prefs.remove('user_id');
    await prefs.setBool('is_logged_in', false);
    try {
      await GoogleSignIn().disconnect();
    } catch (_) {}
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (ctx) => const LoginScreen()),
      );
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
          'درباره ما و ارتباط با هفت روز',
          style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Vazirmatn'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // About Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE7E5E4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEDD5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.auto_stories_rounded,
                        color: colorScheme.primary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'درباره اپلیکیشن هفت روز',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                              color: Color(0xFF1C1917),
                              fontFamily: 'Vazirmatn',
                            ),
                          ),
                          Text(
                            'نسخه ۱.۰.۶ • گنجینه قصه‌گویی فارسی',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF78716C),
                              fontFamily: 'Vazirmatn',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  '«هفت روز» با هدف زنده نگه داشتن سنت زیبای قصه‌گویی شبانه در خانواده‌های ایرانی ساخته شده است. در این برنامه بیش از ۸۳۰ قصه کهن و ۱۰۰ داستان برگزیده از سعدی، کلیله و دمنه و نظامی گنجوی گردآوری شده تا هر شب یک قصه با صدای گرم خودتان ضبط کنید و برای کودکان به یادگار بگذارید.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.85,
                    color: Color(0xFF44403C),
                    fontFamily: 'Vazirmatn',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Quick Links Card
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE7E5E4)),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.language_rounded, color: colorScheme.primary),
                  title: const Text(
                    'وب‌سایت هفت روز و پخش قصه‌های صوتی',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  subtitle: const Text('haftroz.ir'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openUrl('https://haftroz.ir/#recordings'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.mic_external_on_rounded, color: Color(0xFF9A3412)),
                  title: const Text(
                    'راهنمای ضبط صدای باکیفیت',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  subtitle: const Text('نکات ساده برای تایید سریع‌تر صدای شما'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openUrl('https://haftroz.ir/guide.html'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.share_rounded, color: Color(0xFFD97706)),
                  title: const Text(
                    'اشتراک‌گذاری اپلیکیشن با دوستان',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () {
                    AnalyticsService().trackShare('About Share');
                    SharePlus.instance.share(
                      ShareParams(
                        text:
                            'اپلیکیشن هفت روز رو نصب کن و قصه‌های سعدی، کلیله و دمنه و نظامی رو با صدای خودت ضبط کن:\nhttps://play.google.com/store/apps/details?id=ir.haftroz',
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined, color: Color(0xFF57534E)),
                  title: const Text(
                    'حریم خصوصی و قوانین',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openUrl('https://haftroz.ir/privacy.html'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Contact & Feedback Form
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE7E5E4)),
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.chat_bubble_outline_rounded, color: colorScheme.primary),
                      const SizedBox(width: 10),
                      const Text(
                        'تماس با ما و ارسال نظرات',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16.5,
                          color: Color(0xFF1C1917),
                          fontFamily: 'Vazirmatn',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'پیشنهاد داستان جدید، انتقاد یا نظر خود را مستقیماً برای تیم پشتیبانی هفت روز بفرستید:',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF57534E),
                      fontFamily: 'Vazirmatn',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'نام شما',
                      filled: true,
                      fillColor: const Color(0xFFF8F6F3),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'لطفاً نام خود را وارد کنید'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _contactCtrl,
                    decoration: InputDecoration(
                      labelText: 'ایمیل یا شماره تماس (اختیاری)',
                      filled: true,
                      fillColor: const Color(0xFFF8F6F3),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _messageCtrl,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'متن نظر، پیشنهاد یا پیام شما',
                      alignLabelWithHint: true,
                      filled: true,
                      fillColor: const Color(0xFFF8F6F3),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().length < 4)
                        ? 'لطفاً پیام خود را وارد کنید'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _isSending ? null : _sendFeedback,
                    icon: _isSending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 20),
                    label: Text(_isSending ? 'در حال ارسال...' : 'ارسال نظر به پشتیبانی'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Logout Button
          OutlinedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('خروج از حساب کاربری'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
              side: const BorderSide(color: Color(0xFFFECACA)),
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
