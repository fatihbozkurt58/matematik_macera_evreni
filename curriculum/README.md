# TYMM matematik müfredatı ve soru bankası

Kaynak, kullanıcı tarafından verilen 1–5. sınıf matematik arşivindeki 33 PDF'dir. PDF başlıkları, içerik çerçeveleri ve öğrenme çıktıları karşılaştırıldı. MAT kodlarındaki PDF boşlukları eşleştirme sırasında normalleştirildi.

| Sınıf | PDF | Öğrenme çıktısı | Eski bankada aynı kodla bulunan | Yeni bölüm | Yeni soru |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 7 | 19 | 12 | 7 | 117 |
| 2 | 6 | 25 | 13 | 6 | 152 |
| 3 | 6 | 33 | 13 | 6 | 201 |
| 4 | 7 | 34 | 0 | 8 | 207 |
| 5 | 7 | 23 | 15 | 7 | 142 |
| **Toplam** | **33** | **134** | **53** | **34** | **819** |

Aynı kodla bulunan sütunu bir kod karşılaştırmasıdır. Örneğin eski 4. sınıf bankası güncel MAT kodları yerine önceki M kodlarını kullanır. Yeni 4. sınıf soruları verilen güncel PDF'lerdeki MAT kodlarına bağlıdır. Eski 75 bölüm ve 500 alıştırma mevcut ilerleme ve eski oturumlarla uyumluluk için korunur.

`tymm-lessons.json` PDF, tema, öğrenme çıktısı ve uygulamadaki bölüm kimliğini eşleştirir. `tymm-cases.txt` her çıktı için iki ayrı soru durumunu içerir. `tymm-activities.json` doğrudan yazılmış sıralama ve boşluk doldurma etkinliklerini içerir. 268 durum, ayrı cevap biçimleri ve birleşik kart görevleri olarak hazırlanır. Öğrenme çıktısı kapsamı, programdaki sınıf içi performans görevleri ve süreç bileşenlerinin tamamının uygulamada ölçüldüğü anlamına gelmez.

`node tool/build_content_package.mjs` 2026.11.1 paketini üretir. Eski içerikle geçişi test etmek için aynı komut `--legacy` seçeneğiyle çalıştırılabilir. Her pakette öğrenciye sunulan soru belgeleri ile özel cevap anahtarları ayrı tutulur. Yerel testte yeni paketin etkinleştirilmesi mevcut oturumları önceki içerik sürümünde sürdürür ve kazanılmış yıldızları korur.
