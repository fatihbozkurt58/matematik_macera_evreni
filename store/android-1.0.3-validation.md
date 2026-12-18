# Android 1.0.3 (49) — 13 Aralık 2026

## Düzeltme

İçerik üreticisi, eklenen l04/l05/l06 bölümlerini sınıf listesinin sonuna ekliyordu. Bölümler artık adaların mevcut sırasını koruyarak ada içinde sayısal bölüm sırasıyla oluşturulur. Yerel öğrenme motoru, bir bölümü açmadan önce listedeki bütün önceki bölümlerin en az iki yıldızla tamamlanmasını ister. Hatalı eski sıralamada kazanılan yıldızlar ve deneme sayıları silinmez; eksik önkoşullar tamamlandığında mevcut başarılar kullanılmaya devam eder.

Değişen dosyalar: `tool/build_content_package.mjs`, `assets/learning/bank.json`, `lib/features/learning/local_learning.dart`, `test/local_learning_test.dart`, `integration_test/island_progression_test.dart`, `pubspec.yaml`.

## Doğrulama

- Flutter analyze: sorun yok.
- 78 işlevsel Flutter testi: geçti (sıralı çalıştırma).
- Samsung SM-N970F fiziksel cihaz: `integration_test/island_progression_test.dart` geçti. Beş sınıfta toplam 109 bölüm, gerçek LocalLearning motoru ve paketlenmiş sorularla tamamlandı; her bölümden sonra Android şifreli depolamasından yeniden yükleme doğrulandı. Üç bölüm sonrası dördüncü bölümün etkinliği ve ikinci adadaki beş bölümün kilitli olması arayüzde kontrol edildi. Test ayrı dev uygulamasında, ayrı depolama anahtarı önekiyle çalıştı.
- Mağaza ekran görüntüsü testi: mevcut simge görseli ile eski golden referansı farklı; referanslar değiştirilmedi. Tam test grubunun bütünü yeşil değildir. İlk paralel çalışmada iki işlevsel testte zamanlama kaynaklı başarısızlık görüldü; ayrıntılı ve sıralı çalıştırmada geçtiler.
- Üretim AAB: release/prod, 1.0.3 (49), 66.1 MB. İmza doğrulandı; 8 yerel kütüphane için 16 KiB ELF hizalaması doğrulandı.
- AAB SHA-256: `fff9fbd3340d29e4d5322008145844c2c0e579f459cb9e25a40f3b95aa193892`.

## Derleme notu

Flutter 3.47.5 ile cihaz testinden sonra `flutter build appbundle --release --flavor prod --build-name=1.0.3 --build-number=49` kullanılmalı. `--no-pub` otomatik Android eklenti kaydında geliştirme amaçlı integration_test kaydını bırakabilir; normal komut release kaydını doğru üretir. Üretim ve cihaz testi derlemeleri aynı anda çalıştırılmamalı.

Mevcut çalışma alanı çok sayıda önceden yapılmış, commit edilmemiş değişiklik içerdiğinden bu işlem sırasında toplu commit/push yapılmadı.

## Cihazda elle deneme

Normal uygulama girişini kullanan dev APK 1.0.3 (49), bağlı Samsung cihaza `adb install -r` ile başarıyla kuruldu. Paket: `com.fatihbozkurt.matematik.dev`. Play Store uygulamasının paketi ayrıdır.

## Google Play gönderimi

1.0.3 (49) AAB Chrome üzerinden Google Play Console üretim kanalına yüklendi. Sürüm notları kaydedildi ve tam kullanıma sunma seçeneğiyle inceleme gönderimi onaylandı. Konsolun son görülen durumu: **İncelenmekte olan değişiklikler**. Google'ın hızlı kontrolleri sürüyor; başarıyla tamamlanınca inceleme devam edecek. Mevcut ülke kapsamı Türkiye; Türkiye ekleme değişikliği de gönderimde yer alıyor. Yönetilen yayınlama kapalı olduğundan onaylanan sürüm otomatik yayınlanacak.

Konsol: https://play.google.com/console/u/0/developers/4772204281048396959/app/4975336276397531464/publishing
