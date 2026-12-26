import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config.dart';
import '../theme.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/scene.dart';

/// Servis panosuna asılacak davet QR kodu: okutan kişi kayıt ekranına gelir.
class InviteScreen extends StatelessWidget {
  const InviteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Davet QR kodu')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(spacing: 18, children: [
              // Yazdırılabilir kart
              Container(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
                decoration: BoxDecoration(
                  color: petrolDeep,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Column(spacing: 14, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 10, children: [
                    const KonsulMark(size: 40, tile: null),
                    Text(AppConfig.appName,
                        style: t.headlineSmall?.copyWith(color: Colors.white, fontSize: 26)),
                  ]),
                  Text('Nöbetçi konsültanlar cebinizde',
                      style: t.titleSmall?.copyWith(color: Colors.white.withValues(alpha: 0.85))),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                    child: QrImageView(
                      data: AppConfig.webUrl,
                      size: 230,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: petrolDeep),
                      dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square, color: petrolDeep),
                    ),
                  ),
                  Text('Kamerayla okutun, kayıt olun',
                      style: t.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text('Kaydınız yönetici onayından sonra açılır.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                ]),
              ),
              SelectableText(AppConfig.webUrl,
                  textAlign: TextAlign.center, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700)),
              KButton(
                label: 'Bağlantıyı kopyala',
                icon: Icons.link_rounded,
                onTap: () {
                  Clipboard.setData(const ClipboardData(text: AppConfig.webUrl));
                  toast(context, 'Bağlantı kopyalandı');
                },
              ),
              Text('Panoya asmak için bu ekranın görüntüsünü alıp yazdırabilirsiniz.',
                  textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
      ),
    );
  }
}
