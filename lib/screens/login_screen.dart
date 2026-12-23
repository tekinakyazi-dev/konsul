import 'package:flutter/material.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _register = false;
  bool _busy = false;
  bool _hide = true;
  String? _error;
  String? _info;

  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _name = TextEditingController();
  final _dept = TextEditingController();
  final _phone = TextEditingController();
  String _title = 'Asistan Dr.';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF14A99B), Color(0xFF0B6E69), Color(0xFF053F3C)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(color: cs.primary.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10)),
                        ],
                      ),
                      child: Icon(Icons.add, size: 52, color: cs.onPrimary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(AppConfig.appName,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                  Text(AppConfig.slogan,
                      textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Giriş yap'), icon: Icon(Icons.login)),
                      ButtonSegment(value: true, label: Text('Kayıt ol'), icon: Icon(Icons.person_add)),
                    ],
                    selected: {_register},
                    onSelectionChanged: (v) => setState(() {
                      _register = v.first;
                      _error = null;
                      _info = null;
                    }),
                  ),
                  const SizedBox(height: 16),
                  if (_register) ...[
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Ad Soyad', prefixIcon: Icon(Icons.badge_outlined)),
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => (v == null || v.trim().length < 5) ? 'Adınızı ve soyadınızı girin' : null,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _title,
                      items: memberTitles.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                      onChanged: (v) => setState(() => _title = v!),
                      decoration: const InputDecoration(labelText: 'Unvan', prefixIcon: Icon(Icons.school_outlined)),
                    ),
                    TextFormField(
                      controller: _dept,
                      decoration: const InputDecoration(
                          labelText: 'Bölümünüz', hintText: 'Örn. Acil Tıp', prefixIcon: Icon(Icons.local_hospital_outlined)),
                      validator: (v) => (v == null || v.trim().length < 3) ? 'Bölümünüzü yazın' : null,
                    ),
                    TextFormField(
                      controller: _phone,
                      decoration: const InputDecoration(
                          labelText: 'Telefon (yönetici görür)', prefixIcon: Icon(Icons.phone_outlined)),
                      keyboardType: TextInputType.phone,
                      validator: (v) => (v == null || v.replaceAll(RegExp(r'\D'), '').length < 10)
                          ? 'Telefon numaranızı girin'
                          : null,
                    ),
                  ],
                  TextFormField(
                    controller: _email,
                    decoration: const InputDecoration(labelText: 'E-posta', prefixIcon: Icon(Icons.alternate_email)),
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    validator: (v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Geçerli bir e-posta girin' : null,
                  ),
                  TextFormField(
                    controller: _pass,
                    obscureText: _hide,
                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                    autofillHints: const [AutofillHints.password],
                    validator: (v) => (v == null || v.length < 6) ? 'En az 6 karakter' : null,
                    onFieldSubmitted: (_) => _register ? null : _submit(),
                  ),
                  if (_register)
                    TextFormField(
                      controller: _pass2,
                      obscureText: _hide,
                      decoration: const InputDecoration(labelText: 'Şifre (tekrar)', prefixIcon: Icon(Icons.lock_outline)),
                      validator: (v) => v != _pass.text ? 'Şifreler aynı değil' : null,
                    ),
                  const SizedBox(height: 20),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_error!, style: TextStyle(color: cs.error), textAlign: TextAlign.center),
                    ),
                  if (_info != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_info!, style: TextStyle(color: cs.primary), textAlign: TextAlign.center),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : Text(_register ? 'Kayıt ol' : 'Giriş yap'),
                  ),
                  if (_register)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'Kaydınız yönetici onayından sonra aktif olur.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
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
            _info = 'Kayıt alındı. E-postanıza gelen bağlantıya tıklayıp sonra giriş yapın.';
          });
        }
      } else {
        await Repo.instance.signIn(_email.text, _pass.text);
      }
    } catch (e) {
      if (mounted) setState(() => _error = trError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
