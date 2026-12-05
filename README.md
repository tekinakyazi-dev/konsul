# Konsül — Nöbetçi Konsültan Rehberi

Flutter ile yazılmış, **Android (Play Store)** ve **Web** üzerinde çalışan, gerçek zamanlı konsültan hekim rehberi.

- Hastanedeki tüm bölümler (dahili, cerrahi, destek; yan dallar dahil) hazır gelir.
- Herkes konsültan ekler, düzenler, siler; değişiklik **anında herkesin ekranına düşer** (Supabase Realtime).
- Listede olmayan bölümü herkes ekleyebilir. Bölüm silmek yalnızca yönetici panelinden yapılabilir.
- Nöbet günü saat 08:00'de değişir: gece 03:00'te açan kişi dünkü gece nöbetçisini görür (`lib/config.dart`).
- "Sadece girilmemiş bölümler" filtresi ve doluluk çubuğu, o gün eksik kalan bölümleri gösterir.
- "Dünkü listeyi kopyala" butonu, değişmeyen rotasyonları tek dokunuşla taşır.
- Her ekleme, düzenleme ve silme `consultant_history` tablosuna yazılır; yanlışlıkla silinen kayıt geri alınabilir.

## 1) Supabase — HAZIR
Proje `konsul` (Frankfurt) kuruldu; tablolar ve 70 bölüm yüklü.
URL ve anahtar `lib/config.dart` içine yazıldı, `--dart-define` vermenize gerek yok.
(Sıfırdan kurmak gerekirse `supabase/schema.sql` dosyasını SQL Editor'de çalıştırın.)

## 2) Flutter projesini oluşturma
```bash
cd konsul
flutter create --org com.konsul --project-name konsul --platforms=android,web .
flutter pub get
```
(`flutter create .` mevcut `lib/` ve `pubspec.yaml` dosyalarını korur, yalnızca android/ ve web/ klasörlerini ekler.)

### Android ayarı: `android/app/src/main/AndroidManifest.xml`
`<manifest>` içine, `<application>` etiketinin **üstüne** ekleyin:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<queries>
  <intent>
    <action android:name="android.intent.action.DIAL" />
    <data android:scheme="tel" />
  </intent>
</queries>
```
Uygulama adı için `<application android:label="Konsül" ...>` yazın.

## 3) Çalıştırma
```bash
flutter run -d chrome  
flutter run -d android
```

## 4) Yayınlama
**Play Store (AAB):**
```bash
flutter build appbundle --release
```
İmzalama anahtarı (keystore) için: https://docs.flutter.dev/deployment/android

**Web (iPhone kullanıcıları için):**
```bash
flutter build web --release
```
`build/web` klasörünü Netlify, Vercel, Firebase Hosting veya GitHub Pages'e yükleyin (hepsinin ücretsiz planı var).
iPhone'da Safari → Paylaş → **Ana Ekrana Ekle** yapılınca uygulama gibi açılır.

## Güvenlik notu
Telefon numaraları uygulamayı açan herkes tarafından görülebilir. Erişimi yalnızca hastane çalışanlarıyla sınırlamak için iki seçenek var:
- Supabase Auth ile `@selcuk.edu.tr` e-posta adresine giriş zorunluluğu (en güvenlisi), ya da
- Ekipte paylaşılan bir giriş kodu.
Bunlardan biri eklenecekse RLS kurallarındaki `using (true)` ifadesi `auth.role() = 'authenticated'` olarak değiştirilir.

## Dosya yapısı
```
lib/
  main.dart                  tema, Türkçe dil, Supabase başlatma
  config.dart                URL/anahtar, uygulama adı, nöbet değişim saati
  data/models.dart           Department, Consultant
  data/repo.dart             gerçek zamanlı akışlar, ekleme, düzenleme, silme
  screens/home_screen.dart   bölüm listesi, arama, eksik bölüm filtresi
  screens/department_screen.dart  bölümün konsültanları, ara/kopyala/düzenle/sil
  widgets/consultant_form.dart    ekleme/düzenleme formu
  widgets/date_bar.dart           nöbet günü seçici
supabase/schema.sql          tablolar, kurallar, realtime, başlangıç bölüm listesi
```
