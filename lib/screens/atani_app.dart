import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/theme/atani_theme.dart';
import '../core/constants/app_catalogue.dart';
import '../core/utils/app_formatters.dart';
import '../core/utils/geo_calculator.dart';
import '../core/utils/whatsapp_helper.dart';
import '../models/product.dart';
import '../models/order_record.dart';
import '../models/delivery_address.dart';
import '../models/product_review.dart';
import '../services/product_store.dart';
import '../services/order_store.dart';
import '../services/address_store.dart';
import '../services/review_store.dart';
import '../services/supabase_backend.dart';
import '../services/supabase_marketplace_store.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'address_map_picker.dart';
import '../services/chat_store.dart';
import 'chat_room_page.dart';
import 'chat_inbox_page.dart';

export '../core/constants/app_catalogue.dart';
export '../core/utils/app_formatters.dart';
export '../core/utils/geo_calculator.dart';
export '../core/utils/whatsapp_helper.dart';


class AtaniApp extends StatefulWidget {
  final SharedPreferences prefs;
  const AtaniApp({super.key, required this.prefs});
  @override
  State<AtaniApp> createState() => _AtaniAppState();
}

class _AtaniAppState extends State<AtaniApp> {
  String? role;
  String? name;
  bool ready = false;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    unawaited(_loadInitialSession());
  }

  Future<void> _loadInitialSession() async {
    final savedRole = widget.prefs.getString('role');
    final savedName = widget.prefs.getString('name');

    // Tampilkan 1 splash screen resmi ATANI Marketplace Pertanian Lokal dengan durasi yang pas dan mulus
    await Future<void>.delayed(const Duration(milliseconds: 2000));
    if (!mounted) return;
    setState(() {
      role = savedRole;
      name = savedName;
      ready = true;
    });

    if (SupabaseBackend.isConfigured) {
      try {
        await SupabaseBackend.initialize().timeout(const Duration(seconds: 6));
        if (!mounted) return;
        _authSubscription =
            SupabaseBackend.client!.auth.onAuthStateChange.listen((state) {
          final user = state.session?.user;
          if (state.event == AuthChangeEvent.signedIn && user != null) {
            unawaited(_applyCloudUser(user)
                .timeout(const Duration(seconds: 6))
                .catchError((Object _) {}));
          }
        });
        final user = SupabaseBackend.client!.auth.currentUser;
        if (user != null) {
          unawaited(_applyCloudUser(user)
              .timeout(const Duration(seconds: 6))
              .catchError((Object _) {}));
        }
      } catch (_) {
        // The local app is already visible if the optional cloud service is unavailable.
      }
    }
  }

  Future<void> _applyCloudUser(User user) async {
    final requestedRole = widget.prefs.getString('oauth_pending_role');
    final profile = await SupabaseBackend.loadProfile(
      userId: user.id,
      requestedRole: requestedRole,
    ).timeout(const Duration(seconds: 5));
    final savedRole = profile['role'] as String? ?? 'buyer';
    final displayName =
        (profile['full_name'] as String?)?.trim().isNotEmpty == true
            ? (profile['full_name'] as String).trim()
            : user.userMetadata?['full_name'] as String? ??
                user.userMetadata?['name'] as String? ??
                user.email?.split('@').first ??
                'Pembeli ATANI';
    await widget.prefs.setString('role', savedRole);
    await widget.prefs.setString('name', displayName);
    await widget.prefs.remove('oauth_pending_role');
    if (!mounted) return;
    setState(() {
      role = savedRole;
      name = displayName;
      ready = true;
    });
  }

  Future<void> googleLogin(String selectedRole) async {
    if (!SupabaseBackend.isConfigured) {
      throw StateError(
          'Supabase belum dikonfigurasi. Siapkan URL proyek dan publishable key terlebih dahulu.');
    }
    await widget.prefs.setString('oauth_pending_role', selectedRole);
    await SupabaseBackend.initialize().timeout(const Duration(seconds: 6));
    await SupabaseBackend.signInWithGoogle();
  }

  Future<void> login(String selected, String displayName) async {
    await widget.prefs.setString('role', selected);
    await widget.prefs.setString('name', displayName);
    setState(() {
      role = selected;
      name = displayName;
    });
  }

  Future<void> logout() async {
    if (SupabaseBackend.isConfigured) {
      await SupabaseBackend.client!.auth.signOut();
    }
    await widget.prefs.remove('role');
    await widget.prefs.remove('name');
    setState(() {
      role = null;
      name = null;
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        key: ValueKey(role ?? 'guest'),
        debugShowCheckedModeBanner: false,
        title: 'ATANI',
        theme: AtaniTheme.data,
        home: AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          switchInCurve: Curves.easeInOutCubic,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: child,
          ),
          child: !ready
              ? const SplashScreen(key: ValueKey('splash_screen'))
              : role == null
                  ? AuthScreen(
                      key: const ValueKey('auth_screen'),
                      role: 'buyer',
                      onLogin: login,
                      onGoogleLogin: googleLogin,
                    )
                  : MarketplaceShell(
                      key: ValueKey('shell_${role}_$name'),
                      role: role!,
                      name: name ?? 'Ghufron',
                      prefs: widget.prefs,
                      onLogout: logout),
        ),
      );
}

class AtaniLeavesLogo extends StatelessWidget {
  final double size;
  const AtaniLeavesLogo({super.key, this.size = 100});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: const _AtaniLeavesSproutPainter(),
      ),
    );
  }
}

typedef AtaniLuxuryLogo = AtaniLeavesLogo;

class _AtaniLeavesSproutPainter extends CustomPainter {
  const _AtaniLeavesSproutPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Left Leaf (Vibrant Emerald Green with Vein)
    final leftPath = Path()
      ..moveTo(w * 0.46, h * 0.88)
      ..cubicTo(w * 0.28, h * 0.82, w * 0.16, h * 0.62, w * 0.18, h * 0.44)
      ..cubicTo(w * 0.20, h * 0.30, w * 0.32, h * 0.18, w * 0.38, h * 0.16)
      ..cubicTo(w * 0.40, h * 0.30, w * 0.48, h * 0.52, w * 0.48, h * 0.70)
      ..cubicTo(w * 0.48, h * 0.80, w * 0.47, h * 0.86, w * 0.46, h * 0.88)
      ..close();

    final leftPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFF0D6832), Color(0xFF16A34A), Color(0xFF22C55E)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(leftPath, leftPaint);

    // Left Leaf Vein
    final leftVein = Paint()
      ..color = const Color(0xFF86EFAC).withValues(alpha: 0.85)
      ..strokeWidth = w * 0.016
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final veinPath = Path()
      ..moveTo(w * 0.46, h * 0.86)
      ..quadraticBezierTo(w * 0.38, h * 0.54, w * 0.36, h * 0.22);
    canvas.drawPath(veinPath, leftVein);

    // 2. Center-Top Sprout Leaf (Fresh Light Lime/Mint Green)
    final centerPath = Path()
      ..moveTo(w * 0.47, h * 0.52)
      ..cubicTo(w * 0.42, h * 0.36, w * 0.46, h * 0.20, w * 0.58, h * 0.05)
      ..cubicTo(w * 0.65, h * 0.16, w * 0.67, h * 0.32, w * 0.58, h * 0.45)
      ..cubicTo(w * 0.53, h * 0.52, w * 0.48, h * 0.54, w * 0.47, h * 0.52)
      ..close();

    final centerPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFF16A34A), Color(0xFF4ADE80), Color(0xFF86EFAC)],
      ).createShader(Rect.fromLTWH(w * 0.35, 0, w * 0.4, h * 0.6));
    canvas.drawPath(centerPath, centerPaint);

    // 3. Right Leaf (Lush Deep Emerald Bowing Right)
    final rightPath = Path()
      ..moveTo(w * 0.48, h * 0.84)
      ..cubicTo(w * 0.49, h * 0.62, w * 0.56, h * 0.38, w * 0.84, h * 0.20)
      ..cubicTo(w * 0.94, h * 0.40, w * 0.90, h * 0.66, w * 0.78, h * 0.78)
      ..cubicTo(w * 0.68, h * 0.88, w * 0.55, h * 0.88, w * 0.48, h * 0.84)
      ..close();

    final rightPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        colors: [Color(0xFF064E3B), Color(0xFF0D6832), Color(0xFF16A34A)],
      ).createShader(Rect.fromLTWH(w * 0.4, h * 0.2, w * 0.6, h * 0.7));
    canvas.drawPath(rightPath, rightPaint);

    // Right Leaf Highlight Edge
    final rightHighlightPath = Path()
      ..moveTo(w * 0.49, h * 0.82)
      ..cubicTo(w * 0.50, h * 0.64, w * 0.57, h * 0.42, w * 0.82, h * 0.23)
      ..cubicTo(w * 0.76, h * 0.38, w * 0.71, h * 0.58, w * 0.58, h * 0.74)
      ..close();
    final rightHighlightPaint = Paint()
      ..color = const Color(0xFF22C55E).withValues(alpha: 0.35);
    canvas.drawPath(rightHighlightPath, rightHighlightPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _subtleScaleAnimation;

  @override
  void initState() {
    super.initState();
    // Animasi halus agar gambar terlihat hidup dan premium tanpa kedipan hitam
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _subtleScaleAnimation = Tween<double>(begin: 1.0, end: 1.03).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07261B),
      body: SizedBox.expand(
        child: ScaleTransition(
          scale: _subtleScaleAnimation,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > constraints.maxHeight;

              if (isWide) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Latar belakang blurred/cover untuk layar lebar/tablet
                    Image.asset(
                      'assets/images/atani_splash.jpg',
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      alignment: Alignment.center,
                      filterQuality: FilterQuality.high,
                    ),
                    Container(
                      color: const Color(0xFF07261B).withValues(alpha: 0.65),
                    ),
                    // Gambar konten ATANI di tengah, proporsional dan tidak terpotong
                    Center(
                      child: Image.asset(
                        'assets/images/atani_splash.jpg',
                        fit: BoxFit.contain,
                        alignment: Alignment.center,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ],
                );
              }

              // Layar smartphone portrait: mengisi layar secara penuh (full-bleed) sesuai layar
              return SizedBox.expand(
                child: Image.asset(
                  'assets/images/atani_splash.jpg',
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  alignment: Alignment.center,
                  filterQuality: FilterQuality.high,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class AtaniLogoPainter extends CustomPainter {
  const AtaniLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final s = w < h ? w : h;
    final dx = (w - s) / 2;
    final dy = (h - s) / 2;

    canvas.save();
    canvas.translate(dx, dy);

    // Green Circle Badge
    final circlePaint = Paint()
      ..color = const Color(0xFF1EB253)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final center = Offset(s / 2, s / 2);
    final radius = s / 2;
    canvas.drawCircle(center, radius, circlePaint);

    // Scale from vector bounds (diameter 140, from 74 to 214)
    final scale = s / 140.0;
    canvas.translate(-74.0 * scale, -74.0 * scale);
    canvas.scale(scale, scale);

    final leafPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Left White Leaf
    final leftLeaf = Path()
      ..moveTo(143, 196)
      ..cubicTo(143, 185, 142, 176, 138, 168)
      ..cubicTo(131, 152, 118, 142, 113, 124)
      ..cubicTo(113, 114, 117, 105, 125, 98)
      ..cubicTo(128, 107, 137, 125, 141, 146)
      ..cubicTo(143, 158, 143, 180, 143, 196)
      ..close();
    canvas.drawPath(leftLeaf, leafPaint);

    // Right White Leaf
    final rightLeaf = Path()
      ..moveTo(145, 166)
      ..cubicTo(147, 156, 153, 142, 165, 128)
      ..cubicTo(172, 120, 176, 115, 178, 111)
      ..cubicTo(177, 120, 172, 135, 165, 146)
      ..cubicTo(159, 156, 152, 163, 145, 166)
      ..close();
    canvas.drawPath(rightLeaf, leafPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BrandMark extends StatelessWidget {
  final double size;
  final bool plain;
  const BrandMark({super.key, this.size = 38, this.plain = false});

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(
        painter: AtaniLogoPainter(),
      ),
    );

    if (plain) return mark;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1EB253).withValues(alpha: 0.25),
            blurRadius: size * 0.22,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: mark,
    );
  }
}

class RoleScreen extends StatelessWidget {
  final void Function(BuildContext context, String selected) onChoose;
  const RoleScreen({super.key, required this.onChoose});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Masuk sebagai siapa?',
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            const Text('Pilih jenis akun untuk melanjutkan',
                style: TextStyle(color: AtaniTheme.muted)),
            const SizedBox(height: 24),
            _RoleCard(
                icon: Icons.shopping_bag_outlined,
                title: 'Pembeli',
                subtitle: 'Temukan dan beli hasil tani lokal',
                onTap: () => onChoose(context, 'buyer')),
            _RoleCard(
                icon: Icons.agriculture_outlined,
                title: 'Petani / Penjual',
                subtitle: 'Jual hasil pertanian langsung',
                onTap: () => onChoose(context, 'seller')),
            _RoleCard(
                icon: Icons.space_dashboard_outlined,
                title: 'Admin',
                subtitle: 'Kelola dan pantau aktivitas ATANI',
                onTap: () => onChoose(context, 'admin')),
            const Spacer(),
            const Center(
                child: Text('Pasar Hasil Tani Lokal · Sumenep–Pamekasan',
                    style: TextStyle(color: AtaniTheme.muted, fontSize: 12))),
          ]),
        ),
      );
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _RoleCard(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AtaniTheme.shadow),
              child: Row(children: [
                Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                        color: AtaniTheme.paleGreen,
                        borderRadius: BorderRadius.circular(16)),
                    child: Icon(icon, color: AtaniTheme.green)),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(subtitle,
                          style: const TextStyle(
                              color: AtaniTheme.muted, fontSize: 12))
                    ])),
                const Icon(Icons.chevron_right, color: AtaniTheme.green),
              ]),
            ),
          ),
        ),
      );
}

class AuthScreen extends StatefulWidget {
  final String role;
  final Future<void> Function(String, String) onLogin;
  final Future<void> Function(String) onGoogleLogin;
  const AuthScreen({
    super.key,
    required this.role,
    required this.onLogin,
    required this.onGoogleLogin,
  });
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late String currentRole = widget.role;
  bool register = false, hide = true, googleLoading = false;
  final ImagePicker picker = ImagePicker();
  XFile? profilePhoto, identityPhoto;

  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  String get roleName => currentRole == 'buyer'
      ? 'Pembeli'
      : currentRole == 'seller'
          ? 'Petani'
          : 'Admin';

  Future<void> _continueWithGoogle() async {
    if (currentRole == 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Akun Admin hanya dapat masuk menggunakan username dan password khusus.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (googleLoading) return;
    setState(() => googleLoading = true);
    try {
      await widget.onGoogleLogin(currentRole);
    } catch (error) {
      if (mounted) {
        final message = error is AuthException
            ? error.message
            : error.toString().replaceFirst('Bad state: ', '');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => googleLoading = false);
    }
  }

  Widget _buildRoleTab(String r, String label, IconData icon) {
    final active = currentRole == r;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          currentRole = r;
          register = false;
          _identifierController.clear();
          _passwordController.clear();
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 16,
                  color: active ? AtaniTheme.green : AtaniTheme.muted),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? AtaniTheme.green : AtaniTheme.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: Navigator.of(context).canPop() ? AppBar() : null,
      body: SafeArea(
          child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                        child: Column(children: [
                      const BrandMark(size: 72),
                      const SizedBox(height: 16),
                      Text(
                          currentRole == 'admin'
                              ? 'Admin ATANI'
                              : register
                                  ? 'Daftar sebagai $roleName'
                                  : 'Selamat Datang di ATANI',
                          style: const TextStyle(
                              fontSize: 23, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text(
                          currentRole == 'admin'
                              ? 'Masuk untuk mengelola sistem marketplace pertanian lokal'
                              : register
                                  ? 'Bergabung dengan ATANI Marketplace Pertanian Lokal'
                                  : 'Masuk ke akun $roleName Anda',
                          style: const TextStyle(color: AtaniTheme.muted, fontSize: 13))
                    ])),
                    Container(
                      margin: const EdgeInsets.only(top: 20, bottom: 6),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F4F2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          _buildRoleTab('buyer', 'Pembeli',
                              Icons.shopping_bag_outlined),
                          _buildRoleTab('seller', 'Petani',
                              Icons.agriculture_outlined),
                          _buildRoleTab('admin', 'Admin',
                              Icons.shield_outlined),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (register) ...[
                      _Field(
                          controller: _nameController,
                          label: 'Nama Lengkap',
                          icon: Icons.person_outline),
                      _Field(
                          controller: _identifierController,
                          label: 'Email',
                          icon: Icons.mail_outline),
                      const _Field(label: 'No. HP', icon: Icons.phone_outlined),
                      if (currentRole == 'seller')
                        const _Field(
                            label: 'Nama Usaha / Kelompok Tani',
                            icon: Icons.storefront_outlined)
                    ],
                    if (!register)
                      _Field(
                          controller: _identifierController,
                          label: currentRole == 'admin'
                              ? 'Email / Username Admin'
                              : 'Email / No. HP',
                          icon: currentRole == 'admin'
                              ? Icons.admin_panel_settings_outlined
                              : Icons.mail_outline),
                    _Field(
                        controller: _passwordController,
                        label: 'Password',
                        icon: Icons.lock_outline,
                        obscure: hide,
                        suffix: IconButton(
                            onPressed: () => setState(() => hide = !hide),
                            icon: Icon(hide
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined))),
                    if (register && currentRole == 'seller') ...[
                      const _Field(
                          label: 'Alamat', icon: Icons.location_on_outlined),
                      const _Field(label: 'Desa', icon: Icons.map_outlined),
                      const _Field(
                          label: 'Kecamatan', icon: Icons.map_outlined),
                      OutlinedButton.icon(
                          onPressed: () async {
                            final image = await picker.pickImage(
                                source: ImageSource.gallery);
                            if (image != null) {
                              setState(() => profilePhoto = image);
                            }
                          },
                          icon: Icon(profilePhoto == null
                              ? Icons.add_a_photo_outlined
                              : Icons.check_circle_outline),
                          label: Text(profilePhoto == null
                              ? 'Foto Profil'
                              : 'Foto Profil dipilih')),
                      OutlinedButton.icon(
                          onPressed: () async {
                            final image = await picker.pickImage(
                                source: ImageSource.gallery);
                            if (image != null) {
                              setState(() => identityPhoto = image);
                            }
                          },
                          icon: Icon(identityPhoto == null
                              ? Icons.upload_file
                              : Icons.check_circle_outline),
                          label: Text(identityPhoto == null
                              ? 'Unggah Foto KTP / Dokumen'
                              : 'Dokumen dipilih'))
                    ],
                    if (register)
                      const _Field(
                          label: 'Konfirmasi Password',
                          icon: Icons.lock_outline,
                          obscure: true),
                    if (!register && currentRole != 'admin')
                      Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                              onPressed: () {},
                              child: const Text('Lupa password?'))),
                    const SizedBox(height: 14),
                    SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                            onPressed: () async {
                              // ADMIN LOGIN VALIDATION: email/username must be 'admin' and password must be '123'
                              if (currentRole == 'admin') {
                                final user = _identifierController.text.trim().toLowerCase();
                                final pass = _passwordController.text.trim();
                                if (user != 'admin' || pass != '123') {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          'Akses Admin Ditolak! Email/Username: admin dan Password: 123'),
                                      backgroundColor: Colors.redAccent,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  return;
                                }
                                await widget.onLogin('admin', 'Admin ATANI');
                                return;
                              }

                              if (register && currentRole == 'seller') {
                                await showDialog<void>(
                                    context: context,
                                    builder: (_) => AlertDialog(
                                          icon: const Icon(
                                              Icons.hourglass_top_rounded,
                                              color: AtaniTheme.green,
                                              size: 38),
                                          title: const Text(
                                              'Pendaftaran Berhasil'),
                                          content: const Text(
                                              'Data Anda sedang diperiksa oleh admin ATANI. Akun dapat digunakan setelah disetujui.'),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(context),
                                                child: const Text('Mengerti'))
                                          ],
                                        ));
                                return;
                              }

                              final enteredName = _nameController.text.trim().isNotEmpty
                                  ? _nameController.text.trim()
                                  : currentRole == 'seller'
                                      ? 'Pak Ahmad'
                                      : 'Ghufron';

                              await widget.onLogin(currentRole, enteredName);
                            },
                            child: Text(register ? 'Daftar' : 'Masuk',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)))),
                    if (currentRole != 'admin') ...[
                      const SizedBox(height: 20),
                      const Row(children: [
                        Expanded(child: Divider()),
                        Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Text('Atau lanjutkan dengan',
                                style: TextStyle(
                                    color: AtaniTheme.muted, fontSize: 12))),
                        Expanded(child: Divider())
                      ]),
                      const SizedBox(height: 14),
                      SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton.icon(
                              onPressed:
                                  googleLoading ? null : _continueWithGoogle,
                              icon: const _GoogleMark(),
                              label: Text(googleLoading
                                  ? 'Membuka Google...'
                                  : register
                                      ? 'Daftar dengan Google'
                                      : 'Lanjutkan dengan Google'))),
                      Center(
                          child: TextButton(
                              onPressed: () =>
                                  setState(() => register = !register),
                              child: Text(register
                                  ? 'Sudah punya akun? Masuk'
                                  : 'Belum punya akun? Daftar'))),
                    ],
                    if (currentRole == 'admin')
                      const Padding(
                          padding: EdgeInsets.only(top: 18),
                          child: Center(
                              child: Text(
                                  'Login Admin menggunakan kredensial khusus.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: AtaniTheme.muted, fontSize: 12)))),
                  ]))));
}

class _Field extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool obscure;
  final Widget? suffix;
  final TextEditingController? controller;
  const _Field(
      {required this.label,
      required this.icon,
      this.obscure = false,
      this.suffix,
      this.controller});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
          controller: controller,
          obscureText: obscure,
          decoration: InputDecoration(
              prefixIcon: Icon(icon, size: 19),
              hintText: label,
              suffixIcon: suffix)));
}

class MarketplaceShell extends StatefulWidget {
  final String role, name;
  final SharedPreferences prefs;
  final Future<void> Function() onLogout;
  const MarketplaceShell(
      {super.key,
      required this.role,
      required this.name,
      required this.prefs,
      required this.onLogout});
  @override
  State<MarketplaceShell> createState() => _MarketplaceShellState();
}

class _MarketplaceShellState extends State<MarketplaceShell> {
  int tab = 0;
  final Map<String, int> cart = {};
  final Set<String> favorites = {};
  late List<Product> sellerProducts;
  List<Product> cloudProducts = const [];

  @override
  void initState() {
    super.initState();
    sellerProducts = ProductStore(widget.prefs).load();
    if (SupabaseBackend.isConfigured) unawaited(_loadCloudProducts());
    favorites
        .addAll(widget.prefs.getStringList('buyer_favorites_v1') ?? const []);
    final savedCart = widget.prefs.getString('buyer_cart_v1');
    if (savedCart != null) {
      try {
        final decoded = jsonDecode(savedCart) as Map<String, dynamic>;
        cart.addAll(decoded.map((key, value) => MapEntry(key, value as int)));
      } on FormatException {
        cart.clear();
      } on TypeError {
        cart.clear();
      }
    }
  }

  Future<void> _loadCloudProducts() async {
    try {
      final loaded = await SupabaseMarketplaceStore().loadProducts();
      if (mounted) setState(() => cloudProducts = loaded);
    } catch (_) {
      // Local/demo catalogue remains usable when the cloud is temporarily offline.
    }
  }

  Future<void> _saveCart() async {
    await widget.prefs.setString('buyer_cart_v1', jsonEncode(cart));
  }

  void addToCart(String name, int quantity) {
    setState(() => cart.update(name, (value) => value + quantity,
        ifAbsent: () => quantity));
    unawaited(_saveCart());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('$name ditambahkan ke keranjang.'),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ));
  }

  void changeCartQuantity(String name, int quantity) {
    setState(() {
      if (quantity < 1) {
        cart.remove(name);
      } else {
        cart[name] = quantity;
      }
    });
    unawaited(_saveCart());
  }

  void removeFromCart(String name) {
    setState(() => cart.remove(name));
    unawaited(_saveCart());
  }

  void clearCart() {
    setState(cart.clear);
    unawaited(_saveCart());
  }

  void toggleFavorite(Product product) {
    setState(() {
      if (!favorites.add(product.name)) favorites.remove(product.name);
    });
    unawaited(_saveFavorites());
  }

  Future<void> _saveFavorites() async {
    await widget.prefs.setStringList('buyer_favorites_v1', favorites.toList());
  }

  void openFavorites() {
    Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => FavoritesPage(
                  products: availableProducts
                      .where((product) => favorites.contains(product.name))
                      .toList(),
                  onProduct: openProduct,
                  isFavorite: (product) => favorites.contains(product.name),
                  onToggleFavorite: toggleFavorite,
                )));
  }

  void openAddresses() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => AddressBookPage(prefs: widget.prefs),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void openEditProfile() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => EditProfilePage(name: widget.name)),
    );
  }

  void openChatInbox() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ChatInboxPage(prefs: widget.prefs),
      ),
    );
  }

  void openSettings() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => const AccountInfoPage(
          title: 'Pengaturan',
          eyebrow: 'PENGATURAN ATANI',
          description: 'Atur pengalaman belanja sesuai kebutuhan Anda.',
          icon: Icons.tune_rounded,
          items: [
            AccountInfoItem(Icons.notifications_none_rounded, 'Notifikasi',
                'Kelola pemberitahuan pesanan dan promo'),
            AccountInfoItem(Icons.lock_outline_rounded, 'Keamanan akun',
                'Password, perangkat, dan akses akun'),
            AccountInfoItem(
                Icons.language_rounded, 'Bahasa aplikasi', 'Bahasa Indonesia'),
          ],
        ),
      ),
    );
  }

  void openHelp() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => const AccountInfoPage(
          title: 'Bantuan',
          eyebrow: 'PUSAT BANTUAN',
          description:
              'Temukan jawaban dan bantuan untuk pengalaman ATANI Anda.',
          icon: Icons.support_agent_rounded,
          items: [
            AccountInfoItem(Icons.shopping_bag_outlined, 'Cara berbelanja',
                'Cari produk, masukkan keranjang, lalu checkout'),
            AccountInfoItem(Icons.local_shipping_outlined, 'Pengiriman',
                'Panduan alamat dan status pesanan'),
            AccountInfoItem(Icons.chat_bubble_outline_rounded, 'Hubungi kami',
                'Tim ATANI siap membantu Anda'),
          ],
        ),
      ),
    );
  }

  void openBuyerOrders() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => OrdersPage(prefs: widget.prefs)),
    );
  }

  void openSellerOrders() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => SellerOrders(prefs: widget.prefs)),
    );
  }

  void openSellerProducts() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SellerProducts(
          products: [...products.take(4), ...sellerProducts, ...cloudProducts],
          onAdd: addProduct,
        ),
      ),
    );
  }

  void openAdminStats() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => const AccountInfoPage(
          title: 'Statistik',
          eyebrow: 'RINGKASAN SISTEM',
          description: 'Pantau pertumbuhan pasar dan aktivitas ATANI.',
          icon: Icons.insights_rounded,
          items: [
            AccountInfoItem(Icons.inventory_2_outlined, 'Produk aktif',
                'Produk yang tampil di katalog'),
            AccountInfoItem(Icons.people_outline_rounded, 'Pengguna',
                'Pembeli dan petani terdaftar'),
            AccountInfoItem(Icons.payments_outlined, 'Transaksi',
                'Ringkasan nilai pesanan'),
          ],
        ),
      ),
    );
  }

  void openAdminUsers() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
          builder: (_) => const AdminListPage(
              title: 'Kelola Pengguna', icon: Icons.people_outline_rounded)),
    );
  }

  void openAdminProducts() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => AdminProductsPage(prefs: widget.prefs)),
    );
  }

  void openAdminOrders() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => SellerOrders(prefs: widget.prefs)),
    );
  }

  List<String> get labels => widget.role == 'buyer'
      ? ['Beranda', 'Jelajah', 'Keranjang', 'Pesanan', 'Profil']
      : widget.role == 'seller'
          ? ['Home', 'Produk', 'Pesanan', 'Pendapatan', 'Profile']
          : ['Dashboard', 'Petani', 'Produk', 'Pesanan', 'Profile'];
  List<IconData> get icons => widget.role == 'buyer'
      ? [
          Icons.home_outlined,
          Icons.search,
          Icons.shopping_bag_outlined,
          Icons.receipt_long_outlined,
          Icons.person_outline
        ]
      : widget.role == 'seller'
          ? [
              Icons.home_outlined,
              Icons.inventory_2_outlined,
              Icons.receipt_long_outlined,
              Icons.bar_chart,
              Icons.person_outline
            ]
          : [
              Icons.space_dashboard_outlined,
              Icons.agriculture_outlined,
              Icons.inventory_2_outlined,
              Icons.receipt_long_outlined,
              Icons.person_outline
            ];
  List<Product> get availableProducts {
    final raw = [
      ...products,
      ...sellerProducts.where((p) => p.approvalStatus == 'approved'),
      ...cloudProducts.where((p) => p.approvalStatus == 'approved'),
    ];
    final store = ProductStore(widget.prefs);
    return raw.map((p) {
      final adjStock = store.getAdjustedStock(p);
      final stockStr = adjStock % 1 == 0
          ? adjStock.toInt().toString()
          : adjStock.toStringAsFixed(1);
      return p.copyWith(stock: stockStr);
    }).toList();
  }
  Widget page() {
    if (widget.role == 'buyer') {
      return switch (tab) {
        0 => BuyerHome(
            name: widget.name,
            deliveryAddress: _buyerDeliveryAddress,
            products: availableProducts,
            favorites: favorites,
            onProduct: openProduct,
            onToggleFavorite: toggleFavorite,
            onExplore: () => setState(() => tab = 1),
            onAddress: openAddresses,
            onCart: () => setState(() => tab = 2),
            onChat: openChatInbox),
        1 => ExplorePage(
            products: availableProducts,
            favorites: favorites,
            onProduct: openProduct,
            onToggleFavorite: toggleFavorite),
        2 => CartPage(
            quantities: cart,
            onCheckout: (items) => openCheckout(items),
            onClear: clearCart,
            onQuantityChanged: changeCartQuantity,
            onRemove: removeFromCart,
            items: availableProducts
                .where((p) => cart.containsKey(p.name))
                .toList()),
        3 => OrdersPage(prefs: widget.prefs),
        _ => ProfilePage(
            name: widget.name,
            role: 'buyer',
            prefs: widget.prefs,
            onLogout: widget.onLogout,
            onFavorites: openFavorites,
            onAddresses: openAddresses,
            onEditProfile: openEditProfile,
            onOrders: openBuyerOrders,
            onSettings: openSettings,
            onHelp: openHelp)
      };
    }
    if (widget.role == 'seller') {
      return switch (tab) {
        0 => SellerDashboard(
            name: widget.name,
            prefs: widget.prefs,
            products: [...sellerProducts, ...cloudProducts],
            onAddProduct: addProduct,
            onProducts: () => setState(() => tab = 1),
            onOrders: () => setState(() => tab = 2),
            onEarnings: () => setState(() => tab = 3)),
        1 => SellerProducts(products: [
            ...products.take(4),
            ...sellerProducts,
            ...cloudProducts
          ], onAdd: addProduct),
        2 => SellerOrders(prefs: widget.prefs),
        3 => const EarningsPage(),
        _ => ProfilePage(
            name: widget.name,
            role: 'seller',
            prefs: widget.prefs,
            onLogout: widget.onLogout,
            onEditProfile: openEditProfile,
            onProducts: openSellerProducts,
            onOrders: openSellerOrders,
            onSettings: openSettings,
            onHelp: openHelp)
      };
    }
    return switch (tab) {
      0 => AdminDashboard(
          prefs: widget.prefs,
          onUsers: openAdminUsers,
          onProducts: openAdminProducts,
          onOrders: openAdminOrders,
          onStats: openAdminStats),
      1 => const AdminListPage(
          title: 'Kelola Petani', icon: Icons.agriculture_outlined),
      2 => AdminProductsPage(prefs: widget.prefs),
      3 => SellerOrders(prefs: widget.prefs),
      _ => ProfilePage(
          name: 'Admin ATANI',
          role: 'admin',
          prefs: widget.prefs,
          onLogout: widget.onLogout,
          onSettings: openSettings,
          onStats: openAdminStats,
          onUsers: openAdminUsers,
          onProducts: openAdminProducts,
          onAdminOrders: openAdminOrders)
    };
  }

  String get _buyerDeliveryAddress {
    final saved = AddressStore(widget.prefs).load();
    if (saved.isEmpty) return 'Tambahkan alamat pengiriman';
    final primary = saved.where((address) => address.isPrimary);
    final address = primary.isEmpty ? saved.first : primary.first;
    return address.address;
  }

  void openProduct(Product p) => Navigator.push(
        context,
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 220),
          reverseTransitionDuration: const Duration(milliseconds: 180),
          pageBuilder: (_, __, ___) => ProductDetail(
              product: p,
              prefs: widget.prefs,
              isFavorite: favorites.contains(p.name),
              onToggleFavorite: () => toggleFavorite(p),
              onShare: () => Clipboard.setData(ClipboardData(
                  text:
                      'ATANI • ${p.name} dari ${p.farmer} seharga ${formatRupiah(productPrice(p))}/${p.unit}')),
              onAdd: (quantity) => addToCart(p.name, quantity),
              onCheckout: (quantity) =>
                  openCheckout([p], quantities: {p.name: quantity})),
          transitionsBuilder: (_, animation, __, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: SlideTransition(
              position:
                  Tween<Offset>(begin: const Offset(0, .035), end: Offset.zero)
                      .animate(CurvedAnimation(
                          parent: animation, curve: Curves.easeOutCubic)),
              child: child,
            ),
          ),
        ),
      );

  Future<void> openCheckout(List<Product> selected,
      {Map<String, int>? quantities}) async {
    if (selected.isEmpty) return;
    final orderQuantities = quantities ??
        {for (final product in selected) product.name: cart[product.name] ?? 1};
    final ordered = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutPage(
          items: selected,
          quantities: orderQuantities,
          prefs: widget.prefs,
        ),
      ),
    );
    if (ordered == true && mounted) {
      setState(() {
        for (final item in selected) {
          cart.remove(item.name);
        }
      });
      unawaited(_saveCart());
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => OrdersPage(prefs: widget.prefs)),
      );
    }
  }

  Future<void> addProduct() async {
    final saved = await Navigator.push<Product>(
      context,
      MaterialPageRoute(
        builder: (_) => AddProductPage(
          prefs: widget.prefs,
          farmer: widget.name,
        ),
      ),
    );
    if (saved != null && mounted) {
      setState(() => sellerProducts = [...sellerProducts, saved]);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Produk dikirim untuk verifikasi admin.'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          reverseDuration: const Duration(milliseconds: 120),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: KeyedSubtree(
            key: ValueKey('${widget.role}-$tab'),
            child: page(),
          ),
        ),
      ),
      bottomNavigationBar: Container(
          decoration: BoxDecoration(
              color: AtaniTheme.surface,
              boxShadow: AtaniTheme.shadow,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24))),
          child: NavigationBar(
              height: 72,
              selectedIndex: tab,
              backgroundColor: Colors.transparent,
              indicatorColor: AtaniTheme.paleGreen,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: List.generate(
                  5,
                  (i) => NavigationDestination(
                      icon: _NavIcon(icon: icons[i]),
                      selectedIcon: _NavIcon(icon: icons[i], selected: true),
                      label: labels[i])))));
}

class _NavIcon extends StatelessWidget {
  final IconData icon;
  final bool selected;
  const _NavIcon({required this.icon, this.selected = false});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: selected ? 43 : 34,
        height: selected ? 34 : 30,
        decoration: BoxDecoration(
          color: selected ? AtaniTheme.darkGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(selected ? 14 : 11),
          boxShadow: selected ? AtaniTheme.shadow : null,
        ),
        child: Icon(icon,
            size: selected ? 20 : 21,
            color: selected ? Colors.white : AtaniTheme.muted),
      );
}

class BuyerHome extends StatelessWidget {
  final String name;
  final String? deliveryAddress;
  final List<Product> products;
  final Set<String> favorites;
  final ValueChanged<Product> onProduct;
  final ValueChanged<Product> onToggleFavorite;
  final VoidCallback onExplore;
  final VoidCallback? onAddress;
  final VoidCallback onCart;
  final VoidCallback onChat;
  const BuyerHome(
      {super.key,
      required this.name,
      this.deliveryAddress,
      required this.products,
      required this.favorites,
      required this.onProduct,
      required this.onToggleFavorite,
      required this.onExplore,
      this.onAddress,
      required this.onCart,
      required this.onChat});
  @override
  Widget build(BuildContext context) => CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Row(children: [
                const BrandMark(size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('ATANI · MARKETPLACE PERTANIAN LOKAL',
                            style: TextStyle(
                                fontSize: 9,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w800,
                                color: AtaniTheme.green)),
                        const SizedBox(height: 2),
                        Text('Halo, $name',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16)),
                      ]),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: ChatStore.totalUnreadNotifier,
                  builder: (context, unreadCount, child) {
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
                          tooltip: 'Chat Penjual',
                          onPressed: onChat,
                          style: IconButton.styleFrom(
                              backgroundColor: AtaniTheme.paleGreen),
                          icon: const Icon(Icons.chat_bubble_outline_rounded,
                              color: AtaniTheme.darkGreen),
                        ),
                        if (unreadCount > 0)
                          Positioned(
                            top: 2,
                            right: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE45B67),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: Colors.white, width: 1.5),
                              ),
                              child: Text(
                                '$unreadCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: onCart,
                  style: IconButton.styleFrom(
                      backgroundColor: AtaniTheme.paleGreen),
                  icon: const Icon(Icons.shopping_bag_outlined,
                      color: AtaniTheme.darkGreen),
                ),
              ]),
              const SizedBox(height: 16),
              SearchField(onTap: onExplore),
              const SizedBox(height: 16),
              SizedBox(
                height: 82,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _Category('Semua', Icons.grid_view_rounded,
                        onTap: onExplore),
                    _Category('Sayuran', Icons.eco_rounded, onTap: onExplore),
                    _Category('Buah', Icons.apple_rounded, onTap: onExplore),
                    _Category('Telur', Icons.egg_alt_rounded, onTap: onExplore),
                    _Category('Beras', Icons.grain_rounded, onTap: onExplore),
                    _Category('Bumbu', Icons.local_dining_rounded,
                        onTap: onExplore),
                    _Category('Umbi', Icons.ramen_dining_rounded,
                        onTap: onExplore),
                    _Category('Protein', Icons.set_meal_rounded,
                        onTap: onExplore),
                  ],
                ),
              ),
              const SizedBox(height: 15),
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(
                  height: 215,
                  child: Stack(fit: StackFit.expand, children: [
                    const NetPhoto(
                        url:
                            'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=1400&q=90'),
                    const DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.centerRight,
                                end: Alignment.centerLeft,
                                colors: [
                          Color(0x00152A1A),
                          Color(0xCC111817),
                          Color(0xE6111817)
                        ],
                                stops: [
                          .05,
                          .5,
                          1
                        ]))),
                    const Positioned(
                      left: 20,
                      top: 18,
                      bottom: 18,
                      child: SizedBox(
                        width: 230,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _HarvestBadge(),
                                  SizedBox(height: 10),
                                  Text('Dari kebun,\nlangsung ke meja.',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          height: 1.15,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -.4)),
                                  SizedBox(height: 7),
                                  Text(
                                      'Segar setiap hari. Ditanam tetangga sendiri.',
                                      style: TextStyle(
                                          color: AtaniTheme.paleGreen,
                                          fontSize: 11)),
                                ],
                              ),
                              _SmallCta(),
                            ]),
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                            color: const Color(0xDDF0FFF2),
                            borderRadius: BorderRadius.circular(12)),
                        child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.local_florist_outlined,
                                  color: AtaniTheme.darkGreen, size: 13),
                              SizedBox(width: 5),
                              Text('Dipetik segar',
                                  style: TextStyle(
                                      color: AtaniTheme.darkGreen,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800))
                            ]),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 22),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('PILIHAN HARI INI',
                          style: TextStyle(
                              color: AtaniTheme.green,
                              fontSize: 9,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w800)),
                      SizedBox(height: 4),
                      Text('Dari petani sekitar',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              letterSpacing: -.3)),
                    ])),
                TextButton(
                    onPressed: onExplore, child: const Text('Jelajahi semua')),
              ]),
              const SizedBox(height: 4),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 13,
              mainAxisSpacing: 13,
              childAspectRatio: .70,
            ),
            itemCount: products.length,
            itemBuilder: (_, i) => ProductCard(
              product: products[i],
              isFavorite: favorites.contains(products[i].name),
              onFavorite: () => onToggleFavorite(products[i]),
              onTap: () => onProduct(products[i]),
            ),
          ),
        ),
      ]);
}

class _HarvestBadge extends StatelessWidget {
  const _HarvestBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: AtaniTheme.paleGreen,
            borderRadius: BorderRadius.circular(10)),
        child: const Text('PANEN LOKAL',
            style: TextStyle(
                color: AtaniTheme.darkGreen,
                letterSpacing: 1.2,
                fontSize: 9,
                fontWeight: FontWeight.w900)),
      );
}

class _SmallCta extends StatelessWidget {
  const _SmallCta();
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
          color: AtaniTheme.paleGreen, borderRadius: BorderRadius.circular(12)),
      child: const Text('Belanja hasil panen',
          style: TextStyle(
              color: AtaniTheme.darkGreen,
              fontWeight: FontWeight.w700,
              fontSize: 10)));
}

class _Category extends StatelessWidget {
  final String name;
  final IconData icon;
  final VoidCallback? onTap;
  const _Category(this.name, this.icon, {this.onTap});
  @override
  Widget build(BuildContext context) {
    final tone = switch (name) {
      'Buah' => AtaniTheme.palePeach,
      'Telur' => AtaniTheme.paleGreen,
      'Bumbu' => AtaniTheme.paleBlue,
      'Umbi' => AtaniTheme.lavender,
      'Protein' => AtaniTheme.paleBlue,
      'Beras' => AtaniTheme.paleGreen,
      _ => AtaniTheme.paleGreen,
    };
    final iconColor = switch (name) {
      'Buah' => AtaniTheme.coral,
      'Telur' => AtaniTheme.green,
      'Bumbu' => AtaniTheme.blue,
      'Umbi' => AtaniTheme.green,
      'Protein' => AtaniTheme.darkGreen,
      'Beras' => AtaniTheme.green,
      _ => AtaniTheme.green,
    };
    return SizedBox(
      width: 67,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(children: [
          Container(
            width: 51,
            height: 51,
            decoration: BoxDecoration(
              color: tone,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: AtaniTheme.shadow,
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 7),
          Text(name,
              style: const TextStyle(fontSize: 10, color: AtaniTheme.ink)),
        ]),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  final String title;
  final String? trailing;
  const SectionHeading({super.key, required this.title, this.trailing});
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800))),
        if (trailing != null)
          Text(trailing!,
              style: const TextStyle(
                  color: AtaniTheme.green,
                  fontSize: 12,
                  fontWeight: FontWeight.w600))
      ]);
}

class SearchField extends StatelessWidget {
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  const SearchField({super.key, this.onChanged, this.onTap});
  @override
  Widget build(BuildContext context) => TextField(
        readOnly: onTap != null,
        onTap: onTap,
        onChanged: onChanged,
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search_rounded, size: 21),
          hintText: 'Cari sayur, buah, telur, dan lainnya',
          isDense: true,
          fillColor: AtaniTheme.surface,
        ),
      );
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 27,
        height: 27,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE8ECE9)),
        ),
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => const SweepGradient(
            colors: [
              Color(0xFF4285F4),
              Color(0xFF34A853),
              Color(0xFFFBBC05),
              Color(0xFFEA4335),
              Color(0xFF4285F4),
            ],
          ).createShader(bounds),
          child: const Text('G',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1)),
        ),
      );
}

class NetPhoto extends StatelessWidget {
  final String url;
  final BoxFit fit;
  const NetPhoto({super.key, required this.url, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext context) => url.isEmpty
      ? const _ProductImageFallback()
      : Image.network(_optimizedPhotoUrl(url),
          cacheWidth: kIsWeb ? null : 720,
          gaplessPlayback: true,
          fit: fit,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded) return child;
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOut,
              child: frame == null
                  ? const SizedBox.expand(
                      key: ValueKey('loading'), child: _ProductImageFallback())
                  : SizedBox.expand(
                      key: const ValueKey('loaded'), child: child),
            );
          },
          errorBuilder: (_, __, ___) => const _ProductImageFallback());
}

String _optimizedPhotoUrl(String source) {
  final uri = Uri.tryParse(source);
  if (uri == null || uri.host != 'images.unsplash.com') return source;
  final parameters = Map<String, String>.from(uri.queryParameters);
  final requestedWidth = int.tryParse(parameters['w'] ?? '') ?? 900;
  parameters['w'] = (requestedWidth > 720 ? 720 : requestedWidth).toString();
  parameters['q'] = '72';
  parameters.putIfAbsent('auto', () => 'format');
  parameters.putIfAbsent('fit', () => 'crop');
  return uri.replace(queryParameters: parameters).toString();
}

class ProductPhoto extends StatelessWidget {
  final Product product;
  final BoxFit fit;
  const ProductPhoto(
      {super.key, required this.product, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final imageBase64 = product.localImageBase64;
    if (imageBase64 != null && imageBase64.isNotEmpty) {
      try {
        return Image.memory(base64Decode(imageBase64),
            fit: fit,
            errorBuilder: (_, __, ___) => const _ProductImageFallback());
      } on FormatException {
        return const _ProductImageFallback();
      }
    }
    final path = product.localImagePath;
    if (!kIsWeb && path != null && File(path).existsSync()) {
      return Image.file(File(path),
          fit: fit,
          errorBuilder: (_, __, ___) => const _ProductImageFallback());
    }
    return NetPhoto(url: product.image, fit: fit);
  }
}

class _ProductImageFallback extends StatelessWidget {
  const _ProductImageFallback();
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AtaniTheme.paleGreen, AtaniTheme.paleBlue],
          ),
        ),
        child: const Center(
            child:
                Icon(Icons.spa_rounded, color: AtaniTheme.darkGreen, size: 32)),
      );
}

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback? onFavorite;
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.isFavorite = false,
    this.onFavorite,
  });
  @override
  Widget build(BuildContext context) => Material(
        color: AtaniTheme.surface,
        borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
          child: Container(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
                border: Border.all(color: AtaniTheme.border),
                boxShadow: AtaniTheme.shadow),
            clipBehavior: Clip.antiAlias,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Stack(fit: StackFit.expand, children: [
                ProductPhoto(product: product),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x220B2418),
                          Colors.transparent,
                          Color(0x220B2418)
                        ],
                        stops: [0, .28, 1],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 9,
                  top: 9,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: AtaniTheme.surface.withValues(alpha: .94),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(product.category,
                        style: TextStyle(
                            color: AtaniTheme.darkGreen,
                            fontSize: 8,
                            letterSpacing: .2,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: const BoxDecoration(
                      color: AtaniTheme.green,
                      borderRadius:
                          BorderRadius.only(topRight: Radius.circular(10)),
                    ),
                    child: const Text('SEGAR HARI INI',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w900)),
                  ),
                ),
                Positioned(
                    right: 9,
                    top: 9,
                    child: Material(
                      color: AtaniTheme.surface.withValues(alpha: .96),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onFavorite,
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: Icon(
                            isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 17,
                            color: isFavorite
                                ? AtaniTheme.coral
                                : AtaniTheme.muted,
                          ),
                        ),
                      ),
                    )),
              ])),
              Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                letterSpacing: -.15)),
                        const SizedBox(height: 4),
                        Row(children: [
                          const Icon(Icons.location_on_outlined,
                              color: AtaniTheme.coral, size: 12),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(product.farmer,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: AtaniTheme.muted, fontSize: 10)),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(formatRupiah(productPrice(product)),
                                  style: const TextStyle(
                                      color: AtaniTheme.darkGreen,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      letterSpacing: -.3)),
                              const SizedBox(width: 4),
                              Text('/${product.unit}',
                                  style: const TextStyle(
                                      color: AtaniTheme.muted, fontSize: 10)),
                            ]),
                        const SizedBox(height: 7),
                        Row(children: [
                          const Icon(Icons.star_rounded,
                              color: AtaniTheme.coral, size: 14),
                          const SizedBox(width: 2),
                          Text(
                              (4.6 + (product.name.hashCode.abs() % 4) / 10)
                                  .toStringAsFixed(1),
                              style: const TextStyle(
                                  fontSize: 10, fontWeight: FontWeight.w700)),
                          const SizedBox(width: 5),
                          Text('${18 + product.name.length * 3} terjual',
                              style: const TextStyle(
                                  color: AtaniTheme.muted, fontSize: 10)),
                        ]),
                      ])),
            ]),
          ),
        ),
      );
}

class ExplorePage extends StatefulWidget {
  final List<Product> products;
  final Set<String> favorites;
  final ValueChanged<Product> onProduct;
  final ValueChanged<Product> onToggleFavorite;
  const ExplorePage(
      {super.key,
      required this.products,
      required this.favorites,
      required this.onProduct,
      required this.onToggleFavorite});
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  String query = '';
  String category = 'Semua';
  @override
  Widget build(BuildContext context) {
    final filtered = widget.products.where((product) {
      final matchesQuery = '${product.name} ${product.farmer}'
          .toLowerCase()
          .contains(query.toLowerCase());
      final matchesCategory = category == 'Semua' ||
          product.category.toLowerCase().contains(category.toLowerCase()) ||
          product.name.toLowerCase().contains(category.toLowerCase());
      return matchesQuery && matchesCategory;
    }).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
        child: Row(children: [
          const Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('JELAJAHI PASAR',
                  style: TextStyle(
                      color: AtaniTheme.green,
                      fontSize: 9,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w900)),
              SizedBox(height: 4),
              Text('Cari bahan terbaik hari ini',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.4)),
            ]),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: AtaniTheme.palePeach,
                borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.tune_rounded, color: AtaniTheme.coral),
          ),
        ]),
      ),
      Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child:
              SearchField(onChanged: (value) => setState(() => query = value))),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
              children: ['Semua', ...productCategories]
                  .map((s) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s),
                        selected: category == s,
                        onSelected: (_) => setState(() => category = s),
                        selectedColor: AtaniTheme.darkGreen,
                        backgroundColor: AtaniTheme.surface,
                        side: BorderSide(
                            color: category == s
                                ? AtaniTheme.darkGreen
                                : AtaniTheme.border),
                        labelStyle: TextStyle(
                            color:
                                category == s ? Colors.white : AtaniTheme.ink,
                            fontSize: 11,
                            fontWeight: FontWeight.w700),
                        showCheckmark: false,
                      )))
                  .toList())),
      const SizedBox(height: 4),
      Expanded(
        child: filtered.isEmpty
            ? const _CatalogEmptyState()
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 13,
                    mainAxisSpacing: 13,
                    childAspectRatio: .66),
                itemCount: filtered.length,
                itemBuilder: (_, i) => ProductCard(
                    product: filtered[i],
                    isFavorite: widget.favorites.contains(filtered[i].name),
                    onFavorite: () => widget.onToggleFavorite(filtered[i]),
                    onTap: () => widget.onProduct(filtered[i]))),
      )
    ]);
  }
}

class _CatalogEmptyState extends StatelessWidget {
  const _CatalogEmptyState();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                  color: AtaniTheme.paleGreen, shape: BoxShape.circle),
              child: const Icon(Icons.search_off_rounded,
                  color: AtaniTheme.darkGreen, size: 32),
            ),
            const SizedBox(height: 14),
            const Text('Belum ada hasil yang cocok',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 5),
            const Text('Coba kata kunci atau kategori lain.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AtaniTheme.muted, fontSize: 12)),
          ]),
        ),
      );
}

class FavoritesPage extends StatelessWidget {
  final List<Product> products;
  final ValueChanged<Product> onProduct, onToggleFavorite;
  final bool Function(Product) isFavorite;
  const FavoritesPage(
      {super.key,
      required this.products,
      required this.onProduct,
      required this.onToggleFavorite,
      required this.isFavorite});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Produk Favorit')),
      body: products.isEmpty
          ? const Center(child: Text('Belum ada produk favorit.'))
          : GridView.builder(
              padding: const EdgeInsets.all(20),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 13,
                  mainAxisSpacing: 13,
                  childAspectRatio: .68),
              itemCount: products.length,
              itemBuilder: (_, i) => ProductCard(
                  product: products[i],
                  isFavorite: isFavorite(products[i]),
                  onFavorite: () => onToggleFavorite(products[i]),
                  onTap: () => onProduct(products[i]))));
}

class WriteReviewPage extends StatefulWidget {
  final Product product;
  final String author;
  const WriteReviewPage(
      {super.key, required this.product, this.author = 'Ghufron'});

  @override
  State<WriteReviewPage> createState() => _WriteReviewPageState();
}

class _WriteReviewPageState extends State<WriteReviewPage> {
  final comment = TextEditingController();
  int rating = 5;

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  void submit() {
    if (comment.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Tulis pengalaman Anda terlebih dahulu.')));
      return;
    }
    Navigator.of(context).pop(ProductReview(
      productName: widget.product.name,
      author: widget.author,
      rating: rating,
      comment: comment.text.trim(),
      createdAt: DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tulis ulasan')),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                    color: AtaniTheme.surface,
                    borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
                    border: Border.all(color: AtaniTheme.border)),
                child: Row(children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                          width: 66,
                          height: 66,
                          child: ProductPhoto(product: widget.product))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(widget.product.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 14))),
                ]),
              ),
              const SizedBox(height: 25),
              const Center(
                  child: Text('Bagaimana kualitas produk ini?',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 17))),
              const SizedBox(height: 13),
              Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                      5,
                      (index) => IconButton(
                            onPressed: () => setState(() => rating = index + 1),
                            icon: Icon(
                                index < rating
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                color: AtaniTheme.coral,
                                size: 38),
                          ))),
              Center(
                  child: Text('$rating dari 5',
                      style: const TextStyle(
                          color: AtaniTheme.muted, fontSize: 12))),
              const SizedBox(height: 22),
              TextField(
                controller: comment,
                minLines: 5,
                maxLines: 8,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'Ceritakan pengalaman Anda',
                    hintText:
                        'Produk segar, kemasan rapi, atau hal lain yang ingin dibagikan...'),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                  onPressed: submit,
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Kirim ulasan')),
            ]),
      );
}

class _ReviewSection extends StatelessWidget {
  final String productName;
  final List<ProductReview> reviews;
  const _ReviewSection({required this.productName, required this.reviews});

  @override
  Widget build(BuildContext context) {
    final shown = reviews.isEmpty
        ? [
            ProductReview(
                productName: productName,
                author: 'Pembeli ATANI',
                rating: 5,
                comment:
                    'Produk segar, sesuai deskripsi, dan dikemas dengan rapi. Akan pesan lagi.',
                createdAt: DateTime.now()),
            ProductReview(
                productName: productName,
                author: 'S***a',
                rating: 4,
                comment: 'Kualitas bagus dan petaninya responsif.',
                createdAt: DateTime.now()),
          ]
        : reviews;
    final average =
        shown.fold<int>(0, (sum, review) => sum + review.rating) / shown.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(
            child: Text('Ulasan pelanggan',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
        Text('${average.toStringAsFixed(1)}/5',
            style: const TextStyle(
                color: AtaniTheme.darkGreen, fontWeight: FontWeight.w900)),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        ...List.generate(
            5,
            (index) => Icon(
                index < average.round()
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                color: AtaniTheme.coral,
                size: 19)),
        const SizedBox(width: 7),
        Text('${reviews.isEmpty ? 24 : reviews.length} ulasan',
            style: const TextStyle(color: AtaniTheme.muted, fontSize: 11)),
      ]),
      const SizedBox(height: 13),
      ...shown.map((review) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
                color: AtaniTheme.background,
                borderRadius: BorderRadius.circular(15)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(
                    radius: 14,
                    backgroundColor: AtaniTheme.paleGreen,
                    child: Text(review.author.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                            color: AtaniTheme.darkGreen,
                            fontSize: 11,
                            fontWeight: FontWeight.w800))),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(review.author,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12))),
                ...List.generate(
                    5,
                    (index) => Icon(
                        index < review.rating
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: AtaniTheme.coral,
                        size: 14)),
              ]),
              const SizedBox(height: 8),
              Text(review.comment,
                  style: const TextStyle(fontSize: 12, height: 1.4)),
            ]),
          )),
    ]);
  }
}

class ProductDetail extends StatefulWidget {
  final Product product;
  final SharedPreferences? prefs;
  final ValueChanged<int> onAdd, onCheckout;
  final bool isFavorite;
  final VoidCallback onToggleFavorite, onShare;
  const ProductDetail(
      {super.key,
      required this.product,
      this.prefs,
      required this.isFavorite,
      required this.onToggleFavorite,
      required this.onShare,
      required this.onAdd,
      required this.onCheckout});
  @override
  State<ProductDetail> createState() => _ProductDetailState();
}

class _ProductDetailState extends State<ProductDetail> {
  int qty = 1;
  late List<ProductReview> reviews;

  @override
  void initState() {
    super.initState();
    reviews = widget.prefs == null
        ? const []
        : ReviewStore(widget.prefs!).forProduct(widget.product.name);
  }

  Future<void> writeReview() async {
    final review = await Navigator.of(context).push<ProductReview>(
      MaterialPageRoute(
          builder: (_) => WriteReviewPage(product: widget.product)),
    );
    if (review == null || widget.prefs == null || !mounted) return;
    await ReviewStore(widget.prefs!).add(review);
    if (mounted) {
      setState(() =>
          reviews = ReviewStore(widget.prefs!).forProduct(widget.product.name));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
            pinned: true,
            expandedHeight: 360,
            backgroundColor: AtaniTheme.surface,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back)),
            actions: [
              IconButton(
                  onPressed: widget.onToggleFavorite,
                  icon: Icon(widget.isFavorite
                      ? Icons.favorite
                      : Icons.favorite_border),
                  color: widget.isFavorite ? AtaniTheme.error : null),
              IconButton(
                  onPressed: widget.onShare,
                  icon: const Icon(Icons.share_outlined))
            ],
            flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: Stack(fit: StackFit.expand, children: [
                  ProductPhoto(product: widget.product),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x33000000),
                          Colors.transparent,
                          Color(0x66000000)
                        ],
                        stops: [0, .45, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    bottom: 22,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                          color: AtaniTheme.surface.withValues(alpha: .94),
                          borderRadius: BorderRadius.circular(11)),
                      child: Text(widget.product.category,
                          style: const TextStyle(
                              color: AtaniTheme.darkGreen,
                              fontSize: 10,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ]))),
        SliverToBoxAdapter(
            child: Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                decoration: const BoxDecoration(
                    color: AtaniTheme.surface,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(28))),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.product.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 28,
                              height: 1.1,
                              letterSpacing: -.7)),
                      const SizedBox(height: 8),
                      const Row(children: [
                        Icon(Icons.star, color: AtaniTheme.coral, size: 17),
                        Text(' 4.8  ·  24 ulasan',
                            style: TextStyle(
                                color: AtaniTheme.muted, fontSize: 12))
                      ]),
                      const SizedBox(height: 16),
                      Text(formatRupiah(productPrice(widget.product)),
                          style: const TextStyle(
                              color: AtaniTheme.darkGreen,
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -.5)),
                      Text('/ ${widget.product.unit}',
                          style: TextStyle(color: AtaniTheme.muted)),
                      const SizedBox(height: 18),
                      Row(children: [
                        _InfoCard(
                            icon: Icons.agriculture_outlined,
                            label: 'Petani',
                            value: widget.product.farmer),
                        const SizedBox(width: 9),
                        const _InfoCard(
                            icon: Icons.location_on_outlined,
                            label: 'Lokasi',
                            value: 'Sumenep'),
                        const SizedBox(width: 9),
                        _InfoCard(
                            icon: Icons.inventory_2_outlined,
                            label: 'Stok',
                            value: widget.product.isOutOfStock
                                ? 'Habis'
                                : '${widget.product.stock} ${widget.product.unit}')
                      ]),
                      if (widget.product.isOutOfStock)
                        Container(
                          margin: const EdgeInsets.only(top: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: const Row(children: [
                            Icon(Icons.info_outline_rounded,
                                color: Color(0xFFDC2626), size: 20),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Stok hasil tani ini sedang habis. Silakan hubungi petani untuk informasi panen segar berikutnya.',
                                style: TextStyle(
                                    color: Color(0xFFB91C1C),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ]),
                        ),
                      const SizedBox(height: 20),
                      const Text('Deskripsi',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(
                          widget.product.description.isNotEmpty
                              ? widget.product.description
                              : 'Hasil pertanian lokal Sumenep dan Pamekasan, dipanen segar dan dipilih langsung dari petani. Kualitas terbaik untuk keluarga Anda.',
                          style:
                              const TextStyle(color: AtaniTheme.muted, height: 1.5)),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () async {
                                final prefs = widget.prefs ??
                                    await SharedPreferences.getInstance();
                                if (!context.mounted) return;
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ChatRoomPage(
                                      farmerName: widget.product.farmer,
                                      farmerPhone: widget.product.phone,
                                      initialProduct: widget.product,
                                      prefs: prefs,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.chat_bubble_rounded,
                                  size: 18),
                              label: const Text('Chat Penjual Sekarang'),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF2AA66F),
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            tooltip: 'Chat via WhatsApp',
                            onPressed: () => WhatsAppHelper.openWhatsApp(
                              phone: widget.product.phone,
                              message: WhatsAppHelper.productInquiryMessage(
                                productName: widget.product.name,
                                farmerName: widget.product.farmer,
                                price: widget.product.price,
                                unit: widget.product.unit,
                              ),
                            ),
                            icon: const Icon(Icons.phone_outlined,
                                color: Color(0xFF16A34A)),
                            style: IconButton.styleFrom(
                              side: const BorderSide(color: Color(0xFF16A34A)),
                              padding: const EdgeInsets.all(12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _ReviewSection(
                          productName: widget.product.name, reviews: reviews),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: writeReview,
                        icon: const Icon(Icons.rate_review_outlined, size: 18),
                        label: const Text('Tulis ulasan produk'),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46)),
                      ),
                      if (!widget.product.isOutOfStock) ...[
                        const SizedBox(height: 16),
                        Row(children: [
                          const Text('Jumlah',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          const Spacer(),
                          IconButton(
                              onPressed: () =>
                                  setState(() => qty = qty > 1 ? qty - 1 : 1),
                              icon: const Icon(Icons.remove_circle_outline)),
                          Text('$qty',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          IconButton(
                              onPressed: () {
                                final maxStock = widget.product.stockNumber.toInt();
                                if (maxStock > 0 && qty >= maxStock) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                          'Maksimal stok tersedia adalah $maxStock ${widget.product.unit}.'),
                                      duration: const Duration(seconds: 1),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  return;
                                }
                                setState(() => qty++);
                              },
                              icon: const Icon(Icons.add_circle_outline,
                                  color: AtaniTheme.green))
                        ]),
                      ],
                    ])))
      ]),
      bottomNavigationBar: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(15),
              child: widget.product.isOutOfStock
                  ? FilledButton(
                      onPressed: null,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.grey.shade400,
                        minimumSize: const Size.fromHeight(50),
                      ),
                      child: const Text('Stok Sedang Habis'),
                    )
                  : Row(children: [
                      Expanded(
                          child: OutlinedButton(
                              onPressed: () => widget.onAdd(qty),
                              child: const Text('Tambah ke Keranjang'))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: FilledButton(
                              onPressed: () => widget.onCheckout(qty),
                              child: const Text('Beli Sekarang')))
                    ]))));
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _InfoCard(
      {required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Expanded(
      child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
              color: AtaniTheme.background,
              borderRadius: BorderRadius.circular(AtaniTheme.radiusSm),
              border: Border.all(color: AtaniTheme.border)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: AtaniTheme.green, size: 18),
            const SizedBox(height: 8),
            Text(label,
                style: const TextStyle(color: AtaniTheme.muted, fontSize: 10)),
            Text(value,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 11))
          ])));
}

class CartPage extends StatefulWidget {
  final List<Product> items;
  final Map<String, int> quantities;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;
  final void Function(String name, int quantity) onQuantityChanged;
  final ValueChanged<List<Product>> onCheckout;
  const CartPage({
    super.key,
    required this.items,
    required this.quantities,
    required this.onRemove,
    required this.onClear,
    required this.onQuantityChanged,
    required this.onCheckout,
  });
  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final Set<String> selected = <String>{};

  @override
  void initState() {
    super.initState();
    selected.addAll(widget.items.map((item) => item.name));
  }

  @override
  void didUpdateWidget(covariant CartPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final names = widget.items.map((item) => item.name).toSet();
    selected.removeWhere((name) => !names.contains(name));
    selected.addAll(widget.items
        .where((item) => !oldWidget.items.any((old) => old.name == item.name))
        .map((item) => item.name));
  }

  void toggleItem(String name, bool value) {
    setState(() => value ? selected.add(name) : selected.remove(name));
  }

  void toggleAll() {
    final allSelected = selected.length == widget.items.length;
    setState(() {
      if (allSelected) {
        selected.clear();
      } else {
        selected.addAll(widget.items.map((item) => item.name));
      }
    });
  }

  Widget _cartItem(Product product) {
    final quantity = widget.quantities[product.name] ?? 1;
    final checked = selected.contains(product.name);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(7, 10, 10, 10),
      decoration: BoxDecoration(
          color: AtaniTheme.surface,
          borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
          border: Border.all(color: AtaniTheme.border)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Checkbox(
          value: checked,
          onChanged: (value) => toggleItem(product.name, value ?? false),
          activeColor: AtaniTheme.green,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          visualDensity: VisualDensity.compact,
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: SizedBox(
              width: 82, height: 82, child: ProductPhoto(product: product)),
        ),
        const SizedBox(width: 11),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 3),
            Text('Segar dari ${product.farmer}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AtaniTheme.muted, fontSize: 10)),
            const SizedBox(height: 7),
            Text('${formatRupiah(productPrice(product))}/${product.unit}',
                style: const TextStyle(
                    color: AtaniTheme.darkGreen,
                    fontWeight: FontWeight.w900,
                    fontSize: 13)),
            const SizedBox(height: 8),
            Row(children: [
              _QuantityButton(
                  icon: Icons.remove_rounded,
                  onTap: () =>
                      widget.onQuantityChanged(product.name, quantity - 1)),
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  child: Text('$quantity',
                      style: const TextStyle(fontWeight: FontWeight.w800))),
              _QuantityButton(
                  icon: Icons.add_rounded,
                  onTap: () =>
                      widget.onQuantityChanged(product.name, quantity + 1)),
              const Spacer(),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onRemove(product.name),
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AtaniTheme.muted, size: 19)),
            ]),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedItems = widget.items
        .where((item) => selected.contains(item.name))
        .toList(growable: false);
    final subtotal = selectedItems.fold<int>(
        0,
        (sum, item) =>
            sum + productPrice(item) * (widget.quantities[item.name] ?? 1));
    final shipping = selectedItems.isEmpty ? 0 : 10000;
    final discount = subtotal >= 100000 ? 5000 : 0;
    final total = subtotal + shipping - discount;
    final groups = <String, List<Product>>{};
    for (final item in widget.items) {
      groups.putIfAbsent(item.farmer, () => <Product>[]).add(item);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Keranjang (${widget.items.length})',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (widget.items.isNotEmpty)
            TextButton(onPressed: widget.onClear, child: const Text('Edit')),
          const SizedBox(width: 7),
        ],
      ),
      body: widget.items.isEmpty
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _EmptyBasketIcon(),
                SizedBox(height: 15),
                Text('Keranjang Anda masih kosong',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                SizedBox(height: 5),
                Text('Produk pilihan Anda akan muncul di sini.',
                    style: TextStyle(color: AtaniTheme.muted, fontSize: 12)),
              ]),
            )
          : Column(children: [
              InkWell(
                onTap: toggleAll,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 5, 18, 8),
                  child: Row(children: [
                    Checkbox(
                        value: selected.length == widget.items.length,
                        tristate: true,
                        onChanged: (_) => toggleAll(),
                        activeColor: AtaniTheme.green,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6))),
                    const Text('Pilih semua',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    const Spacer(),
                    Text('${selected.length} dipilih',
                        style: const TextStyle(
                            color: AtaniTheme.muted, fontSize: 11)),
                  ]),
                ),
              ),
              Container(height: 1, color: AtaniTheme.border),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                  children: [
                    if (widget.items.isNotEmpty)
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            color: AtaniTheme.coral, size: 16),
                        const SizedBox(width: 5),
                        const Expanded(
                            child: Text('Guluk-Guluk, Sumenep',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: AtaniTheme.muted, fontSize: 11))),
                        TextButton(onPressed: () {}, child: const Text('Ubah')),
                      ]),
                    const SizedBox(height: 5),
                    for (final group in groups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 9, bottom: 9),
                        child: Row(children: [
                          Checkbox(
                            value: group.value
                                .every((item) => selected.contains(item.name)),
                            onChanged: (value) {
                              for (final item in group.value) {
                                toggleItem(item.name, value ?? false);
                              }
                            },
                            activeColor: AtaniTheme.green,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6)),
                            visualDensity: VisualDensity.compact,
                          ),
                          Container(
                              width: 25,
                              height: 25,
                              decoration: BoxDecoration(
                                  color: AtaniTheme.paleGreen,
                                  borderRadius: BorderRadius.circular(8)),
                              child: const Icon(Icons.storefront_outlined,
                                  color: AtaniTheme.darkGreen, size: 15)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(group.key,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14))),
                          const Icon(Icons.chevron_right_rounded,
                              color: AtaniTheme.muted, size: 19),
                        ]),
                      ),
                      ...group.value.map(_cartItem),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 13, 18, 18),
                decoration: BoxDecoration(
                    color: AtaniTheme.surface,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(24)),
                    boxShadow: AtaniTheme.shadow),
                child: Row(children: [
                  Checkbox(
                      value: selected.length == widget.items.length,
                      onChanged: (_) => toggleAll(),
                      activeColor: AtaniTheme.green,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                      visualDensity: VisualDensity.compact),
                  const Text('Semua',
                      style: TextStyle(color: AtaniTheme.muted, fontSize: 12)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                        Text(formatRupiah(total),
                            style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                                color: AtaniTheme.darkGreen)),
                        Text('Ongkir: ${formatRupiah(shipping)}',
                            style: const TextStyle(
                                color: AtaniTheme.muted, fontSize: 10)),
                      ])),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: selectedItems.isEmpty
                        ? null
                        : () => widget.onCheckout(selectedItems),
                    style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 19, vertical: 15)),
                    child: Text('Checkout (${selectedItems.length})'),
                  ),
                ]),
              ),
            ]),
    );
  }
}

class _EmptyBasketIcon extends StatelessWidget {
  const _EmptyBasketIcon();
  @override
  Widget build(BuildContext context) => Container(
        width: 82,
        height: 82,
        decoration: const BoxDecoration(
          color: AtaniTheme.paleGreen,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.shopping_bag_outlined,
            size: 36, color: AtaniTheme.green),
      );
}

class _QuantityButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _QuantityButton({required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 27,
          height: 27,
          decoration: BoxDecoration(
            color: AtaniTheme.paleGreen,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AtaniTheme.darkGreen, size: 16),
        ),
      );
}

class _SummaryRow extends StatelessWidget {
  final String label, value;
  final bool bold;
  const _SummaryRow(
      {required this.label, required this.value, this.bold = false});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Text(label,
            style: TextStyle(
                color: bold ? AtaniTheme.ink : AtaniTheme.muted,
                fontWeight: bold ? FontWeight.w800 : FontWeight.normal)),
        const Spacer(),
        Text(value,
            style:
                TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600))
      ]));
}

class CheckoutPage extends StatefulWidget {
  final List<Product> items;
  final Map<String, int> quantities;
  final SharedPreferences prefs;
  const CheckoutPage({
    super.key,
    required this.items,
    required this.quantities,
    required this.prefs,
  });
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  String payment = 'COD';
  bool saving = false;
  late List<DeliveryAddress> addresses;
  DeliveryAddress? selectedAddress;
  Uint8List? paymentProofBytes;
  String? paymentProofBase64;
  final TextEditingController orderNotesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    addresses = AddressStore(widget.prefs).load();
    if (addresses.isNotEmpty) {
      selectedAddress = addresses.firstWhere(
        (address) => address.isPrimary,
        orElse: () => addresses.first,
      );
    }
  }

  @override
  void dispose() {
    orderNotesController.dispose();
    super.dispose();
  }

  Future<void> chooseAddress() async {
    final selected = await Navigator.push<DeliveryAddress>(
      context,
      MaterialPageRoute(
        builder: (_) => AddressBookPage(prefs: widget.prefs, selectMode: true),
      ),
    );
    if (!mounted) return;
    setState(() {
      addresses = AddressStore(widget.prefs).load();
      selectedAddress = selected ??
          (addresses.isEmpty
              ? null
              : addresses.firstWhere(
                  (address) => address.isPrimary,
                  orElse: () => addresses.first,
                ));
    });
  }

  Future<void> pickPaymentProof() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 1024,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        paymentProofBytes = bytes;
        paymentProofBase64 = base64Encode(bytes);
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto bukti transfer belum dapat dibuka.')),
      );
    }
  }

  int get subtotal => widget.items.fold<int>(
        0,
        (sum, product) =>
            sum +
            productPrice(product) * (widget.quantities[product.name] ?? 1),
      );

  double? get distanceKm {
    if (selectedAddress?.latitude == null ||
        selectedAddress?.longitude == null) {
      return null;
    }
    return GeoCalculator.calculateDistanceKm(
      lat1: GeoCalculator.defaultOriginLat,
      lon1: GeoCalculator.defaultOriginLng,
      lat2: selectedAddress!.latitude!,
      lon2: selectedAddress!.longitude!,
    );
  }

  int get shipping {
    if (widget.items.isEmpty) return 0;
    return GeoCalculator.calculateShippingFee(
      destLat: selectedAddress?.latitude,
      destLng: selectedAddress?.longitude,
    );
  }

  int get discount => subtotal >= 100000 ? 5000 : 0;
  int get total => subtotal + shipping - discount;

  Widget _paymentChoice({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color tint,
  }) {
    final selected = payment == value;
    return InkWell(
      onTap: saving ? null : () => setState(() => payment = value),
      borderRadius: BorderRadius.circular(15),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? tint.withValues(alpha: .11) : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected ? tint : AtaniTheme.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: .13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: tint, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style:
                        const TextStyle(fontSize: 10, color: AtaniTheme.muted)),
              ],
            ),
          ),
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_unchecked_rounded,
            color: selected ? tint : AtaniTheme.muted,
            size: 21,
          ),
        ]),
      ),
    );
  }

  Widget _paymentProviderGroup({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color tint,
    required String prefix,
    required List<String> providers,
  }) {
    final selected = payment.startsWith('$prefix · ');
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: selected ? tint.withValues(alpha: .07) : Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: selected ? tint.withValues(alpha: .75) : AtaniTheme.border,
          width: selected ? 1.3 : 1,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: .13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: tint, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style:
                      const TextStyle(color: AtaniTheme.muted, fontSize: 10)),
            ]),
          ),
          if (selected) Icon(Icons.check_circle_rounded, color: tint, size: 20),
        ]),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: providers.map((provider) {
            final value = '$prefix · $provider';
            final isSelected = payment == value;
            return ChoiceChip(
              label: Text(provider),
              selected: isSelected,
              onSelected:
                  saving ? null : (_) => setState(() => payment = value),
              selectedColor: tint.withValues(alpha: .18),
              backgroundColor: Colors.white,
              side: BorderSide(
                color: isSelected ? tint : AtaniTheme.border,
              ),
              labelStyle: TextStyle(
                color: isSelected ? tint : AtaniTheme.ink,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 11,
              ),
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
            );
          }).toList(),
        ),
      ]),
    );
  }

  Future<void> placeOrder() async {
    if (saving || widget.items.isEmpty) return;

    // 1. Validasi Stok Sebelum Buat Pesanan
    for (final item in widget.items) {
      final qty = widget.quantities[item.name] ?? 1;
      if (qty > item.stockNumber) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Stok "${item.name}" tersisa ${item.stock} ${item.unit}. Mohon sesuaikan jumlah pesanan Anda.',
            ),
            backgroundColor: AtaniTheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    if (selectedAddress == null) {
      final loaded = AddressStore(widget.prefs).load();
      if (loaded.isNotEmpty) {
        selectedAddress = loaded.firstWhere(
          (a) => a.isPrimary,
          orElse: () => loaded.first,
        );
      } else {
        final defaultAddr = DeliveryAddress(
          id: 'addr_${DateTime.now().millisecondsSinceEpoch}',
          label: 'Rumah',
          recipient: widget.prefs.getString('name') ?? 'Ghufron',
          phone: '081234567890',
          address: 'Jl. Trunojoyo No. 45, Sumenep',
          detail: 'Pintu gerbang hijau',
          isPrimary: true,
        );
        await AddressStore(widget.prefs).save(defaultAddr);
        setState(() {
          addresses = [defaultAddr];
          selectedAddress = defaultAddr;
        });
      }
    }
    setState(() => saving = true);
    try {
      final id =
          '#ATN${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
      final record = OrderRecord(
        id: id,
        createdAt: DateTime.now(),
        status: 'Diproses',
        payment: payment,
        total: total,
        deliveryRecipient: selectedAddress?.recipient ??
            (widget.prefs.getString('name') ?? 'Pembeli'),
        deliveryPhone: selectedAddress?.phone ?? '081234567890',
        deliveryAddress: selectedAddress != null
            ? [
                selectedAddress!.address,
                if (selectedAddress!.detail.isNotEmpty) selectedAddress!.detail,
              ].join(' · ')
            : 'Sumenep, Madura',
        paymentProof: paymentProofBase64,
        notes: orderNotesController.text.trim(),
        items: widget.items
            .map((product) => OrderLine(
                  product: product,
                  quantity: widget.quantities[product.name] ?? 1,
                ))
            .toList(growable: false),
      );

      // 1. Simpan ke OrderStore lokal
      await OrderStore(widget.prefs).create(record);

      // 2. Potong stok produk di lokal
      final productStore = ProductStore(widget.prefs);
      for (final item in widget.items) {
        final qty = (widget.quantities[item.name] ?? 1).toDouble();
        await productStore.deductStock(item.name, qty);
      }

      // 3. Sinkronkan ke Supabase Cloud bila online
      if (SupabaseBackend.isConfigured) {
        try {
          if (Supabase.instance.client.auth.currentUser != null) {
            await SupabaseMarketplaceStore().createOrder(record);
            if (paymentProofBytes != null) {
              await SupabaseMarketplaceStore().uploadPaymentProof(
                orderNumber: record.id,
                photoBytes: paymentProofBytes!,
                fileName: 'proof.jpg',
              );
            }
          }
        } catch (e) {
          debugPrint('Supabase cloud order sync: $e');
        }
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text('Pesanan $id berhasil dibuat!')),
            ],
          ),
          backgroundColor: const Color(0xFF0B6836),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.of(context).pop(true);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Pesanan belum tersimpan: $err'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Checkout',
                style: TextStyle(fontWeight: FontWeight.w800))),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            children: [
              const Text('Alamat Pengiriman',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              if (selectedAddress == null)
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                      color: AtaniTheme.palePeach,
                      borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    const Icon(Icons.location_on_rounded,
                        color: AtaniTheme.coral),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('Pilih alamat tujuan pesanan')),
                    TextButton(
                        onPressed: chooseAddress,
                        child: Text(addresses.isEmpty ? 'Tambah' : 'Pilih')),
                  ]),
                )
              else
                InkWell(
                  onTap: chooseAddress,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                        color: AtaniTheme.paleBlue,
                        borderRadius: BorderRadius.circular(18)),
                    child: Row(children: [
                      const Icon(Icons.location_on_rounded,
                          color: AtaniTheme.blue),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Flexible(
                                  child: Text(
                                    '${selectedAddress!.recipient} · ${selectedAddress!.label}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800),
                                  ),
                                ),
                                if (selectedAddress!.isPrimary) ...[
                                  const SizedBox(width: 6),
                                  const _AddressBadge(label: 'UTAMA'),
                                ],
                              ]),
                              const SizedBox(height: 3),
                              Text(selectedAddress!.phone,
                                  style: const TextStyle(
                                      color: AtaniTheme.muted, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(
                                '${selectedAddress!.address}${selectedAddress!.detail.isEmpty ? '' : ' · ${selectedAddress!.detail}'}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              if (distanceKm != null) ...[
                                const SizedBox(height: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AtaniTheme.green
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Jarak Pengiriman: ${distanceKm!.toStringAsFixed(1)} km',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AtaniTheme.green),
                                  ),
                                ),
                              ],
                            ]),
                      ),
                      const SizedBox(width: 5),
                      const Icon(Icons.chevron_right_rounded,
                          color: AtaniTheme.blue),
                    ]),
                  ),
                ),
              const SizedBox(height: 22),
              const Text('Produk Pesanan',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 6),
              ...widget.items.map((product) {
                final quantity = widget.quantities[product.name] ?? 1;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                        width: 56,
                        height: 56,
                        child: ProductPhoto(product: product)),
                  ),
                  title: Text(product.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle:
                      Text('$quantity ${product.unit} · ${product.farmer}'),
                  trailing: Text(formatRupiah(productPrice(product) * quantity),
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 12)),
                );
              }),
              const SizedBox(height: 12),
              const Text('Catatan Pesanan (Opsional)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 6),
              TextField(
                controller: orderNotesController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Misal: Titipkan di satpam / packing rapat',
                  hintStyle:
                      const TextStyle(fontSize: 12, color: AtaniTheme.muted),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Metode Pembayaran',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              _paymentChoice(
                value: 'COD',
                title: 'Bayar di tempat',
                subtitle: 'Tunai saat pesanan diterima',
                icon: Icons.payments_outlined,
                tint: const Color(0xFF27845B),
              ),
              const SizedBox(height: 9),
              _paymentProviderGroup(
                title: 'Transfer bank',
                subtitle: 'Pilih bank yang akan digunakan',
                icon: Icons.account_balance_rounded,
                tint: const Color(0xFF476DB5),
                prefix: 'Transfer Bank',
                providers: const [
                  'BRI',
                  'BCA',
                  'BNI',
                  'Mandiri',
                  'BTN',
                  'BSI',
                ],
              ),
              const SizedBox(height: 9),
              _paymentChoice(
                value: 'QRIS',
                title: 'QRIS',
                subtitle: 'Pembayaran dengan kode QR',
                icon: Icons.qr_code_2_rounded,
                tint: const Color(0xFF754DB2),
              ),
              const SizedBox(height: 9),
              _paymentProviderGroup(
                title: 'E-wallet',
                subtitle: 'Pilih dompet digital favorit',
                icon: Icons.account_balance_wallet_outlined,
                tint: const Color(0xFFE46B4E),
                prefix: 'E-wallet',
                providers: const [
                  'DANA',
                  'GoPay',
                  'ShopeePay',
                  'OVO',
                  'LinkAja',
                ],
              ),
              const SizedBox(height: 9),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF6E7),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded,
                        color: Color(0xFF9C7130), size: 17),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pilihan ini dicatat pada pesanan. Detail rekening, QRIS, atau e-wallet dikonfirmasi penjual setelah pesanan diterima.',
                        style: TextStyle(
                            color: Color(0xFF755B32),
                            fontSize: 10,
                            height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              if (payment != 'COD') ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AtaniTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: paymentProofBytes != null
                            ? AtaniTheme.green
                            : Colors.grey.shade300),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            paymentProofBytes != null
                                ? Icons.check_circle_rounded
                                : Icons.upload_file_rounded,
                            color: paymentProofBytes != null
                                ? AtaniTheme.green
                                : AtaniTheme.muted,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Bukti Pembayaran / Transfer',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13)),
                                Text('Upload struk transfer atau bukti bayar QRIS',
                                    style: TextStyle(
                                        color: AtaniTheme.muted, fontSize: 11)),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: pickPaymentProof,
                            icon: const Icon(Icons.add_photo_alternate_rounded,
                                size: 18),
                            label: Text(paymentProofBytes == null
                                ? 'Pilih Bukti'
                                : 'Ganti Foto'),
                          ),
                        ],
                      ),
                      if (paymentProofBytes != null) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            children: [
                              Image.memory(
                                paymentProofBytes!,
                                height: 140,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                              Positioned(
                                top: 6,
                                right: 6,
                                child: InkWell(
                                  onTap: () => setState(() {
                                    paymentProofBytes = null;
                                    paymentProofBase64 = null;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close,
                                        color: Colors.white, size: 16),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const Divider(height: 22),
              _SummaryRow(label: 'Subtotal', value: formatRupiah(subtotal)),
              _SummaryRow(
                  label: distanceKm != null
                      ? 'Ongkir (${distanceKm!.toStringAsFixed(1)} km)'
                      : 'Ongkir',
                  value: formatRupiah(shipping)),
              _SummaryRow(
                  label: 'Diskon belanja',
                  value: discount == 0 ? '—' : '-${formatRupiah(discount)}'),
              const SizedBox(height: 3),
              _SummaryRow(
                  label: 'Total Pembayaran',
                  value: formatRupiah(total),
                  bold: true),
              const SizedBox(height: 17),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: saving ? null : placeOrder,
                  child: saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Buat Pesanan'),
                ),
              ),
            ]),
      );
}

class OrdersPage extends StatefulWidget {
  final SharedPreferences prefs;
  const OrdersPage({super.key, required this.prefs});
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  String filter = 'Semua';
  late List<OrderRecord> orders;

  @override
  void initState() {
    super.initState();
    orders = OrderStore(widget.prefs).load();
    if (SupabaseBackend.isConfigured) unawaited(_loadCloudOrders());
  }

  Future<void> _loadCloudOrders() async {
    try {
      final loaded = await SupabaseMarketplaceStore().loadOrders();
      if (mounted) setState(() => orders = loaded);
    } catch (_) {
      // Keep local history visible if the cloud is temporarily unavailable.
    }
  }

  Future<void> _writeReview(OrderRecord order) async {
    if (order.items.isEmpty) return;
    final review = await Navigator.of(context).push<ProductReview>(
      MaterialPageRoute(
        builder: (_) => WriteReviewPage(product: order.items.first.product),
      ),
    );
    if (review == null) return;
    await ReviewStore(widget.prefs).add(review);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ulasan berhasil dikirim. Terima kasih!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = filter == 'Semua'
        ? orders
        : orders.where((order) => order.status == filter).toList();
    return Scaffold(
      appBar: AppBar(
          title: const Text('Pesanan Saya',
              style: TextStyle(fontWeight: FontWeight.w800))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
          child: _FilterChips(
            items: const ['Semua', 'Diproses', 'Dikirim', 'Selesai'],
            selected: filter,
            onSelect: (value) => setState(() => filter = value),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const Center(
                  child: Text('Belum ada pesanan pada status ini.',
                      style: TextStyle(color: AtaniTheme.muted)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 11),
                  itemBuilder: (_, index) => _SavedOrderCard(
                    order: visible[index],
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => OrderTrackingPage(
                          order: visible[index],
                          prefs: widget.prefs,
                        ),
                      ),
                    ),
                    onWriteReview: visible[index].status == 'Selesai'
                        ? () => _writeReview(visible[index])
                        : null,
                  ),
                ),
        ),
      ]),
    );
  }
}

class OrderTrackingPage extends StatefulWidget {
  final OrderRecord order;
  final SharedPreferences prefs;

  const OrderTrackingPage({
    super.key,
    required this.order,
    required this.prefs,
  });

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage>
    with SingleTickerProviderStateMixin {
  late OrderRecord order = widget.order;
  late final AnimationController routeAnimation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  )..repeat();

  static const route = [
    LatLng(-7.0086, 113.8586),
    LatLng(-7.0800, 113.6500),
    LatLng(-7.1610, 113.4820),
  ];

  @override
  void dispose() {
    routeAnimation.dispose();
    super.dispose();
  }

  Future<void> refreshOrder() async {
    if (SupabaseBackend.isConfigured) {
      try {
        final orders = await SupabaseMarketplaceStore().loadOrders();
        final latest = orders.where((item) => item.id == order.id);
        if (latest.isNotEmpty && mounted) setState(() => order = latest.first);
        return;
      } catch (_) {}
    }
    final latest =
        OrderStore(widget.prefs).load().where((item) => item.id == order.id);
    if (latest.isNotEmpty && mounted) setState(() => order = latest.first);
  }

  int get statusIndex => switch (order.status) {
        'Dikirim' => 1,
        'Selesai' => 2,
        _ => 0,
      };

  String get currentLocation => switch (order.status) {
        'Dikirim' => 'Jalur pengiriman Sumenep–Pamekasan',
        'Selesai' => 'Sudah tiba di alamat tujuan',
        _ => 'Sedang disiapkan oleh petani',
      };

  double get routeProgress => switch (order.status) {
        'Dikirim' => .63,
        'Selesai' => 1,
        _ => .12,
      };

  LatLng _interpolate(double progress) {
    final value = progress.clamp(0, 1).toDouble() * (route.length - 1);
    final index = value.floor().clamp(0, route.length - 2);
    final local = value - index;
    return LatLng(
      route[index].latitude +
          (route[index + 1].latitude - route[index].latitude) * local,
      route[index].longitude +
          (route[index + 1].longitude - route[index].longitude) * local,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Lacak pesanan'),
          actions: [
            IconButton(
              tooltip: 'Perbarui status',
              onPressed: refreshOrder,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: ListView(children: [
          SizedBox(
            height: 285,
            child: AnimatedBuilder(
              animation: routeAnimation,
              builder: (context, _) {
                final movement = order.status == 'Dikirim'
                    ? ((routeAnimation.value - .5).abs() * .08)
                    : 0.0;
                final point = _interpolate(routeProgress + movement);
                return FlutterMap(
                  options: const MapOptions(
                    initialCenter: LatLng(-7.085, 113.650),
                    initialZoom: 9.8,
                    interactionOptions:
                        InteractionOptions(flags: InteractiveFlag.none),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.atani.marketplace',
                    ),
                    PolylineLayer(polylines: [
                      Polyline(
                        points: route,
                        strokeWidth: 5,
                        color: AtaniTheme.green.withValues(alpha: .8),
                      ),
                    ]),
                    MarkerLayer(markers: [
                      Marker(
                        point: route.first,
                        width: 34,
                        height: 34,
                        child: _TrackingMarker(
                            icon: Icons.storefront_rounded,
                            color: AtaniTheme.darkGreen),
                      ),
                      Marker(
                        point: route.last,
                        width: 34,
                        height: 34,
                        child: _TrackingMarker(
                            icon: Icons.home_rounded, color: AtaniTheme.coral),
                      ),
                      Marker(
                        point: point,
                        width: 52,
                        height: 52,
                        child: _TrackingMarker(
                            icon: order.status == 'Selesai'
                                ? Icons.check_rounded
                                : Icons.local_shipping_rounded,
                            color: AtaniTheme.green,
                            large: true),
                      ),
                    ]),
                    RichAttributionWidget(attributions: [
                      TextSourceAttribution('© OpenStreetMap contributors'),
                    ]),
                    Positioned(
                      left: 16,
                      top: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 10),
                        decoration: BoxDecoration(
                          color: AtaniTheme.surface.withValues(alpha: .94),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: AtaniTheme.shadow,
                        ),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('SAAT INI DI',
                                  style: TextStyle(
                                      color: AtaniTheme.muted,
                                      fontSize: 9,
                                      letterSpacing: 1.1,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text(currentLocation,
                                  style: const TextStyle(
                                      color: AtaniTheme.darkGreen,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12)),
                            ]),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 19, 18, 8),
            child: Row(children: [
              const Expanded(
                  child: Text('Status pesanan',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800))),
              _OrderStatusBadge(status: order.status),
            ]),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 18),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: AtaniTheme.paleGreen,
                borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              const Icon(Icons.schedule_rounded,
                  color: AtaniTheme.darkGreen, size: 19),
              const SizedBox(width: 9),
              Expanded(
                  child: Text(
                      order.status == 'Selesai'
                          ? 'Pesanan sudah sampai. Terima kasih sudah berbelanja di ATANI.'
                          : 'Perkiraan tiba 1–2 hari kerja · Status diperbarui oleh petani.',
                      style: const TextStyle(
                          color: AtaniTheme.darkGreen,
                          fontSize: 12,
                          height: 1.35))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
            child: Column(children: [
              _TrackingStep(
                  title: 'Pesanan dibuat',
                  detail: 'Pesanan diterima ATANI',
                  active: statusIndex >= 0,
                  current: statusIndex == 0,
                  icon: Icons.receipt_long_outlined),
              _TrackingStep(
                  title: 'Sedang dikirim',
                  detail: 'Pesanan dibawa menuju alamat Anda',
                  active: statusIndex >= 1,
                  current: statusIndex == 1,
                  icon: Icons.local_shipping_outlined),
              _TrackingStep(
                  title: 'Selesai',
                  detail: 'Pesanan diterima pembeli',
                  active: statusIndex >= 2,
                  current: statusIndex == 2,
                  icon: Icons.check_circle_outline_rounded,
                  last: true),
            ]),
          ),
          if (order.deliveryAddress.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: AtaniTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AtaniTheme.border)),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.location_on_outlined,
                    color: AtaniTheme.coral, size: 18),
                const SizedBox(width: 9),
                Expanded(
                    child: Text(
                        '${order.deliveryRecipient}\n${order.deliveryAddress}',
                        style: const TextStyle(fontSize: 12, height: 1.45))),
              ]),
            ),
          if (order.notes != null && order.notes!.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notes_rounded,
                      color: Colors.amber.shade900, size: 18),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Catatan Pesanan',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: Colors.amber.shade900)),
                        const SizedBox(height: 2),
                        Text(order.notes!,
                            style: const TextStyle(fontSize: 12, height: 1.3)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (order.paymentProof != null && order.paymentProof!.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AtaniTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AtaniTheme.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.receipt_long_rounded,
                      color: AtaniTheme.darkGreen, size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bukti Pembayaran Terlampir',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13)),
                        Text('Struk tersimpan dengan aman',
                            style: TextStyle(
                                color: AtaniTheme.muted, fontSize: 11)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => Dialog(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('Bukti Pembayaran',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16)),
                                const SizedBox(height: 12),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: order.paymentProof!.startsWith('http')
                                      ? Image.network(order.paymentProof!,
                                          fit: BoxFit.contain)
                                      : Image.memory(
                                          base64Decode(order.paymentProof!
                                                  .contains(',')
                                              ? order.paymentProof!
                                                  .split(',')
                                                  .last
                                              : order.paymentProof!),
                                          fit: BoxFit.contain),
                                ),
                                const SizedBox(height: 12),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Tutup'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Lihat'),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      final farmerName = order.items.isNotEmpty
                          ? order.items.first.product.farmer
                          : 'Petani ATANI';
                      final phone = order.items.isNotEmpty
                          ? order.items.first.product.phone
                          : null;
                      final prod = order.items.isNotEmpty
                          ? order.items.first.product
                          : null;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatRoomPage(
                            farmerName: farmerName,
                            farmerPhone: phone,
                            initialProduct: prod,
                            initialOrderId: order.id,
                            prefs: widget.prefs,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.chat_bubble_rounded, size: 20),
                    label: const Text('Chat Penjual Sekarang'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2AA66F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'WhatsApp Cadangan',
                  onPressed: () {
                    final farmerName = order.items.isNotEmpty
                        ? order.items.first.product.farmer
                        : 'Petani ATANI';
                    final phone = order.items.isNotEmpty
                        ? order.items.first.product.phone
                        : null;
                    WhatsAppHelper.openWhatsApp(
                      phone: phone,
                      message: WhatsAppHelper.orderInquiry(
                        orderId: order.id,
                        farmerName: farmerName,
                      ),
                    );
                  },
                  icon: const Icon(Icons.phone_outlined,
                      color: Color(0xFF16A34A)),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFDCFCE7),
                    padding: const EdgeInsets.all(14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
        ]),
      );
}

class _TrackingMarker extends StatelessWidget {
  final IconData icon;
  final Color color;
  final bool large;
  const _TrackingMarker(
      {required this.icon, required this.color, this.large = false});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: large ? 4 : 3),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: .28), blurRadius: 12)
          ],
        ),
        child: Icon(icon, color: Colors.white, size: large ? 24 : 15),
      );
}

class _OrderStatusBadge extends StatelessWidget {
  final String status;
  const _OrderStatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final isDone = status == 'Selesai';
    final isShipping = status == 'Dikirim';
    final background = isDone
        ? AtaniTheme.paleGreen
        : isShipping
            ? AtaniTheme.paleBlue
            : AtaniTheme.palePeach;
    final foreground = isDone
        ? AtaniTheme.darkGreen
        : isShipping
            ? AtaniTheme.blue
            : AtaniTheme.coral;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(10)),
      child: Text(status,
          style: TextStyle(
              color: foreground, fontSize: 10, fontWeight: FontWeight.w800)),
    );
  }
}

class _TrackingStep extends StatelessWidget {
  final String title;
  final String detail;
  final bool active;
  final bool current;
  final bool last;
  final IconData icon;
  const _TrackingStep(
      {required this.title,
      required this.detail,
      required this.active,
      required this.current,
      required this.icon,
      this.last = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: last ? 66 : 82,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 30,
            child: Column(children: [
              Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                      color: active ? AtaniTheme.green : AtaniTheme.border,
                      shape: BoxShape.circle),
                  child: Icon(icon,
                      color: active ? Colors.white : AtaniTheme.muted,
                      size: 15)),
              if (!last)
                Expanded(
                    child: Container(
                        width: 2,
                        color: active
                            ? AtaniTheme.green.withValues(alpha: .45)
                            : AtaniTheme.border)),
            ]),
          ),
          const SizedBox(width: 13),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight:
                              current ? FontWeight.w900 : FontWeight.w700,
                          color: active ? AtaniTheme.ink : AtaniTheme.muted)),
                  if (current) ...[
                    const SizedBox(width: 8),
                    const _PulsingDot()
                  ]
                ]),
                const SizedBox(height: 4),
                Text(detail,
                    style:
                        const TextStyle(color: AtaniTheme.muted, fontSize: 11)),
              ])),
        ]),
      );
}

class _PulsingDot extends StatelessWidget {
  const _PulsingDot();
  @override
  Widget build(BuildContext context) => Container(
      width: 7,
      height: 7,
      decoration:
          const BoxDecoration(color: AtaniTheme.coral, shape: BoxShape.circle));
}

class _SavedOrderCard extends StatelessWidget {
  final OrderRecord order;
  final VoidCallback? onTap;
  final VoidCallback? onWriteReview;
  const _SavedOrderCard({required this.order, this.onTap, this.onWriteReview});

  @override
  Widget build(BuildContext context) {
    final firstLine = order.items.isEmpty ? null : order.items.first;
    final extraCount = order.items.length - 1;
    final statusBackground = switch (order.status) {
      'Selesai' => AtaniTheme.paleGreen,
      'Dikirim' => AtaniTheme.paleBlue,
      _ => AtaniTheme.palePeach,
    };
    final statusForeground = switch (order.status) {
      'Selesai' => AtaniTheme.darkGreen,
      'Dikirim' => AtaniTheme.blue,
      _ => AtaniTheme.coral,
    };
    return Material(
      color: AtaniTheme.surface,
      borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
            border: Border.all(color: AtaniTheme.border),
            boxShadow: AtaniTheme.shadow,
          ),
          child: Column(children: [
            Row(children: [
              Text(order.id,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 12)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                    color: statusBackground,
                    borderRadius: BorderRadius.circular(12)),
                child: Text(order.status,
                    style: TextStyle(
                        color: statusForeground,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ),
            ]),
            const Divider(height: 18),
            if (firstLine != null)
              Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: SizedBox(
                      width: 60,
                      height: 60,
                      child: ProductPhoto(product: firstLine.product)),
                ),
                const SizedBox(width: 11),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(firstLine.product.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          '${firstLine.quantity} ${firstLine.product.unit} · ${firstLine.product.farmer}',
                          style: const TextStyle(
                              color: AtaniTheme.muted, fontSize: 11)),
                      if (extraCount > 0)
                        Text('dan $extraCount produk lainnya',
                            style: const TextStyle(
                                color: AtaniTheme.muted, fontSize: 10)),
                    ])),
                Text(formatRupiah(order.total),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 12)),
              ]),
            if (order.deliveryAddress.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AtaniTheme.paleBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  const Icon(Icons.location_on_rounded,
                      size: 16, color: AtaniTheme.blue),
                  const SizedBox(width: 7),
                  Expanded(
                      child: Text(
                    '${order.deliveryRecipient} · ${order.deliveryPhone}\n${order.deliveryAddress}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, height: 1.35),
                  )),
                ]),
              ),
            ],
            if (onWriteReview != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AtaniTheme.palePeach,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  const Icon(Icons.star_outline_rounded,
                      color: AtaniTheme.coral, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                      child: Text('Ulasan cepat',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12))),
                  ...List.generate(
                      5,
                      (_) => const Padding(
                            padding: EdgeInsets.only(left: 2),
                            child: Icon(Icons.star_border_rounded,
                                color: AtaniTheme.coral, size: 18),
                          )),
                ]),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onWriteReview,
                  icon: const Icon(Icons.rate_review_outlined, size: 17),
                  label: const Text('Tulis ulasan'),
                  style:
                      FilledButton.styleFrom(backgroundColor: AtaniTheme.coral),
                ),
              ),
            ],
            if (onTap != null) ...[
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onTap,
                  icon: Icon(
                    order.status == 'Selesai'
                        ? Icons.receipt_long_outlined
                        : Icons.location_searching_rounded,
                    size: 16,
                  ),
                  label: Text(order.status == 'Selesai'
                      ? 'Lihat detail pesanan'
                      : 'Lacak pesanan'),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Text(
                  '${order.createdAt.day}/${order.createdAt.month}/${order.createdAt.year}',
                  style:
                      const TextStyle(color: AtaniTheme.muted, fontSize: 10)),
              const Spacer(),
              Text(order.payment,
                  style:
                      const TextStyle(color: AtaniTheme.muted, fontSize: 10)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  final List<String> items;
  final String? selected;
  final ValueChanged<String>? onSelect;
  const _FilterChips({required this.items, this.selected, this.onSelect});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
          children: items.map((x) {
        final active = x == (selected ?? items.first);
        return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              onPressed: onSelect == null ? null : () => onSelect!(x),
              label: Text(x),
              backgroundColor: active ? AtaniTheme.paleGreen : Colors.white,
              side: BorderSide(
                  color: active ? AtaniTheme.paleGreen : AtaniTheme.border),
            ));
      }).toList()));
}


class AddressBookPage extends StatefulWidget {
  final SharedPreferences prefs;
  final bool selectMode;
  const AddressBookPage({
    super.key,
    required this.prefs,
    this.selectMode = false,
  });

  @override
  State<AddressBookPage> createState() => _AddressBookPageState();
}

class _AddressBookPageState extends State<AddressBookPage> {
  late final AddressStore store = AddressStore(widget.prefs);
  late List<DeliveryAddress> addresses = store.load();

  Future<void> editAddress([DeliveryAddress? original]) async {
    final result = await Navigator.of(context).push<DeliveryAddress>(
      MaterialPageRoute(
        builder: (_) => _AddressEditorPage(
          original: original,
          isFirstAddress: addresses.isEmpty,
        ),
      ),
    );
    if (result == null || !mounted) return;
    try {
      final saved = await store.save(result);
      if (!saved) throw StateError('Alamat belum tersimpan.');
      final updated = store.load();
      if (widget.selectMode && mounted) {
        final selected = updated.firstWhere(
          (address) => address.id == result.id,
          orElse: () => updated.first,
        );
        Navigator.of(context).pop(selected);
      } else if (mounted) {
        setState(() => addresses = updated);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Alamat belum tersimpan. Coba lagi.')));
    }
  }

  Future<void> deleteAddress(DeliveryAddress address) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus alamat?'),
        content: Text('Alamat ${address.label} akan dihapus dari daftar.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (confirm != true) return;
    await store.delete(address.id);
    if (mounted) setState(() => addresses = store.load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.selectMode ? 'Pilih alamat' : 'Alamat Saya'),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => editAddress(),
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Tambah alamat'),
          backgroundColor: AtaniTheme.green,
          foregroundColor: Colors.white,
        ),
        body: addresses.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: const BoxDecoration(
                          color: AtaniTheme.palePeach, shape: BoxShape.circle),
                      child: const Icon(Icons.location_on_rounded,
                          size: 36, color: AtaniTheme.coral),
                    ),
                    const SizedBox(height: 15),
                    const Text('Belum ada alamat tersimpan',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 6),
                    const Text(
                        'Tambahkan alamat rumah atau kantor untuk mempermudah checkout.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AtaniTheme.muted)),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                        onPressed: () => editAddress(),
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah alamat pertama')),
                  ]),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
                children: addresses.map((address) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 13),
                    decoration: BoxDecoration(
                      color: address.isPrimary
                          ? AtaniTheme.paleGreen
                          : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: address.isPrimary
                              ? AtaniTheme.green.withValues(alpha: .35)
                              : AtaniTheme.border),
                      boxShadow: AtaniTheme.shadow,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: widget.selectMode
                          ? () => Navigator.pop(context, address)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Icon(
                                    address.label
                                            .toLowerCase()
                                            .contains('kantor')
                                        ? Icons.work_outline_rounded
                                        : Icons.home_rounded,
                                    color: AtaniTheme.green),
                                const SizedBox(width: 9),
                                Text(address.label,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                                if (address.isPrimary) ...[
                                  const SizedBox(width: 8),
                                  const _AddressBadge(label: 'UTAMA'),
                                ],
                                const Spacer(),
                                IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => editAddress(address),
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 19)),
                                IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => deleteAddress(address),
                                    icon: const Icon(Icons.delete_outline,
                                        size: 19, color: AtaniTheme.error)),
                              ]),
                              const Divider(height: 14),
                              Text(address.recipient,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              Text(address.phone,
                                  style: const TextStyle(
                                      color: AtaniTheme.muted, fontSize: 12)),
                              const SizedBox(height: 6),
                              Text(address.address,
                                  style: const TextStyle(height: 1.4)),
                              if (address.detail.isNotEmpty)
                                Text('Patokan: ${address.detail}',
                                    style: const TextStyle(
                                        color: AtaniTheme.muted, fontSize: 12)),
                              if (!address.isPrimary && !widget.selectMode)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () async {
                                      await store.setPrimary(address.id);
                                      if (mounted) {
                                        setState(
                                            () => addresses = store.load());
                                      }
                                    },
                                    child: const Text('Jadikan alamat utama'),
                                  ),
                                ),
                            ]),
                      ),
                    ),
                  );
                }).toList(),
              ),
      );
}

class _AddressEditorPage extends StatefulWidget {
  final DeliveryAddress? original;
  final bool isFirstAddress;

  const _AddressEditorPage(
      {required this.original, required this.isFirstAddress});

  @override
  State<_AddressEditorPage> createState() => _AddressEditorPageState();
}

class _AddressEditorPageState extends State<_AddressEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final _label =
      TextEditingController(text: widget.original?.label ?? 'Rumah');
  late final _recipient =
      TextEditingController(text: widget.original?.recipient ?? '');
  late final _phone = TextEditingController(text: widget.original?.phone ?? '');
  late final _address =
      TextEditingController(text: widget.original?.address ?? '');
  late final _detail =
      TextEditingController(text: widget.original?.detail ?? '');
  late bool _isPrimary = widget.original?.isPrimary ?? widget.isFirstAddress;
  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    _latitude = widget.original?.latitude;
    _longitude = widget.original?.longitude;
  }

  @override
  void dispose() {
    _label.dispose();
    _recipient.dispose();
    _phone.dispose();
    _address.dispose();
    _detail.dispose();
    super.dispose();
  }

  Future<void> _pickOnMap() async {
    final picked = await Navigator.of(context).push<MapSelection>(
      MaterialPageRoute(
        builder: (_) => AddressMapPickerPage(
          initialAddress: _address.text,
          initialLatitude: _latitude,
          initialLongitude: _longitude,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _address.text = picked.address;
      _latitude = picked.latitude;
      _longitude = picked.longitude;
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(DeliveryAddress(
      id: widget.original?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      label: _label.text.trim(),
      recipient: _recipient.text.trim(),
      phone: _phone.text.trim(),
      address: _address.text.trim(),
      detail: _detail.text.trim(),
      isPrimary: _isPrimary,
      latitude: _latitude,
      longitude: _longitude,
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title:
              Text(widget.original == null ? 'Tambah alamat' : 'Ubah alamat'),
          actions: [
            TextButton(onPressed: _save, child: const Text('Simpan')),
            const SizedBox(width: 8),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF0F7E9), Color(0xFFFFF7EB)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE5EBDD)),
                ),
                child: Row(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .8),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(Icons.pin_drop_rounded,
                        color: AtaniTheme.green),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Tentukan titik pengiriman',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15)),
                          SizedBox(height: 4),
                          Text('Cari alamat atau pilih langsung di peta.',
                              style: TextStyle(
                                  color: AtaniTheme.muted, fontSize: 12)),
                        ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickOnMap,
                icon: const Icon(Icons.map_outlined),
                label: Text(_latitude == null
                    ? 'Cari alamat di peta'
                    : 'Ubah titik di peta'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48)),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _label,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Label alamat', hintText: 'Rumah, Kantor'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Isi nama alamat'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _recipient,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama penerima'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Isi nama penerima'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Nomor telepon'),
                validator: (value) => value == null ||
                        value.trim().replaceAll(RegExp(r'\D'), '').length < 8
                    ? 'Nomor telepon belum valid'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _address,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Alamat lengkap',
                  hintText: 'Jalan, desa/kelurahan, kecamatan, kota',
                  suffixIcon: IconButton(
                      tooltip: 'Pilih di peta',
                      onPressed: _pickOnMap,
                      icon: const Icon(Icons.map_outlined)),
                ),
                validator: (value) => value == null || value.trim().length < 8
                    ? 'Lengkapi alamat pengiriman'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _detail,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'Patokan / detail (opsional)',
                    hintText: 'Warna pagar, nomor rumah, dan sebagainya'),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Jadikan alamat utama',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                value: _isPrimary,
                activeTrackColor: AtaniTheme.green,
                onChanged: (value) => setState(() => _isPrimary = value),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Simpan alamat'),
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50)),
              ),
              const SizedBox(height: 8),
              const Text(
                  'Alamat disimpan di perangkat ini dan bisa diubah kapan saja.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AtaniTheme.muted, fontSize: 11)),
            ],
          ),
        ),
      );
}

class _AddressBadge extends StatelessWidget {
  final String label;
  const _AddressBadge({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: AtaniTheme.sunshine, borderRadius: BorderRadius.circular(8)),
        child: Text(label,
            style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: AtaniTheme.ink)),
      );
}

class EditProfilePage extends StatefulWidget {
  final String name;
  const EditProfilePage({super.key, required this.name});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final TextEditingController name =
      TextEditingController(text: widget.name);
  final email = TextEditingController(text: 'pengguna@atani.id');
  final phone = TextEditingController(text: '08••••••••••');

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    super.dispose();
  }

  void save() {
    if (name.text.trim().isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Profil berhasil diperbarui.'),
      behavior: SnackBarBehavior.floating,
    ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Edit profil'),
          actions: [TextButton(onPressed: save, child: const Text('Simpan'))],
        ),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              Center(
                child: Stack(children: [
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                        color: AtaniTheme.sunshine,
                        borderRadius: BorderRadius.circular(30)),
                    child: const Icon(Icons.person_rounded,
                        color: AtaniTheme.darkGreen, size: 52),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 31,
                      height: 31,
                      decoration: BoxDecoration(
                          color: AtaniTheme.green,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                              color: AtaniTheme.background, width: 3)),
                      child: const Icon(Icons.camera_alt_outlined,
                          color: Colors.white, size: 15),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 24),
              const Text('INFORMASI AKUN',
                  style: TextStyle(
                      color: AtaniTheme.muted,
                      fontSize: 10,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 9),
              TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Nama lengkap',
                      prefixIcon: Icon(Icons.person_outline))),
              const SizedBox(height: 12),
              TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.mail_outline))),
              const SizedBox(height: 12),
              TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'Nomor telepon',
                      prefixIcon: Icon(Icons.phone_outlined))),
              const SizedBox(height: 24),
              FilledButton.icon(
                  onPressed: save,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Simpan perubahan')),
            ]),
      );
}

class AccountInfoPage extends StatelessWidget {
  final String title;
  final String eyebrow;
  final String description;
  final IconData icon;
  final List<AccountInfoItem> items;

  const AccountInfoPage({
    super.key,
    required this.title,
    required this.eyebrow,
    required this.description,
    required this.icon,
    required this.items,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AtaniTheme.darkGreen, Color(0xFF2D7955)]),
                  borderRadius: BorderRadius.circular(AtaniTheme.radiusLg),
                  boxShadow: AtaniTheme.shadow,
                ),
                child: Row(children: [
                  Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                          color: AtaniTheme.sunshine,
                          borderRadius: BorderRadius.circular(16)),
                      child: Icon(icon, color: AtaniTheme.darkGreen)),
                  const SizedBox(width: 13),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(eyebrow,
                            style: const TextStyle(
                                color: Color(0xFFD7E9DC),
                                fontSize: 9,
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 5),
                        Text(description,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                height: 1.35)),
                      ])),
                ]),
              ),
              const SizedBox(height: 22),
              Container(
                decoration: BoxDecoration(
                    color: AtaniTheme.surface,
                    borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
                    border: Border.all(color: AtaniTheme.border)),
                child: Column(children: [
                  for (var i = 0; i < items.length; i++) ...[
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 5),
                      leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                              color: AtaniTheme.paleGreen,
                              borderRadius: BorderRadius.circular(12)),
                          child: Icon(items[i].icon,
                              color: AtaniTheme.darkGreen, size: 18)),
                      title: Text(items[i].title,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(items[i].subtitle),
                      trailing: const Icon(Icons.chevron_right_rounded,
                          color: AtaniTheme.muted),
                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content:
                                  Text('${items[i].title} siap digunakan.'))),
                    ),
                    if (i < items.length - 1)
                      const Divider(height: 1, indent: 64, endIndent: 14),
                  ],
                ]),
              ),
            ]),
      );
}

class AccountInfoItem {
  final IconData icon;
  final String title;
  final String subtitle;
  const AccountInfoItem(this.icon, this.title, this.subtitle);
}

class ProfilePage extends StatelessWidget {
  final String name, role;
  final SharedPreferences prefs;
  final Future<void> Function() onLogout;
  final VoidCallback? onFavorites;
  final VoidCallback? onAddresses;
  final VoidCallback? onEditProfile;
  final VoidCallback? onOrders;
  final VoidCallback? onSettings;
  final VoidCallback? onHelp;
  final VoidCallback? onProducts;
  final VoidCallback? onStats;
  final VoidCallback? onUsers;
  final VoidCallback? onAdminOrders;

  const ProfilePage({
    super.key,
    required this.name,
    required this.role,
    required this.prefs,
    required this.onLogout,
    this.onFavorites,
    this.onAddresses,
    this.onEditProfile,
    this.onOrders,
    this.onSettings,
    this.onHelp,
    this.onProducts,
    this.onStats,
    this.onUsers,
    this.onAdminOrders,
  });

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFFFEE2E2),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.logout_rounded,
              color: Color(0xFFDC2626), size: 28),
        ),
        title: const Text('Keluar dari Akun?',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        content: const Text(
          'Anda harus masuk kembali untuk mengakses keranjang dan riwayat pesanan Anda.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AtaniTheme.muted, fontSize: 13),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Ya, Keluar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (shouldLogout == true) {
      await onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // 1. Lush Organic Hero Profile Banner
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF064E3B),
                Color(0xFF0D6832),
                Color(0xFF10B981),
              ],
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF064E3B).withValues(alpha: 0.35),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Ambient Decorative Watermark Leaf
              Positioned(
                right: -25,
                top: -30,
                child: Icon(
                  Icons.spa_rounded,
                  size: 145,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Profile Avatar with Camera badge
                      _ProfileAvatar(prefs: prefs, name: name, size: 66),
                      const SizedBox(width: 14),
                      // Name & Badges
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(Icons.location_on_rounded,
                                    size: 13, color: Color(0xFF86EFAC)),
                                const SizedBox(width: 3),
                                Text(
                                  role == 'seller'
                                      ? 'Guluk-Guluk, Sumenep'
                                      : 'Sumenep, Madura',
                                  style: const TextStyle(
                                    color: Color(0xFFD1FAE5),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // Role Badge Pill
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.35),
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    role == 'admin'
                                        ? Icons.shield_rounded
                                        : role == 'seller'
                                            ? Icons.agriculture_rounded
                                            : Icons.verified_user_rounded,
                                    size: 11,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    role == 'admin'
                                        ? 'ADMINISTRATOR'
                                        : role == 'seller'
                                            ? 'MITRA PETANI'
                                            : 'PEMBELI SETIA',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      letterSpacing: 0.8,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Edit Button
                      Material(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: onEditProfile,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                              ),
                            ),
                            child: const Icon(
                              Icons.edit_outlined,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 2. Fintech Wallet & Points Card (Saldo & Koin Tani)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Row(
            children: [
              // Saldo ATANI Pay
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Color(0xFF15803D),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Saldo ATANI',
                            style: TextStyle(
                              color: AtaniTheme.muted,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Rp 50.000',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: AtaniTheme.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 34,
                color: const Color(0xFFE5E7EB),
                margin: const EdgeInsets.symmetric(horizontal: 10),
              ),
              // Koin Tani / Voucher
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.stars_rounded,
                        color: Color(0xFFD97706),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Koin Tani',
                            style: TextStyle(
                              color: AtaniTheme.muted,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '120 Poin',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: AtaniTheme.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. Workflow Tracker Card (Pesanan / Kelola Usaha)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    role == 'admin'
                        ? 'Pusat Kontrol Sistem'
                        : role == 'seller'
                            ? 'Aktivitas Usaha Tani'
                            : 'Pesanan Saya',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AtaniTheme.ink,
                    ),
                  ),
                  InkWell(
                    onTap: role == 'admin'
                        ? (onAdminOrders ?? onOrders)
                        : onOrders,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Row(
                        children: [
                          Text(
                            'Lihat Riwayat',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0D6832),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              size: 16, color: Color(0xFF0D6832)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // 4 Workflow Icons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: role == 'admin'
                    ? [
                        _buildWorkflowItem(
                          icon: Icons.people_outline_rounded,
                          label: 'Pengguna',
                          color: const Color(0xFF2563EB),
                          bg: const Color(0xFFEFF6FF),
                          onTap: onUsers,
                        ),
                        _buildWorkflowItem(
                          icon: Icons.inventory_2_outlined,
                          label: 'Produk',
                          color: const Color(0xFF059669),
                          bg: const Color(0xFFECFDF5),
                          onTap: onProducts,
                        ),
                        _buildWorkflowItem(
                          icon: Icons.receipt_long_outlined,
                          label: 'Pesanan',
                          color: const Color(0xFFD97706),
                          bg: const Color(0xFFFFFBEB),
                          onTap: onAdminOrders ?? onOrders,
                        ),
                        _buildWorkflowItem(
                          icon: Icons.insights_rounded,
                          label: 'Statistik',
                          color: const Color(0xFF7C3AED),
                          bg: const Color(0xFFF5F3FF),
                          onTap: onStats,
                        ),
                      ]
                    : role == 'seller'
                        ? [
                            _buildWorkflowItem(
                              icon: Icons.inventory_2_outlined,
                              label: 'Produk',
                              color: const Color(0xFF059669),
                              bg: const Color(0xFFECFDF5),
                              onTap: onProducts,
                            ),
                            _buildWorkflowItem(
                              icon: Icons.local_shipping_outlined,
                              label: 'Pesanan',
                              color: const Color(0xFF2563EB),
                              bg: const Color(0xFFEFF6FF),
                              onTap: onOrders,
                            ),
                            _buildWorkflowItem(
                              icon: Icons.bar_chart_rounded,
                              label: 'Penjualan',
                              color: const Color(0xFFD97706),
                              bg: const Color(0xFFFFFBEB),
                              onTap: onStats ?? onOrders,
                            ),
                            _buildWorkflowItem(
                              icon: Icons.tune_rounded,
                              label: 'Pengaturan',
                              color: const Color(0xFF7C3AED),
                              bg: const Color(0xFFF5F3FF),
                              onTap: onSettings,
                            ),
                          ]
                        : [
                            _buildWorkflowItem(
                              icon: Icons.account_balance_wallet_outlined,
                              label: 'Belum Bayar',
                              color: const Color(0xFFD97706),
                              bg: const Color(0xFFFFFBEB),
                              onTap: onOrders,
                            ),
                            _buildWorkflowItem(
                              icon: Icons.inventory_2_outlined,
                              label: 'Diproses',
                              color: const Color(0xFF059669),
                              bg: const Color(0xFFECFDF5),
                              onTap: onOrders,
                            ),
                            _buildWorkflowItem(
                              icon: Icons.local_shipping_outlined,
                              label: 'Dikirim',
                              color: const Color(0xFF2563EB),
                              bg: const Color(0xFFEFF6FF),
                              onTap: onOrders,
                            ),
                            _buildWorkflowItem(
                              icon: Icons.star_outline_rounded,
                              label: 'Ulasan',
                              color: const Color(0xFFE11D48),
                              bg: const Color(0xFFFFF1F2),
                              onTap: onOrders,
                            ),
                          ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 4. Section 1: Menu Akun & Aktivitas
        _buildSectionHeader('AKUN & AKTIVITAS'),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              if (role != 'admin') ...[
                _buildMenuItem(
                  icon: Icons.location_on_outlined,
                  iconColor: const Color(0xFF15803D),
                  iconBg: const Color(0xFFDCFCE7),
                  title: 'Alamat Pengiriman',
                  subtitle: 'Atur alamat rumah dan lokasi pengantaran',
                  onTap: onAddresses,
                ),
                const Divider(height: 1, indent: 60),
                _buildMenuItem(
                  icon: Icons.favorite_border_rounded,
                  iconColor: const Color(0xFFE11D48),
                  iconBg: const Color(0xFFFFF1F2),
                  title: 'Produk Favorit',
                  subtitle: 'Hasil tani pilihan yang Anda sukai',
                  onTap: onFavorites,
                ),
                const Divider(height: 1, indent: 60),
              ],
              if (role == 'seller') ...[
                _buildMenuItem(
                  icon: Icons.storefront_outlined,
                  iconColor: const Color(0xFF0D6832),
                  iconBg: const Color(0xFFDCFCE7),
                  title: 'Katalog Produk Saya',
                  subtitle: 'Tambah & perbarui stok hasil tani',
                  onTap: onProducts,
                ),
                const Divider(height: 1, indent: 60),
              ],
              if (role == 'admin') ...[
                _buildMenuItem(
                  icon: Icons.people_outline_rounded,
                  iconColor: const Color(0xFF2563EB),
                  iconBg: const Color(0xFFEFF6FF),
                  title: 'Kelola Pengguna',
                  subtitle: 'Daftar pembeli dan petani mitra ATANI',
                  onTap: onUsers,
                ),
                const Divider(height: 1, indent: 60),
                _buildMenuItem(
                  icon: Icons.inventory_2_outlined,
                  iconColor: const Color(0xFF059669),
                  iconBg: const Color(0xFFECFDF5),
                  title: 'Kelola Produk',
                  subtitle: 'Verifikasi & persetujuan hasil tani',
                  onTap: onProducts,
                ),
                const Divider(height: 1, indent: 60),
              ],
              _buildMenuItem(
                icon: Icons.person_outline_rounded,
                iconColor: const Color(0xFF0284C7),
                iconBg: const Color(0xFFE0F2FE),
                title: 'Edit Profil Saya',
                subtitle: 'Ubah nama, no. HP, dan informasi akun',
                onTap: onEditProfile,
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 5. Section 2: Preferensi & Dukungan
        _buildSectionHeader('PREFERENSI & DUKUNGAN'),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              _buildMenuItem(
                icon: Icons.tune_rounded,
                iconColor: const Color(0xFF6B7280),
                iconBg: const Color(0xFFF3F4F6),
                title: 'Pengaturan Aplikasi',
                subtitle: 'Notifikasi, keamanan, dan preferensi akun',
                onTap: onSettings,
              ),
              const Divider(height: 1, indent: 60),
              _buildMenuItem(
                icon: Icons.support_agent_rounded,
                iconColor: const Color(0xFF7C3AED),
                iconBg: const Color(0xFFF5F3FF),
                title: 'Pusat Bantuan & CS',
                subtitle: 'Pertanyaan umum & panduan bertransaksi',
                onTap: onHelp,
              ),
              const Divider(height: 1, indent: 60),
              _buildMenuItem(
                icon: Icons.info_outline_rounded,
                iconColor: const Color(0xFF0D6832),
                iconBg: const Color(0xFFDCFCE7),
                title: 'Tentang Aplikasi ATANI',
                subtitle: 'Versi 2.0 • Bangga Produk Tani Madura',
                onTap: () {
                  showAboutDialog(
                    context: context,
                    applicationName: 'ATANI Marketplace',
                    applicationVersion: '2.0.0',
                    applicationIcon: const Icon(Icons.eco_rounded,
                        color: Color(0xFF0D6832), size: 40),
                    children: const [
                      Text(
                        'Marketplace digital untuk memberdayakan produk hasil pertanian lokal dari Sumenep dan Pamekasan, Madura.',
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 6. Aesthetic Logout Button
        Material(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: () => _confirmLogout(context),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.logout_rounded,
                      color: Color(0xFFDC2626), size: 19),
                  SizedBox(width: 8),
                  Text(
                    'Keluar dari Akun',
                    style: TextStyle(
                      color: Color(0xFFDC2626),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // 7. Footer App Brand
        Center(
          child: Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.spa_rounded,
                      size: 14, color: const Color(0xFF15803D)),
                  const SizedBox(width: 5),
                  const Text(
                    'ATANI • Pasar Hasil Tani Lokal',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AtaniTheme.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              const Text(
                'Sumenep & Pamekasan, Jawa Timur',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFF9CA3AF),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 2),
      child: Text(
        title,
        style: const TextStyle(
          color: Color(0xFF6B7280),
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildWorkflowItem({
    required IconData icon,
    required String label,
    required Color color,
    required Color bg,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AtaniTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AtaniTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AtaniTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9CA3AF),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatefulWidget {
  final SharedPreferences prefs;
  final String name;
  final double size;
  const _ProfileAvatar({
    required this.prefs,
    required this.name,
    this.size = 54,
  });

  @override
  State<_ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<_ProfileAvatar> {
  static const storageKey = 'atani_profile_photo_v1';
  String? encoded;
  bool selecting = false;

  @override
  void initState() {
    super.initState();
    encoded = widget.prefs.getString(storageKey);
  }

  Future<void> _pickProfileFile() async {
    if (selecting) return;
    setState(() => selecting = true);
    try {
      const typeGroup = XTypeGroup(
        label: 'Foto profil',
        extensions: ['jpg', 'jpeg', 'png', 'webp'],
        mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
      );
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) throw StateError('Foto kosong.');
      final next = base64Encode(bytes);
      if (!await widget.prefs.setString(storageKey, next)) {
        throw StateError('Foto gagal disimpan.');
      }
      if (mounted) setState(() => encoded = next);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Foto tidak dapat diunggah. Pilih JPG, PNG, atau WEBP.')),
      );
    } finally {
      if (mounted) setState(() => selecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ImageProvider? image;
    if (encoded != null && encoded!.isNotEmpty) {
      try {
        image = MemoryImage(base64Decode(encoded!));
      } on FormatException {
        image = null;
      }
    }
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: _pickProfileFile,
              customBorder: const CircleBorder(),
              child: Container(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: const Color(0xFFFBBF24),
                    width: 2.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                  image: image == null
                      ? null
                      : DecorationImage(image: image, fit: BoxFit.cover),
                ),
                child: image != null
                    ? null
                    : Center(
                        child: Text(
                          widget.name.trim().isEmpty
                              ? 'A'
                              : widget.name.trim()[0].toUpperCase(),
                          style: TextStyle(
                            color: const Color(0xFF0D6832),
                            fontSize: s * 0.42,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
              ),
            ),
          ),
          // Camera Edit Badge Icon
          Positioned(
            right: -2,
            bottom: -2,
            child: GestureDetector(
              onTap: _pickProfileFile,
              child: Container(
                width: s * 0.36,
                height: s * 0.36,
                decoration: BoxDecoration(
                  color: const Color(0xFF0D6832),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.8),
                ),
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                  size: s * 0.20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SellerDashboard extends StatelessWidget {
  final String name;
  final SharedPreferences prefs;
  final List<Product> products;
  final VoidCallback onAddProduct;
  final VoidCallback onProducts;
  final VoidCallback onOrders;
  final VoidCallback onEarnings;
  const SellerDashboard({
    super.key,
    required this.name,
    required this.prefs,
    required this.products,
    required this.onAddProduct,
    required this.onProducts,
    required this.onOrders,
    required this.onEarnings,
  });

  @override
  Widget build(BuildContext context) {
    final activeProducts =
        products.where((product) => product.approvalStatus == 'approved');
    final pendingProducts =
        products.where((product) => product.approvalStatus == 'pending');
    final sellerOrders = OrderStore(prefs)
        .load()
        .where(
            (order) => order.items.any((line) => line.product.farmer == name))
        .toList();
    final revenue = sellerOrders.fold<int>(
      0,
      (sum, order) =>
          sum +
          order.items.where((line) => line.product.farmer == name).fold<int>(
              0,
              (lineSum, line) =>
                  lineSum + productPrice(line.product) * line.quantity),
    );
    final latestProducts = products.reversed.take(3).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
      children: [
        Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('RUANG PETANI',
                  style: TextStyle(
                      color: AtaniTheme.green,
                      fontSize: 9,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('Halo, $name 👋',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 20,
                      letterSpacing: -.4,
                      fontWeight: FontWeight.w800)),
            ]),
          ),
          IconButton.filledTonal(
            tooltip: 'Tambah produk',
            onPressed: onAddProduct,
            icon: const Icon(Icons.add_rounded),
          ),
        ]),
        const SizedBox(height: 15),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AtaniTheme.darkGreen,
                Color(0xFF277B59),
                AtaniTheme.green
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: AtaniTheme.shadow,
          ),
          child: Stack(children: [
            const Positioned(
              right: -6,
              top: -8,
              child:
                  Icon(Icons.eco_rounded, size: 92, color: Color(0x22FFFFFF)),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(20)),
                child: const Text('PANEN LOKAL, PASAR LEBIH LUAS',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 13),
              const Text('Hasil panenmu\nsiap dikenal lebih luas.',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      height: 1.1,
                      letterSpacing: -.5,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 7),
              Text('${activeProducts.length} produk sudah tampil di etalase',
                  style:
                      const TextStyle(color: Color(0xFFDDF3E8), fontSize: 11)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onAddProduct,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AtaniTheme.darkGreen,
                  minimumSize: const Size(0, 39),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Tambah produk'),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 22),
        const Text('Ringkasan toko',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 11),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          childAspectRatio: 1.62,
          crossAxisSpacing: 11,
          mainAxisSpacing: 11,
          children: [
            _StatCard('Produk Aktif', '${activeProducts.length}',
                Icons.inventory_2_outlined),
            _StatCard('Perlu Verifikasi', '${pendingProducts.length}',
                Icons.hourglass_top_rounded),
            _StatCard('Pesanan', '${sellerOrders.length}',
                Icons.receipt_long_outlined),
            _StatCard(
                'Pendapatan', formatRupiah(revenue), Icons.payments_outlined),
          ],
        ),
        const SizedBox(height: 21),
        const Text('Akses cepat',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: _DashboardAction(
                  label: 'Produk saya',
                  icon: Icons.storefront_outlined,
                  color: AtaniTheme.green,
                  background: AtaniTheme.paleGreen,
                  onTap: onProducts)),
          const SizedBox(width: 9),
          Expanded(
              child: _DashboardAction(
                  label: 'Pesanan masuk',
                  icon: Icons.local_shipping_outlined,
                  color: AtaniTheme.blue,
                  background: AtaniTheme.paleBlue,
                  onTap: onOrders)),
          const SizedBox(width: 9),
          Expanded(
              child: _DashboardAction(
                  label: 'Pendapatan',
                  icon: Icons.trending_up_rounded,
                  color: AtaniTheme.coral,
                  background: AtaniTheme.palePeach,
                  onTap: onEarnings)),
        ]),
        const SizedBox(height: 22),
        Row(children: [
          const Expanded(
              child: Text('Produk terbaru',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          TextButton(onPressed: onProducts, child: const Text('Lihat semua')),
        ]),
        if (latestProducts.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: AtaniTheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AtaniTheme.border)),
            child: Row(children: [
              const Icon(Icons.spa_outlined, color: AtaniTheme.green),
              const SizedBox(width: 10),
              const Expanded(
                  child: Text('Belum ada produk. Mulai isi etalase tokomu.',
                      style: TextStyle(color: AtaniTheme.muted, fontSize: 12))),
              IconButton(
                  onPressed: onAddProduct,
                  icon: const Icon(Icons.add_circle_rounded,
                      color: AtaniTheme.green)),
            ]),
          )
        else
          ...latestProducts.map((product) => _SellerMiniProduct(
                product: product,
                onTap: onProducts,
              )),
      ],
    );
  }
}

class _DashboardAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;
  const _DashboardAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AtaniTheme.surface,
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(17),
          child: Container(
            constraints: const BoxConstraints(minHeight: 77),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: AtaniTheme.border)),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 32,
                height: 32,
                decoration:
                    BoxDecoration(color: background, shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 17),
              ),
              const SizedBox(height: 6),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: AtaniTheme.ink,
                      fontSize: 9,
                      fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}

class _SellerMiniProduct extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  const _SellerMiniProduct({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final approved = product.approvalStatus == 'approved';
    final pending = product.approvalStatus == 'pending';
    final statusColor = approved
        ? AtaniTheme.green
        : pending
            ? AtaniTheme.blue
            : AtaniTheme.error;
    final statusLabel = approved
        ? 'Tampil'
        : pending
            ? 'Ditinjau'
            : 'Perlu revisi';
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: AtaniTheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AtaniTheme.border)),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: SizedBox(
                    width: 50,
                    height: 50,
                    child: ProductPhoto(product: product)),
              ),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                        '${formatRupiah(productPrice(product))}/${product.unit}',
                        style: const TextStyle(
                            color: AtaniTheme.muted, fontSize: 10)),
                  ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(20)),
                child: Text(statusLabel,
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 9,
                        fontWeight: FontWeight.w800)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _StatCard(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) {
    final tint = switch (label) {
      'Produk' => AtaniTheme.paleGreen,
      'Pesanan' => AtaniTheme.paleBlue,
      'Terjual' => AtaniTheme.palePeach,
      _ => AtaniTheme.lavender,
    };
    final accent = switch (label) {
      'Produk' => AtaniTheme.green,
      'Pesanan' => AtaniTheme.blue,
      'Terjual' => AtaniTheme.coral,
      _ => const Color(0xFF8B69C6),
    };
    return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, tint]),
            borderRadius: BorderRadius.circular(19),
            boxShadow: AtaniTheme.shadow),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: accent, size: 19),
              Text(value,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: accent)),
              Text(label,
                  style: const TextStyle(color: AtaniTheme.muted, fontSize: 11))
            ]));
  }
}

class SellerProducts extends StatelessWidget {
  final List<Product> products;
  final VoidCallback onAdd;
  const SellerProducts({
    super.key,
    required this.products,
    required this.onAdd,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: const Text('Produk Saya',
              style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            Padding(
                padding: const EdgeInsets.only(right: 14),
                child: FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add, size: 17),
                    label: const Text('Tambah')))
          ]),
      body: products.isEmpty
          ? _EmptyProducts(onAdd: onAdd)
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: products
                  .map((p) => Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(19),
                          boxShadow: AtaniTheme.shadow),
                      child: Row(children: [
                        ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                                width: 76,
                                height: 76,
                                child: ProductPhoto(product: p))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(p.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              Text('Rp${p.price}/${p.unit}',
                                  style: const TextStyle(
                                      color: AtaniTheme.muted, fontSize: 12)),
                              Text(
                                  p.approvalStatus == 'pending'
                                      ? 'Menunggu verifikasi admin'
                                      : p.approvalStatus == 'rejected'
                                          ? 'Ditolak admin'
                                          : 'Stok ${p.stock} ${p.unit} · Aktif',
                                  style: TextStyle(
                                      color: p.approvalStatus == 'approved'
                                          ? AtaniTheme.green
                                          : p.approvalStatus == 'rejected'
                                              ? AtaniTheme.error
                                              : AtaniTheme.coral,
                                      fontSize: 11))
                            ])),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Icon(
                                p.approvalStatus == 'approved'
                                    ? Icons.check_circle
                                    : p.approvalStatus == 'rejected'
                                        ? Icons.cancel
                                        : Icons.hourglass_top_rounded,
                                color: p.approvalStatus == 'approved'
                                    ? AtaniTheme.green
                                    : p.approvalStatus == 'rejected'
                                        ? AtaniTheme.error
                                        : AtaniTheme.coral,
                                size: 18),
                            const SizedBox(height: 12),
                            Text(p.category,
                                style: const TextStyle(
                                    color: AtaniTheme.muted, fontSize: 10)),
                          ],
                        )
                      ])))
                  .toList()));
}

class _EmptyProducts extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyProducts({required this.onAdd});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: Color(0xFFEAF5E8),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.inventory_2_outlined,
                  color: AtaniTheme.green, size: 38),
            ),
            const SizedBox(height: 18),
            const Text('Etalase Anda masih kosong',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 7),
            const Text(
                'Tambahkan hasil panen pertama agar pembeli bisa menemukannya.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AtaniTheme.muted, height: 1.5)),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Produk Pertama'),
            ),
          ]),
        ),
      );
}

class AddProductPage extends StatefulWidget {
  final SharedPreferences prefs;
  final String farmer;
  const AddProductPage({
    super.key,
    required this.prefs,
    required this.farmer,
  });
  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _stock = TextEditingController();
  final _description = TextEditingController();
  XFile? photo;
  Uint8List? photoBytes;
  final picker = ImagePicker();
  String category = 'Sayuran';
  String unit = 'kg';
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _recoverCameraResult();
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _stock.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _recoverCameraResult() async {
    try {
      final result = await picker.retrieveLostData();
      if (result.files?.isNotEmpty == true && mounted) {
        final recovered = result.files!.first;
        final bytes = await recovered.readAsBytes();
        if (mounted) {
          setState(() {
            photo = recovered;
            photoBytes = bytes;
          });
        }
      } else if (result.exception != null && mounted) {
        _showMessage('Foto belum bisa dibuka. Coba ambil atau pilih ulang.');
      }
    } on PlatformException {
      // A lost result is optional; the user can still pick a new image.
    }
  }

  Future<void> take(ImageSource source) async {
    try {
      final file = await picker.pickImage(
        source: source,
        imageQuality: 76,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (mounted) {
          setState(() {
            photo = file;
            photoBytes = bytes;
          });
        }
      }
    } on PlatformException catch (error) {
      _showMessage(error.message ?? 'Kamera atau galeri tidak dapat dibuka.');
    } catch (_) {
      _showMessage('Foto tidak dapat dimuat. Silakan coba kembali.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;
    if (photo == null || photoBytes == null) {
      _showMessage('Tambahkan foto produk dari kamera atau galeri.');
      return;
    }
    setState(() => saving = true);
    try {
      final saved = SupabaseBackend.isConfigured
          ? await SupabaseMarketplaceStore().saveProduct(
              name: _name.text.trim(),
              price:
                  int.parse(_price.text.trim().replaceAll(RegExp(r'\D'), '')),
              unit: unit,
              category: category,
              stock: double.parse(_stock.text.trim().replaceAll(',', '.')),
              description: _description.text.trim(),
              farmer: widget.farmer,
              fileName: photo!.name,
              photoBytes: photoBytes!,
            )
          : await ProductStore(widget.prefs).save(
              name: _name.text.trim(),
              price: _price.text.trim(),
              unit: unit,
              category: category,
              stock: _stock.text.trim(),
              description: _description.text.trim(),
              farmer: widget.farmer,
              photoPath: photo!.path,
              photoBytes: photoBytes!,
            );
      if (mounted) Navigator.pop(context, saved);
    } on FileSystemException catch (error) {
      _showMessage(error.message.isEmpty
          ? 'Produk belum tersimpan. Coba lagi.'
          : 'Produk belum tersimpan: ${error.message}');
    } on PlatformException catch (error) {
      _showMessage(error.message ?? 'Foto gagal disimpan. Coba pilih ulang.');
    } catch (_) {
      _showMessage('Produk belum tersimpan. Periksa foto dan coba lagi.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Tambah Produk',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              const Text('Foto Produk',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              Container(
                height: 220,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AtaniTheme.border),
                  boxShadow: AtaniTheme.shadow,
                ),
                child: photo == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined,
                              color: AtaniTheme.green, size: 36),
                          SizedBox(height: 8),
                          Text('Tampilkan hasil panen terbaik Anda',
                              style: TextStyle(color: AtaniTheme.muted)),
                          SizedBox(height: 3),
                          Text('Foto jelas membantu produk lebih menarik',
                              style: TextStyle(
                                  color: AtaniTheme.muted, fontSize: 11)),
                        ],
                      )
                    : Stack(fit: StackFit.expand, children: [
                        Image.memory(photoBytes!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const _ProductImageFallback()),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: IconButton.filledTonal(
                            onPressed: () => setState(() {
                              photo = null;
                              photoBytes = null;
                            }),
                            icon: const Icon(Icons.close_rounded),
                            style: IconButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: .92)),
                          ),
                        ),
                      ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => take(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Ambil Foto'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => take(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Pilih dari Galeri'),
                  ),
                ),
              ]),
              const SizedBox(height: 24),
              const Text('Informasi Produk',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.inventory_2_outlined),
                  hintText: 'Nama Produk',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama produk perlu diisi'
                    : null,
              ),
              const SizedBox(height: 11),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.grid_view_rounded),
                  hintText: 'Kategori',
                ),
                items: productCategories
                    .map((value) =>
                        DropdownMenuItem(value: value, child: Text(value)))
                    .toList(),
                onChanged: (value) =>
                    setState(() => category = value ?? category),
              ),
              const SizedBox(height: 11),
              Row(children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.payments_outlined),
                      hintText: 'Harga (Rp)',
                    ),
                    validator: (value) => value == null ||
                            !RegExp(r'^\d[\d.,]*$').hasMatch(value.trim())
                        ? 'Masukkan harga yang valid'
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: unit,
                    decoration: const InputDecoration(hintText: 'Satuan'),
                    items: const [
                      'kg',
                      'ikat',
                      'buah',
                      'butir',
                      'sisir',
                      'ekor',
                      'pack',
                      'liter',
                      'karung'
                    ]
                        .map((value) =>
                            DropdownMenuItem(value: value, child: Text(value)))
                        .toList(),
                    onChanged: (value) => setState(() => unit = value ?? unit),
                  ),
                ),
              ]),
              const SizedBox(height: 11),
              TextFormField(
                controller: _stock,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.inventory_outlined),
                  hintText: 'Stok tersedia ($unit)',
                ),
                validator: (value) => value == null ||
                        int.tryParse(value.trim()) == null ||
                        int.parse(value.trim()) < 1
                    ? 'Masukkan stok minimal 1'
                    : null,
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 4,
                decoration: const InputDecoration(
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_rounded),
                  hintText: 'Ceritakan kesegaran dan kualitas produk',
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: saving ? null : _saveProduct,
                  child: saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Simpan Produk'),
                ),
              ),
            ],
          ),
        ),
      );
}

class SellerOrders extends StatefulWidget {
  final SharedPreferences prefs;
  const SellerOrders({super.key, required this.prefs});

  @override
  State<SellerOrders> createState() => _SellerOrdersState();
}

class _SellerOrdersState extends State<SellerOrders> {
  late List<OrderRecord> orders;
  String filter = 'Semua';

  @override
  void initState() {
    super.initState();
    orders = OrderStore(widget.prefs).load();
    if (SupabaseBackend.isConfigured) unawaited(_loadCloudOrders());
  }

  Future<void> _loadCloudOrders() async {
    try {
      final loaded = await SupabaseMarketplaceStore().loadOrders();
      if (mounted) setState(() => orders = loaded);
    } catch (_) {}
  }

  Future<void> _setStatus(OrderRecord order, String status) async {
    if (SupabaseBackend.isConfigured) {
      try {
        await SupabaseMarketplaceStore().updateOrderStatus(order.id, status);
      } catch (_) {
        await OrderStore(widget.prefs).updateStatus(order.id, status);
      }
    } else {
      await OrderStore(widget.prefs).updateStatus(order.id, status);
    }
    if (!mounted) return;
    setState(() {
      orders = orders
          .map((item) =>
              item.id == order.id ? item.copyWith(status: status) : item)
          .toList();
    });
  }

  String _nextStatus(String status) => switch (status) {
        'Diproses' => 'Dikirim',
        'Dikirim' => 'Selesai',
        _ => 'Selesai',
      };

  @override
  Widget build(BuildContext context) {
    final visible = filter == 'Semua'
        ? orders
        : orders.where((item) => item.status == filter).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pesanan Masuk',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: visible.isEmpty
          ? const Center(
              child: Text('Belum ada pesanan masuk.',
                  style: TextStyle(color: AtaniTheme.muted)))
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                child: _FilterChips(
                  items: const ['Semua', 'Diproses', 'Dikirim', 'Selesai'],
                  selected: filter,
                  onSelect: (value) => setState(() => filter = value),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, index) {
                    final order = visible[index];
                    final next = _nextStatus(order.status);
                    return Column(children: [
                      _SavedOrderCard(
                        order: order,
                        onTap: () =>
                            Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => OrderTrackingPage(
                              order: order, prefs: widget.prefs),
                        )),
                      ),
                      if (order.status != 'Selesai')
                        Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: FilledButton.icon(
                              onPressed: () => _setStatus(order, next),
                              icon: Icon(next == 'Dikirim'
                                  ? Icons.local_shipping_outlined
                                  : Icons.check_circle_outline),
                              label: Text(next == 'Dikirim'
                                  ? 'Kirim pesanan'
                                  : 'Tandai selesai'),
                            ),
                          ),
                        ),
                    ]);
                  },
                ),
              ),
            ]),
    );
  }
}

class EarningsPage extends StatelessWidget {
  const EarningsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Pendapatan',
                style: TextStyle(fontWeight: FontWeight.w800))),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: AtaniTheme.darkGreen,
                  borderRadius: BorderRadius.circular(22)),
              child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Pendapatan',
                        style: TextStyle(color: Colors.white70)),
                    SizedBox(height: 9),
                    Text('Rp2.450.000',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 25,
                            fontWeight: FontWeight.w800)),
                    SizedBox(height: 8),
                    Text('↑ 12% dari bulan lalu',
                        style:
                            TextStyle(color: Color(0xFFB9F6CA), fontSize: 12)),
                  ])),
          const SizedBox(height: 18),
          const _FilterChips(items: ['Minggu', 'Bulan', 'Tahun']),
          const SizedBox(height: 16),
          Container(
              height: 220,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Penjualan Minggu Ini',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 15),
                    Expanded(
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: List.generate(
                                7,
                                (i) => Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          Container(
                                              width: 21,
                                              height: [
                                                48,
                                                75,
                                                60,
                                                105,
                                                83,
                                                130,
                                                96
                                              ][i]
                                                  .toDouble(),
                                              decoration: BoxDecoration(
                                                  color: i == 5
                                                      ? AtaniTheme.green
                                                      : AtaniTheme.paleGreen,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          7))),
                                          const SizedBox(height: 5),
                                          Text(
                                              [
                                                'S',
                                                'S',
                                                'R',
                                                'K',
                                                'J',
                                                'S',
                                                'M'
                                              ][i],
                                              style: const TextStyle(
                                                  color: AtaniTheme.muted,
                                                  fontSize: 10)),
                                        ])))),
                  ])),
          const SizedBox(height: 15),
          const Row(children: [
            Expanded(
                child: _StatCard(
                    'Produk Terjual', '38', Icons.inventory_2_outlined)),
            SizedBox(width: 10),
            Expanded(
                child: _StatCard('Pesanan', '27', Icons.receipt_long_outlined))
          ]),
        ]),
      );
}

class AdminDashboard extends StatelessWidget {
  final SharedPreferences prefs;
  final VoidCallback onUsers;
  final VoidCallback onProducts;
  final VoidCallback onOrders;
  final VoidCallback onStats;
  const AdminDashboard({
    super.key,
    required this.prefs,
    required this.onUsers,
    required this.onProducts,
    required this.onOrders,
    required this.onStats,
  });

  @override
  Widget build(BuildContext context) {
    final catalog = ProductStore(prefs).load();
    final pendingCount =
        catalog.where((product) => product.approvalStatus == 'pending').length;
    final activeCount =
        catalog.where((product) => product.approvalStatus == 'approved').length;
    final orders = OrderStore(prefs).load();
    final processingCount =
        orders.where((order) => order.status != 'Selesai').length;
    final totalValue = orders.fold<int>(0, (sum, order) => sum + order.total);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
      children: [
        Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('PUSAT KENDALI ATANI',
                  style: TextStyle(
                      color: AtaniTheme.green,
                      fontSize: 9,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              const Text('Admin ATANI',
                  style: TextStyle(
                      fontSize: 20,
                      letterSpacing: -.4,
                      fontWeight: FontWeight.w800)),
            ]),
          ),
          IconButton.filledTonal(
              tooltip: 'Statistik',
              onPressed: onStats,
              icon: const Icon(Icons.insights_rounded)),
        ]),
        const SizedBox(height: 15),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF102B24),
                AtaniTheme.darkGreen,
                Color(0xFF286E52)
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: AtaniTheme.shadow,
          ),
          child: Stack(children: [
            const Positioned(
              right: -9,
              top: -11,
              child: Icon(Icons.admin_panel_settings_rounded,
                  size: 100, color: Color(0x22FFFFFF)),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(20)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.circle, color: Color(0xFF8DE0A8), size: 7),
                  SizedBox(width: 6),
                  Text('SISTEM BERJALAN',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w800)),
                ]),
              ),
              const SizedBox(height: 13),
              const Text('Pasar yang sehat\ndimulai dari kontrol yang baik.',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      height: 1.12,
                      letterSpacing: -.45,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('$pendingCount produk menunggu verifikasi',
                  style:
                      const TextStyle(color: Color(0xFFDDF3E8), fontSize: 11)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onProducts,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AtaniTheme.darkGreen,
                  minimumSize: const Size(0, 39),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.fact_check_outlined, size: 17),
                label: const Text('Tinjau produk'),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 22),
        const Text('Ringkasan marketplace',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 11),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          childAspectRatio: 1.62,
          crossAxisSpacing: 11,
          mainAxisSpacing: 11,
          children: [
            _StatCard(
                'Produk Aktif', '$activeCount', Icons.inventory_2_outlined),
            _StatCard('Menunggu Review', '$pendingCount',
                Icons.hourglass_top_rounded),
            _StatCard('Pesanan Berjalan', '$processingCount',
                Icons.local_shipping_outlined),
            _StatCard('Nilai Pesanan', formatRupiah(totalValue),
                Icons.payments_outlined),
          ],
        ),
        const SizedBox(height: 21),
        const Text('Kelola ATANI',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: _DashboardAction(
                  label: 'Pengguna',
                  icon: Icons.people_outline_rounded,
                  color: AtaniTheme.blue,
                  background: AtaniTheme.paleBlue,
                  onTap: onUsers)),
          const SizedBox(width: 9),
          Expanded(
              child: _DashboardAction(
                  label: 'Produk',
                  icon: Icons.inventory_2_outlined,
                  color: AtaniTheme.green,
                  background: AtaniTheme.paleGreen,
                  onTap: onProducts)),
          const SizedBox(width: 9),
          Expanded(
              child: _DashboardAction(
                  label: 'Pesanan',
                  icon: Icons.receipt_long_outlined,
                  color: AtaniTheme.coral,
                  background: AtaniTheme.palePeach,
                  onTap: onOrders)),
        ]),
        const SizedBox(height: 22),
        Row(children: [
          const Expanded(
              child: Text('Perlu perhatian',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          TextButton(onPressed: onProducts, child: const Text('Lihat semua')),
        ]),
        _ReviewTile(
            title: 'Verifikasi produk',
            subtitle: pendingCount == 0
                ? 'Semua produk sudah ditinjau'
                : '$pendingCount produk menunggu persetujuan',
            icon: Icons.fact_check_outlined,
            onTap: onProducts),
        _ReviewTile(
            title: 'Pesanan marketplace',
            subtitle: processingCount == 0
                ? 'Tidak ada pesanan berjalan'
                : '$processingCount pesanan perlu dipantau',
            icon: Icons.local_shipping_outlined,
            onTap: onOrders),
      ],
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final VoidCallback onTap;
  const _ReviewTile(
      {required this.title,
      required this.subtitle,
      required this.icon,
      required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Material(
          color: AtaniTheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AtaniTheme.border)),
              child: Row(children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                      color: AtaniTheme.paleGreen, shape: BoxShape.circle),
                  child: Icon(icon, color: AtaniTheme.green, size: 19),
                ),
                const SizedBox(width: 11),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: const TextStyle(
                              color: AtaniTheme.muted, fontSize: 10))
                    ])),
                const Icon(Icons.chevron_right_rounded,
                    color: AtaniTheme.muted, size: 18),
              ]),
            ),
          ),
        ),
      );
}

class AdminProductsPage extends StatefulWidget {
  final SharedPreferences prefs;
  const AdminProductsPage({super.key, required this.prefs});

  @override
  State<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends State<AdminProductsPage> {
  late List<Product> products;
  String filter = 'Menunggu';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    products = ProductStore(widget.prefs).load();
    if (SupabaseBackend.isConfigured) {
      unawaited(_loadCloudProducts());
    } else {
      loading = false;
    }
  }

  Future<void> _loadCloudProducts() async {
    try {
      final loaded = await SupabaseMarketplaceStore().loadProducts();
      if (mounted) {
        setState(() {
          products = loaded;
          loading = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Produk cloud belum dapat dimuat: $error')));
    }
  }

  Future<void> review(Product product, String status) async {
    final id = product.id;
    if (id == null) return;
    final saved = SupabaseBackend.isConfigured
        ? await SupabaseMarketplaceStore()
            .reviewProduct(id, status)
            .then((_) => true)
            .catchError((_) => false)
        : await ProductStore(widget.prefs).setApprovalStatus(id, status);
    if (!mounted) return;
    setState(() {
      products = SupabaseBackend.isConfigured
          ? products
              .map((item) => item.id == id
                  ? Product(
                      item.name,
                      item.farmer,
                      item.price,
                      item.unit,
                      item.image,
                      category: item.category,
                      stock: item.stock,
                      description: item.description,
                      id: item.id,
                      approvalStatus: status,
                    )
                  : item)
              .toList()
          : ProductStore(widget.prefs).load();
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(saved
          ? status == 'approved'
              ? '${product.name} disetujui dan tampil di katalog.'
              : '${product.name} ditolak.'
          : 'Status produk belum tersimpan. Coba lagi.'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final visible = products.where((product) {
      if (filter == 'Semua') return true;
      if (filter == 'Menunggu') return product.approvalStatus == 'pending';
      if (filter == 'Disetujui') return product.approvalStatus == 'approved';
      return product.approvalStatus == 'rejected';
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verifikasi Produk',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
          child: _FilterChips(
            items: const ['Menunggu', 'Disetujui', 'Ditolak', 'Semua'],
            selected: filter,
            onSelect: (value) => setState(() => filter = value),
          ),
        ),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : visible.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.inventory_2_outlined,
                            size: 46, color: AtaniTheme.green),
                        const SizedBox(height: 12),
                        Text(filter == 'Menunggu'
                            ? 'Tidak ada produk menunggu verifikasi'
                            : 'Belum ada produk di kategori ini'),
                      ]),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final product = visible[index];
                        final pending = product.approvalStatus == 'pending';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 13),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: AtaniTheme.shadow,
                          ),
                          child: Column(children: [
                            Row(children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 70,
                                  height: 70,
                                  child: ProductPhoto(product: product),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(product.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    Text(
                                        '${product.farmer} · ${product.category}',
                                        style: const TextStyle(
                                            color: AtaniTheme.muted,
                                            fontSize: 11)),
                                    const SizedBox(height: 4),
                                    Text('Rp${product.price}/${product.unit}',
                                        style: const TextStyle(
                                            color: AtaniTheme.darkGreen,
                                            fontWeight: FontWeight.w700)),
                                    if (product.description.isNotEmpty)
                                      Text(product.description,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              color: AtaniTheme.muted,
                                              fontSize: 11)),
                                  ],
                                ),
                              ),
                            ]),
                            if (pending) ...[
                              const SizedBox(height: 12),
                              Row(children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        review(product, 'rejected'),
                                    icon: const Icon(Icons.close_rounded),
                                    label: const Text('Tolak'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () =>
                                        review(product, 'approved'),
                                    icon: const Icon(Icons.check_rounded),
                                    label: const Text('Setujui'),
                                  ),
                                ),
                              ]),
                            ] else ...[
                              const Divider(height: 18),
                              Row(children: [
                                Icon(
                                  product.approvalStatus == 'approved'
                                      ? Icons.check_circle
                                      : Icons.cancel,
                                  size: 17,
                                  color: product.approvalStatus == 'approved'
                                      ? AtaniTheme.green
                                      : AtaniTheme.error,
                                ),
                                const SizedBox(width: 7),
                                Text(product.approvalStatus == 'approved'
                                    ? 'Disetujui · tampil di katalog'
                                    : 'Ditolak · tidak tampil di katalog'),
                              ]),
                            ],
                          ]),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}

class AdminListPage extends StatelessWidget {
  final String title;
  final IconData icon;
  const AdminListPage({super.key, required this.title, required this.icon});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        const _FilterChips(items: ['Semua', 'Pending', 'Aktif', 'Ditolak']),
        const SizedBox(height: 14),
        ...[
          'Pak Ahmad',
          'Ibu Siti',
          'Pak Hasan',
          'Pak Budi'
        ].map((n) => Container(
            margin: const EdgeInsets.only(bottom: 11),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              CircleAvatar(
                  backgroundColor: AtaniTheme.paleGreen,
                  child: Icon(icon, color: AtaniTheme.green)),
              const SizedBox(width: 11),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(n,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const Text('Guluk-Guluk, Sumenep · 4 produk',
                        style: TextStyle(color: AtaniTheme.muted, fontSize: 11))
                  ])),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                      color: n == 'Pak Budi'
                          ? const Color(0xFFFFF7ED)
                          : AtaniTheme.paleGreen,
                      borderRadius: BorderRadius.circular(10)),
                  child: Text(n == 'Pak Budi' ? 'Pending' : 'Aktif',
                      style: TextStyle(
                          color: n == 'Pak Budi'
                              ? const Color(0xFFEA580C)
                              : AtaniTheme.darkGreen,
                          fontSize: 10,
                          fontWeight: FontWeight.w700)))
            ])))
      ]));
}
