# Çocuklara yönelik veri kullanımı beyanı

Bu envanter Firebase tabanlı mevcut uygulama kodunu esas alır. Konsol beyanı, gönderilecek üretim paketinin etkin sağlayıcıları ve gerçek veri akışı doğrulandıktan sonra girilir.

| Veri | Amaç | Kullanıcıyla ilişkisi |
| --- | --- | --- |
| E-posta adresi | Hesap, doğrulama, şifre sıfırlama | Hesaba bağlı |
| Firebase UID ve rumuz | Profil, oturum ve hesap güvenliği | Hesaba bağlı |
| Sınıf, avatar, oturum, doğruluk, yıldız ve puan | Sınıfa uygun içerik, oyun ilerlemesi ve sıralama | Hesaba bağlı |
| App Check doğrulama ve istek güvenliği bilgileri | Uygulama bütünlüğü, kötüye kullanım önleme | Firebase ve platform sağlayıcısının gerçek işlemine göre doğrulanır |

Uygulama 1–5. sınıf öğrencilerine yöneliktir. Hedef yaş, Google Play Families ve Apple Kids beyanlarında gerçek kitleyi yansıtmalıdır. Uygulamada reklam, reklam amaçlı takip, sohbet veya konum toplama özelliği bulunmuyor. Sıralama, diğer öğrencilerin kimliklerini kullanıcıya açıklamaz. Firebase Auth ve App Check altyapısının çocuklara ait kimlik ve cihaz sinyallerini nasıl işlediği, mağazaların çocuk verisi kuralları kapsamında ayrıca doğrulanır. Üretim kayıt akışı kapalı tutulur.

Google Play için hesap silme web bağlantısı mağaza formuna girilir. Apple için hesap silme uygulamadaki Kaşifim ekranından başlatılır. Gizlilik politikası her iki konsola eklenir. Her iki mağazanın veri beyanı, kod ve SDK incelemesiyle eşleşmelidir.

- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Google Play Families](https://support.google.com/googleplay/android-developer/answer/9893335)
- [Google Play Data safety](https://support.google.com/googleplay/android-developer/answer/10787469)
- [Google Play hesap silme](https://support.google.com/googleplay/android-developer/answer/13327111)

## E-postasız kaşif profili ve sıralama

1.0.2 (46) yerel öğrenci profilinde hazır takma ad, sınıf ve öğrenme ilerlemesi cihazda kalır. E-posta ve sosyal kimlik sağlayıcısı kullanılmaz. Bu profil uygulama içinden silinebilir. Önceki e-postalı test paketlerinin kayıtlarına yukarıdaki envanter uygulanır.

Çevrim içi sıralama etkinleştirildiğinde sunucu sınıf düzeyini, bölüm kimliğini, puanı doğrulamak için ilgili cevapları ve rastgele profil belirtecini işler. Sıralama kayıtları silinebilir. Cloud Functions HTTP bağlantısı için IP adresini geçici olarak işler. Google Cloud Run istek logları ayrı değerlendirilir. Bu veri akışına ait mağaza beyanı, canlı üretim ayarları ve saklama koşulları doğrulandığında doldurulur.

- [Firebase tarafından işlenen veriler](https://firebase.google.com/support/privacy)
- [Cloud Run istek günlükleri](https://docs.cloud.google.com/run/docs/logging)

### Üretim pilotunda doğrulanan altyapı

20 Kasım 2026 tarihli sentetik pilotta Firestore bölgesi `eur3` olarak görüldü. Sıralama hizmetine ait incelenen 20 Cloud Run istek kaydında kaynak IP alanı vardı. Projenin varsayılan günlük saklama süresi 30 gün. Pilot kayıtları silindi. Öğrenci erişimi kapalı ve TestFlight 1.0.2 (46) paketi canlı sıralama adresiyle yapılandırılmadı. Bu gözlemler mağaza beyanında çocuk verisinin toplanmadığına dair genel bir beyan olarak kullanılmaz.
