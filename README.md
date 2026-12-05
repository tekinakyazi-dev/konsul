# Konsül — Nöbetçi Konsültan Rehberi

Android (Play Store) ve Web'de çalışan, gerçek zamanlı nöbetçi konsültan hekim rehberi. Flutter + Supabase.

## Hazır olanlar
| Parça | Durum |
|---|---|
| Veritabanı (Supabase, Frankfurt) | Kuruldu, 70 bölüm yüklü, canlı güncelleme açık |
| Kod | Flutter 3.50 ile derlendi, kod kontrolü ve test geçti |
| Android | `Konsul.apk` (telefona doğrudan kurulur), `Konsul-PlayStore.aab` (Play Store'a yüklenir, imzalı) |
| Web | `Konsul-web.zip` (hazır site dosyaları) |
| Paket adı | `com.konsulrehber.app` |
| Uygulama adı / ikon | Konsül / yeşil zemin üzerine beyaz artı |

## Özellikler
- Bölümler dahili, cerrahi ve destek olarak gruplanır. Bölüm adı veya hekim adıyla arama yapılabilir.
- Herkes konsültan ekler, düzenler, siler; değişiklik anında herkesin ekranına düşer.
- Eksik bölümü herkes ekleyebilir. Bölüm silmek yalnızca Supabase panelinden yapılabilir.
- Kırmızı işaret o gün girilmemiş bölümleri gösterir. "Sadece girilmemiş bölümler" filtresi ve doluluk çubuğu vardır.
- Hekim kartında tek dokunuşla arama ve numara kopyalama butonu bulunur.
- Dünkü liste tek tuşla bugüne kopyalanabilir.
- Nöbet günü 08:00'de değişir (`lib/config.dart` → `shiftChangeHour`).
- Her ekleme, düzenleme ve silme `consultant_history` tablosuna yazılır. Supabase → Table Editor'den bakılıp geri alınabilir.

## 1) Web sürümünü yayına alma (iPhone kullanıcıları için) — yaklaşık 2 dakika
1. https://app.netlify.com/drop adresini açın; ücretsiz hesap açın veya giriş yapın.
2. `Konsul-web.zip` dosyasını açın (zip'ten çıkarın) ve içindeki klasörü sayfaya sürükleyin.
3. Size `https://xxxx.netlify.app` gibi bir adres verilir. Site ayarlarından adı `konsul` gibi bir şeyle değiştirebilirsiniz.
4. iPhone'da Safari ile bu adresi açıp Paylaş → **Ana Ekrana Ekle** yapınca uygulama gibi çalışır.

## 2) Google Play'e yükleme
1. https://play.google.com/console adresinde geliştirici hesabı açın (tek seferlik 25 $).
2. **Uygulama oluştur** → Ad: Konsül, Dil: Türkçe, Uygulama, Ücretsiz.
3. Test → **Kapalı test** veya **Üretim** → Yeni sürüm → `Konsul-PlayStore.aab` dosyasını yükleyin.
4. "Play Uygulama İmzalama" önerildiğinde kabul edin.
5. Mağaza girişi için:
   - Kısa açıklama: "Nöbetçi konsültan hekimler, bölüm bölüm ve canlı."
   - İkon: `assets/icon.png` (512×512'ye küçültün).
   - Ekran görüntüsü: APK'yı telefonunuza kurup ekran görüntüsü alın.
6. Gizlilik politikası adresi zorunludur. Uygulama kişisel veri olarak yalnızca hekimlerin adını ve iş telefonunu tutar; buna göre kısa bir sayfa hazırlayın.

**ÖNEMLİ:** `Konsul-imza-anahtari.zip` içindeki `.jks` dosyası ve şifre Play'e yapacağınız sonraki güncellemeler için gereklidir. Güvenli bir yerde (ör. Google Drive) saklayın, kimseyle paylaşmayın.

## 3) Bilgisayarda geliştirmeye devam etmek
```bash
cd konsul
flutter pub get
flutter run -d chrome        # web
flutter run                  # bağlı Android telefon
```
Güncelleme yayınlamak için:
1. `pubspec.yaml` içindeki `version: 1.0.0+1` satırını artırın (ör. `1.0.1+2`).
2. İmza anahtarını `android/app/upload-keystore.jks` olarak kopyalayın.
3. `android/key.properties` dosyasını oluşturun:
```
storePassword=ŞİFRE
keyPassword=ŞİFRE
keyAlias=upload
storeFile=upload-keystore.jks
```
4. Ardından:
```bash
flutter build appbundle --release   # Play Store
flutter build web --release         # Netlify'a yeniden sürükleyin
```
GitHub'daki gizli `konsul` deposuna kod gönderdiğinizde (push) uygulama otomatik olarak derlenir ve sonuç Releases bölümüne düşer.

## Güvenlik notu
Telefon numaraları uygulamayı açan herkes tarafından görülebilir. Erişimi yalnızca hastane çalışanlarıyla sınırlamak için Supabase Auth ile `@selcuk.edu.tr` e-posta girişi eklenebilir. Bu durumda RLS kurallarındaki `using (true)` ifadesi `auth.role() = 'authenticated'` olarak değiştirilir.

## Dosya yapısı
```
lib/main.dart                     tema, Türkçe dil, Supabase bağlantısı
lib/config.dart                   Supabase adresi/anahtarı, uygulama adı, nöbet değişim saati
lib/data/models.dart              Bölüm ve konsültan modelleri
lib/data/repo.dart                canlı veri akışları, ekle/düzenle/sil
lib/screens/home_screen.dart      bölüm listesi, arama, eksik filtresi
lib/screens/department_screen.dart  bölümün konsültanları
lib/widgets/consultant_form.dart  ekleme/düzenleme formu
lib/widgets/date_bar.dart         nöbet günü seçici
supabase/schema.sql               veritabanı (yeniden kurmak gerekirse)
tool/prepare_platforms.py         Android/Web ayarları (CI kullanır)
.github/workflows/build.yml       otomatik derleme
```
