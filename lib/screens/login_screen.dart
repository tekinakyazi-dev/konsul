import 'package:flutter/material.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/scene.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  bool _register = false;
  bool _hide = true;
  KState _state = KState.idle;
  String? _error;
  String? _info;
  bool _settled = false;

  /// Ambulans açılıştan sonra bir kez geçer.
  late final _ride = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));

  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _name = TextEditingController();
  final _dept = TextEditingController();
  final _phone = TextEditingController();
  String _title = 'Asistan Dr.';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_settled) return;
    _settled = true;
    settleScene(context, SceneView.login(MediaQuery.sizeOf(context), sceneHour(currentShiftDate())));
    final lights = SceneScope.of(context).lights;
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      lights.showSample();
      if (!calmMotion) _ride.forward();
    });
  }

  @override
  void dispose() {
    _ride.dispose();
    for (final c in [_email, _pass, _pass2, _name, _dept, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: CustomScrollView(slivers: [
        SceneHeader(
          ride: _ride,
          top: const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Row(spacing: 12, children: [
                KonsulMark(size: 40, tile: null),
                Expanded(child: HeadTitle(size: 36, child: Text(AppConfig.appName))),
              ]),
              SizedBox(height: 2),
              HeadNote(AppConfig.slogan),
            ]),
          ),
          bar: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 428),
              child: SegmentGroup<bool>(
              onDark: true,
              height: 52,
              items: const [(false, 'Giriş yap'), (true, 'Kayıt ol')],
              value: _register,
              onChanged: (v) => setState(() {
                _register = v;
                _error = null;
                _info = null;
              }),
            ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: HeaderWidth(
            max: 460,
            child: Padding(
              padding: EdgeInsets.fromLTRB(0, 14, 0, MediaQuery.paddingOf(context).bottom + 28),
              child: AutofillGroup(
                child: Theme(
                  data: Theme.of(context).copyWith(
                      inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(fillColor: cs.card)),
                  child: Form(
                  key: _form,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                    AnimatedSize(
                      duration: calmMotion ? Duration.zero : const Duration(milliseconds: 380),
                      curve: Curves.easeInOutCubicEmphasized,
                      alignment: Alignment.topCenter,
                      child: !_register
                          ? const SizedBox(width: double.infinity)
                          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                              TextFormField(
                                controller: _name,
                                decoration: const InputDecoration(labelText: 'Ad soyad'),
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                validator: (v) =>
                                    (v == null || v.trim().length < 5) ? 'Adınızı ve soyadınızı yazın' : null,
                              ),
                              DropdownButtonFormField<String>(
                                initialValue: _title,
                                borderRadius: BorderRadius.circular(18),
                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                                items: memberTitles.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                                onChanged: (v) => setState(() => _title = v!),
                                decoration: const InputDecoration(labelText: 'Unvan'),
                              ),
                              TextFormField(
                                controller: _dept,
                                decoration:
                                    const InputDecoration(labelText: 'Bölümünüz', hintText: 'Örn. Acil Tıp'),
                                textInputAction: TextInputAction.next,
                                validator: (v) => (v == null || v.trim().length < 3) ? 'Bölümünüzü yazın' : null,
                              ),
                              TextFormField(
                                controller: _phone,
                                decoration: const InputDecoration(labelText: 'Telefon (yalnızca yönetici görür)'),
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.telephoneNumber],
                                validator: (v) => (v == null || v.replaceAll(RegExp(r'\D'), '').length < 10)
                                    ? 'Telefon numaranızı yazın'
                                    : null,
                              ),
                            ]),
                    ),
                    TextFormField(
                      controller: _email,
                      decoration: const InputDecoration(labelText: 'E-posta'),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      validator: (v) =>
                          (v == null || !v.contains('@') || !v.contains('.')) ? 'Geçerli bir e-posta yazın' : null,
                    ),
                    TextFormField(
                      controller: _pass,
                      obscureText: _hide,
                      decoration: InputDecoration(
                        labelText: 'Şifre',
                        suffixIcon: IconButton(
                          tooltip: _hide ? 'Şifreyi göster' : 'Şifreyi gizle',
                          icon: Icon(_hide ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                          onPressed: () => setState(() => _hide = !_hide),
                        ),
                      ),
                      autofillHints: const [AutofillHints.password],
                      validator: (v) => (v == null || v.length < 6) ? 'En az 6 karakter olmalı' : null,
                      onFieldSubmitted: (_) => _register ? null : _submit(),
                    ),
                    if (_register)
                      TextFormField(
                        controller: _pass2,
                        obscureText: _hide,
                        decoration: const InputDecoration(labelText: 'Şifre, bir kez daha'),
                        validator: (v) => v != _pass.text ? 'Şifreler aynı değil' : null,
                      ),
                    if (_error != null)
                      Text(_error!, style: TextStyle(color: cs.error, fontWeight: FontWeight.w700)),
                    if (_info != null)
                      Text(_info!, style: TextStyle(color: cs.good, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    KButton(
                      label: _register ? 'Kayıt ol' : 'Giriş yap',
                      height: 58,
                      fontSize: 17,
                      state: _state,
                      onTap: _state == KState.idle ? _submit : null,
                    ),
                    if (_register)
                      Text('Kaydınız yönetici onayından sonra açılır.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant)),
                  ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Future<void> _submit() async {
    if (_state != KState.idle || !_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _state = KState.busy;
      _error = null;
      _info = null;
    });
    try {
      if (_register) {
        final needsConfirm = await Repo.instance.signUp(
          email: _email.text,
          password: _pass.text,
          fullName: _name.text,
          title: _title,
          department: _dept.text,
          phone: _phone.text,
        );
        if (needsConfirm && mounted) {
          setState(() {
            _register = false;
            _info = 'Kaydınız alındı. E-postanıza gelen bağlantıya dokunun, sonra giriş yapın.';
          });
        }
      } else {
        await Repo.instance.signIn(_email.text, _pass.text);
        if (mounted) setState(() => _state = KState.done);
        return;
      }
    } catch (e) {
      if (mounted) setState(() => _error = trError(e));
    }
    if (mounted) setState(() => _state = KState.idle);
  }
}
