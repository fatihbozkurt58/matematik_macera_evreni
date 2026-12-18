# iOS 1.0.3 (49) — 13 Aralık 2026

## Kapsam

Android'de giderilen ada/bölüm kilit hataları ortak Dart öğrenme motoru ve paketlenmiş katalog üzerinden iOS'a da uygulanır. Mevcut ilerleme ve yıldız kayıtları korunur. Yeni iOS regresyonunda ayrı Keychain servis adı kullanılır.

## Doğrulama

- iPhone 17 Pro / iOS 26.5 simülatöründe `integration_test/island_progression_test.dart` geçti. Beş sınıftaki 109 bölüm gerçek LocalLearning motoru ve paketlenmiş sorularla tamamlandı; her bölümden sonra Keychain'den ilerleme yeniden yüklenerek doğrulandı. Üç bölüm tamamlandığında dördüncü bölümün etkinliği ve sonraki adanın bütün bölümlerinin kilitli olduğu arayüzde kontrol edildi.
- Önceki Android aşamasında 78 işlevsel Flutter testi ve statik analiz geçti. Mağaza simgesi golden referans farkı ayrı doğrulama raporunda kayıtlıdır.

## Sertifika yenileme

J2Z6CW4DZD ekibinin 22 Kasım 2026'da sona eren Apple Development ve Apple Distribution sertifikalarının yerine yeni sertifikalar oluşturuldu. İkisi de 13 Aralık 2027'ye kadar geçerlidir. Bu sertifikalar ekip düzeyindedir; her uygulamanın provisioning profili ayrıca yeni sertifikayla eşleşmelidir. Diğer uygulamaların profilleri bu çalışmada değiştirilmedi.

Yeni sertifikalar mevcut kullanıcı login anahtarlığına kuruldu; `security find-identity -v -p codesigning` iki geçerli imzalama kimliğini doğruladı. Matematik uygulaması için `Matematik App Store 2026-12` dağıtım profili oluşturulup Xcode profil dizinine kuruldu. Profil yalnızca `com.fatihbozkurt.matematik` uygulamasını kapsar ve TestFlight/App Store dağıtımı içindir.

Xcode Apple Accounts ekranı `Failed to retrieve development teams` hatası veriyor. Tarayıcıdaki Apple Developer ve App Store Connect oturumları çalışıyor. Üretim arşivi yerel yeni sertifika ve profile bağlanarak hazırlanıyor.

## Xcode doğrulaması

Xcode Apple Accounts ekip erişimi yeniden çalışır duruma geldi. Manage Certificates ekranında 13.12.2026 tarihli yeni sertifikalar görüldü. Xcode `ARCHIVE SUCCEEDED` ve `EXPORT SUCCEEDED` sonuçları doğrulandı. Arşiv uygulamasının derin imza doğrulaması sistem anahtarlığına erişilerek başarılı oldu. Yeni dağıtım sertifikasıyla imzalanan arşiv sürümü 1.0.3 (49), Bundle ID `com.fatihbozkurt.matematik` olarak doğrulandı.

IPA: `build/ios/ipa/1.0.3-49/Matematik Macera Evreni.ipa`.

IPA SHA-256: `2f894346fa2de76428c36b1ccd5bf2a5d230acbc26a291b0ccc6f6a2846321ef`.

## TestFlight yüklemesi

13 Aralık 2026 saat 21:56'da Xcode yükleme işlemi başarıyla tamamlandı (`Upload succeeded`, `EXPORT SUCCEEDED`). App Store Connect > TestFlight > Build Uploads ekranında Version 1.0.3, Build (49), Processing kaydı görüldü. Bu durum yüklemenin Apple tarafından alındığını, Apple'ın derleme işlemesinin sürdüğünü gösterir. App Store incelemesine gönderilmedi.

Yükleme sırasında Apple, Firebase/abseil/gRPC gibi üçüncü taraf çerçevelerin bazı dSYM dosyalarının bulunmadığını bildirdi. Yükleme kabul edildi; bu çerçevelerdeki çökmelerin sembolleştirilmesi sınırlı olabilir. Ayrıca Nisan 2027'den itibaren iOS 27 SDK gerekeceğine dair ileri tarihli SDK uyarısı verildi.

Geçici derleme anahtarlığı kaldırıldı ve önceki login anahtarlığı arama listesi geri yüklendi. Sertifikalar ve özel anahtarlar kalıcı login anahtarlığında korunuyor; iki geçerli imzalama kimliği yeniden doğrulandı. Geçici özel anahtar ve içe aktarma dosyaları temizlendi.

TestFlight: https://appstoreconnect.apple.com/teams/dfd5eccf-710e-41fd-aba6-4b759e8c345b/apps/6837216069/testflight/ios

## Kalıcı Xcode imzalama ayarları

Runner ve RunnerTests için 24 yapılandırmada J2Z6CW4DZD ekibi kaydedildi. Geliştirme yapılandırmaları Automatic / Apple Development kullanır. Runner Release ve Release-prod yapılandırmaları Manual / Apple Distribution ve Matematik App Store 2026-12 profiline bağlandı. Xcode Signing & Capabilities ekranında Debug için yeni Apple Development kimliği ve Release-prod için yeni dağıtım sertifikası/profili hatasız görüldü. xcodebuild showBuildSettings ile üretim ayarları doğrulandı.
