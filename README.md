# Vardiya Defteri

Benzin istasyonunda çalışan bir pompacının vardiya boyunca kart fişlerini ve nakiti takip etmesi, vardiya sonunda pompa satışıyla karşılaştırması için yapılmış Android uygulaması.

- Tek kullanıcılı ve tamamen çevrimdışıdır. İnternet izni yoktur.
- Kayıtlar yalnızca telefonda durur ve yedeği yoktur. Telefon kaybolursa, değişirse ya da uygulama silinirse kayıtlar geri getirilemez.
- Kart numarası veya müşteri bilgisi tutmaz.

## Telefona ilk kurulum

1. `app-release.apk` dosyasını telefona gönder (WhatsApp, USB veya Drive).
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

Özet ekranının üstündeki ay/güneş düğmesi koyu ve açık ekran arasında geçiş yapar. Seçim yapılmadıysa uygulama telefonun temasına uyar. Düğmeyle seçilen ekran hatırlanır; yeniden telefona uyması için **Ayarlar > Ekran** bölümünden "Telefon" seçilir.

## Hesap nasıl yapılıyor?

```
net nakit       = sayılan nakit + ara teslimler - başlangıç bozuk parası
toplam tahsilat = net nakit + tüm kart fişleri
fark            = toplam tahsilat - pompa satış toplamı
```

Nakit satışlar vardiya boyunca ana sayfadaki **Nakit** düğmesiyle tek tek girilir. Uygulama elde olması gereken nakiti (bozuk para + alınan − teslim) gösterir; kapatırken tutuyorsa tek dokunuşla onaylanır, tutmuyorsa sayılır. Hesapta her zaman sayılan nakit esas alınır.

Fark eksiyse **AÇIK**, artıysa **FAZLA**, sıfırsa **TAM** yazar. Pompa satışı girilmediyse ya da 0 yazıldıysa fark hesaplanmaz.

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
| `test` | Hesap, veritabanı ve ekran testleri |

Tutarlar her yerde kuruş cinsinden tam sayıdır; `double` kullanılmaz.
