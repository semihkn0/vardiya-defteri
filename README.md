# Vardiya Defteri

Benzin istasyonunda çalışan bir pompacının vardiya boyunca kart fişlerini ve nakiti takip etmesi, vardiya sonunda toplamları görmesi için yapılmış Android uygulaması.

- Tek kullanıcılı ve tamamen çevrimdışıdır. İnternet izni yoktur.
- Kayıtlar yalnızca telefonda durur ve yedeği yoktur. Telefon kaybolursa, değişirse ya da uygulama silinirse kayıtlar geri getirilemez.
- Kart numarası veya müşteri bilgisi tutmaz.

## Ekranlar

| Giriş (ana sayfa) | Özet | Tüm Fişler | Koyu ekran |
|:---:|:---:|:---:|:---:|
| <img src="docs/ekran/giris.png" width="200" alt="Giriş (ana sayfa)"> | <img src="docs/ekran/ozet.png" width="200" alt="Özet"> | <img src="docs/ekran/fisler.png" width="200" alt="Tüm Fişler"> | <img src="docs/ekran/giris_koyu.png" width="200" alt="Koyu ekran"> |

| Kapanan vardiyanın özeti | Aylık özet |
|:---:|:---:|
| <img src="docs/ekran/kapanis.png" width="200" alt="Kapanan vardiyanın özeti"> | <img src="docs/ekran/aylik.png" width="200" alt="Aylık özet"> |

Resimlerdeki kayıtlar örnektir.

## Nasıl kullanılır?

1. **Vardiya Başlat**'a dokun.
2. Her satışta önce tutarı yaz, sonra fişin çıktığı bankaya ya da **Nakit**'e dokun. Ayrı bir kaydet düğmesi yoktur; son kayıt üstte bankasının renginde görünür.
3. Yanlış basarsan **Geri Al**: kayıt silinir, tutar kutuya geri gelir. Daha eski kayıtlar **Özet > Tüm Fişler** listesinden kalemle düzeltilir.
4. Kasaya para verince **Özet > Kasaya Teslim**.
5. Vardiya bitince **Özet > Vardiyayı Kapat**'a dokunup onayla. Vardiyanın özeti açılır.

Vardiya açık değilken başlangıç ekranında son 30 vardiya durur: dokununca özeti açılır, çöp kutusuyla onay alınıp bütün kayıtlarıyla kalıcı olarak silinir. Bütün vardiyalar ve aylık toplamlar **Geçmiş**'tedir. Kapalı vardiya oradan paylaşılabilir ya da düzeltmek için yeniden açılabilir.

### Yanlış girişe karşı

Uygulama şu durumlarda kaydetmeden önce sorar:

- Aynı tutar 2 dakika içinde yeniden teslim edilirse.
- Tutar 50 TL'nin altında ya da 10.000 TL ve üzerindeyse.
- Teslim, elde olması gereken nakitten fazlaysa.

Aynı yere 30 saniye içinde aynı tutar yeniden girilirse sormaz, kaydeder; son kayıt kutusu sarıya dönüp "Aynısından 2. fiş" yazar.

Vardiya 14 saatten uzun açık kalırsa hatırlatır. Yeniden açılan eski vardiyanın tarihi giriş ekranının üstünde turuncu yazar; açık unutulursa o da sorulur.

## Telefona ilk kurulum

1. `VardiyaDefteri-<sürüm>.apk` dosyasını telefona gönder (WhatsApp, USB veya Drive).
2. Telefonda dosyaya dokun.
3. Android "bilinmeyen uygulama" uyarısı verirse, dosyayı açtığın uygulama için **Bu kaynaktan izin ver** seçeneğini aç ve geri dön.
4. **Yükle**'ye dokun. Play Protect sorarsa uygulamayı yine de yüklemeyi seç.
5. İlk açılışta kullandığın bankaları ve kartları işaretle.

Android 7.0 ve üzeri gerekir.

## Güncelleme

> **Eski uygulamayı SİLME.** Silersen bütün kayıtlar gider. Yeni APK eskisinin üzerine kurulur ve kayıtlar korunur.

Yeni APK'yı telefona gönder, dokun ve **Güncelle**'yi seç.

"Uygulama yüklenmedi" hatası çıkarsa yeni APK farklı bir anahtarla imzalanmıştır ya da sürüm numarası artırılmamıştır. Uygulamayı silme, önce APK'yı düzelt.

## Koyu ekran (gece)

Uygulama telefonun temasına uyar. Özet ekranının üstündeki ay/güneş düğmesi koyu ve açık ekran arasında geçiş yapar. Düğmeyle seçilen ekran hatırlanır; yeniden telefona uyması için **Ayarlar > Ekran** bölümünden "Telefon" seçilir.

## Hesap nasıl yapılıyor?

```
net nakit       = girilen nakit satışlar
toplam tahsilat = net nakit + tüm kart fişleri
elinde olmalı   = nakit satışlar - kasaya teslimler
```

Nakit satışlar vardiya boyunca ana sayfadaki **Nakit** düğmesiyle tek tek girilir. Kapatırken nakit sayılmaz ve sorulmaz, girilenler doğru kabul edilir; girilmeyen satış toplamda da görünmez. Kasaya teslim nakit satışlardan fazlaysa net nakit teslim kadar yazılır ve "Nakit satışlar eksik girilmiş" denir.

Eski sürümde kapatılan vardiyalar başlangıç bozuk parası, sayılan nakit, pompa satışı ve **AÇIK / FAZLA / TAM** sonucuyla olduğu gibi görünür.

Aylık özette vardiya, başladığı aya yazılır; ayın son gecesi başlayan vardiya bölünmez.

---

# Geliştirici notları

## İmza anahtarı (yalnızca bir kez)

PowerShell'de proje klasöründeyken:

```powershell
powershell -ExecutionPolicy Bypass -File araclar\imza_olustur.ps1
```

Betik parola sorar, anahtarı `C:\Users\<kullanıcı>\VardiyaDefteriAnahtar\vardiya-defteri.jks` konumuna, imza ayarlarını `android/key.properties` dosyasına yazar.

> **Anahtarı ve parolasını hemen yedekle** (USB bellek, parola yöneticisi vb.). Anahtar kaybolursa yeni sürüm eski uygulamanın üzerine kurulamaz; eskisini silip yeniden kurmak gerekir.

`key.properties` ve `*.jks` dosyaları `android/.gitignore` içindedir. Git'e ekleme.

## APK üretme

```powershell
flutter build apk --release
```

Çıktı: `build/app/outputs/flutter-apk/app-release.apk`

`key.properties` yoksa APK **imzasız** çıkar ve telefona kurulamaz.

## Otomatik test

Her gönderimde GitHub `flutter analyze` ve `flutter test` çalıştırır (`.github/workflows/test.yml`); sonuç deponun **Actions** sekmesindedir. APK üretmez. Flutter yükseltilirse dosyadaki `flutter-version` da yükseltilmelidir.

## Yeni sürüm çıkarma

1. `pubspec.yaml` içindeki sürümü artır: `1.0.0+1` → `1.0.1+2`. `+` işaretinden sonraki sayı her sürümde büyümelidir.
2. `flutter analyze` ve `flutter test` çalıştır.
3. `flutter build apk --release` ile APK üret.

`android/app/build.gradle.kts` içindeki `applicationId` değerini **değiştirme**; değişirse telefon bunu ayrı bir uygulama sayar.

## Veritabanı şemasını değiştirme

`lib/data/veritabani.dart` içindeki `semaAdimlari` listesinin **sonuna** yeni bir adım ekle. Yayınlanmış adımları değiştirme.

## Klasörler

| Klasör | İçerik |
|---|---|
| `lib/models` | Veri sınıfları, para biçimi ve hesaplar (saf fonksiyonlar) |
| `lib/data` | Veritabanı, kayıt işlemleri ve paylaşım |
| `lib/providers` | Ekranların durumu (provider) |
| `lib/screens` | Ekranlar |
| `lib/widgets` | Ortak arayüz parçaları |
| `docs/ekran` | Bu sayfadaki ekran resimleri |
| `test` | Hesap, veritabanı ve ekran testleri |

Tutarlar her yerde kuruş cinsinden tam sayıdır; `double` kullanılmaz.
