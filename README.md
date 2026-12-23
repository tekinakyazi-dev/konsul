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

## Yeni özellikler (v1.0.15)
- **Pano sekmesi:** bugünkü doluluk, son 14 gün grafiği, katkı sıralaması, son 7 günde hiç girilmeyen bölümler, nöbet türleri.
- **Sık baktıklarım:** bölüm kartındaki yıldızla en üste sabitleme.
- **İletişim menüsü:** hekime dokununca Ara, SMS, WhatsApp, Kopyala.
- **Excel'den toplu yükleme:** Giriş → "Excel'den toplu yükle". Şablon: `Konsul-Nobet-Sablonu.xlsx`. CSV de olur.
- **Günlük hatırlatma (Android):** Profil → Hatırlatma. Sık baktığınız bölümlerin hepsi girildiyse o gün bildirim gelmez.
- **Ana ekran widget'ı (Android):** ana ekrana basılı tutun → Widget'lar → Konsül. Uygulama her açıldığında güncellenir.
- **Değişiklik geçmişi (yönetici):** Profil → Değişiklik geçmişi → Geri al. **Kurulum:** Supabase → konsul projesi → SQL Editor'de `supabase/gecmis.sql` dosyasını bir kez çalıştırın.
- **Davet QR kodu:** Profil → Davet QR kodu; yazdırıp panoya asın.

## Hesaplar ve yönetici onayı
- Uygulamayı yalnızca **kayıt olup yönetici tarafından onaylanan** kişiler kullanabilir.
- **İlk kayıt olan kişi otomatik olarak yönetici olur.** Uygulamayı dağıtmadan önce ilk hesabı siz açın.
- Yeni kayıtlar "Onay bekleniyor" ekranında kalır. Yönetici Profil → Üyelik onayları ekranından onaylar ya da reddeder. Onaylanan kişinin ekranı kendiliğinden açılır.
- Yönetici başka üyeleri de yönetici yapabilir ve bir üyenin erişimini kaldırabilir.
- Konsültan kaydındaki "Güncelleyen" bilgisi, kaydı yapan hesaptan otomatik yazılır.
- Supabase → Authentication → Sign In / Providers → Email ekranında **"Confirm email"** seçeneğini kapatın. Onayı zaten yönetici veriyor; ücretsiz planın e-posta gönderim limiti de saatte birkaç e-postayla sınırlı.

## Ekranlar
- **Güncel:** Nöbetçi konsültanlar bölüm bölüm listelenir. Yalnızca görüntüleme içindir; her hekimin yanında Ara butonu vardır, numaraya uzun basınca kopyalanır.
- **Giriş:** Konsültan ekleme ve düzenleme ekranı. Eksik bölümler öne çıkar ve doluluk yüzdesi gösterilir.
- **Profil:** Hesap bilgisi, tema seçimi (Sistem/Açık/Koyu), yönetici işlemleri ve çıkış.
- Telefonda alt menü, bilgisayarda (web) yan menü kullanılır.

## Özellikler
- Bölümler dahili, cerrahi ve destek olarak gruplanır. Bölüm adı veya hekim adıyla arama yapılabilir.
- Onaylı her üye konsültan ekler, düzenler, siler; değişiklik anında herkesin ekranına düşer.
- Eksik bölümü herkes ekleyebilir. Bölüm silmek yalnızca Supabase panelinden yapılabilir.
- Kırmızı işaret o gün girilmemiş bölümleri gösterir. "Sadece girilmemiş bölümler" filtresi ve doluluk çubuğu vardır.
- Hekim kartında tek dokunuşla arama ve numara kopyalama butonu bulunur.
- Dünkü liste tek tuşla bugüne kopyalanabilir.
- Nöbet günü 08:00'de değişir (`lib/config.dart` → `shiftChangeHour`).
- Her ekleme, düzenleme ve silme `consultant_history` tablosuna yazılır. Supabase → Table Editor'den bakılıp geri alınabilir.

## 1) Web sürümü
Adres: **https://tekinakyazi-dev.github.io/konsul/**
Koda her değişiklik gönderildiğinde site otomatik güncellenir (`gh-pages` dalı).
GitHub → Settings → Pages → Source: *Deploy from a branch*, Branch: `gh-pages` / `(root)` olmalı.

### Alternatif: Netlify (yaklaşık 2 dakika)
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

## Dosya yapısı
```
lib/main.dart                     tema, Türkçe dil, Supabase bağlantısı
lib/config.dart                   Supabase adresi/anahtarı, uygulama adı, nöbet değişim saati
lib/data/models.dart              Bölüm ve konsültan modelleri
lib/data/repo.dart                canlı veri akışları, ekle/düzenle/sil
lib/theme.dart                    renkler, tema (açık/koyu)
lib/screens/auth_gate.dart        giriş / onay bekleme yönlendirmesi
lib/screens/login_screen.dart     giriş ve kayıt
lib/screens/shell.dart            alt/yan menü
lib/screens/board_page.dart       Güncel: nöbetçileri görme
lib/screens/manage_page.dart      Giriş: eksik bölümler, ekleme
lib/screens/department_screen.dart  bölüm bazında ekle/düzenle/sil
lib/screens/profile_page.dart     Profil, tema, çıkış
lib/screens/admin_screen.dart     üyelik onayları
lib/widgets/consultant_form.dart  ekleme/düzenleme formu
lib/widgets/date_bar.dart         nöbet günü seçici
supabase/schema.sql               veritabanı (yeniden kurmak gerekirse)
tool/prepare_platforms.py         Android/Web ayarları (CI kullanır)
.github/workflows/build.yml       otomatik derleme
```
