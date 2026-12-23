/// Türkçe tarih ve saat biçimleri. Tümü telefonun yerel saatini kullanır.
library;

const _aylar = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', //
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
];

String _iki(int sayi) => sayi.toString().padLeft(2, '0');

String saatBicimle(DateTime z) => '${_iki(z.hour)}:${_iki(z.minute)}';

String tarihBicimle(DateTime z) => '${_iki(z.day)}.${_iki(z.month)}.${z.year}';

String gunAyBicimle(DateTime z) => '${_iki(z.day)}.${_iki(z.month)}';

String tarihSaatBicimle(DateTime z) => '${tarihBicimle(z)} ${saatBicimle(z)}';

String ayBicimle(DateTime z) => '${_aylar[z.month - 1]} ${z.year}';

bool ayniGun(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Vardiya içindeki bir kaydın saati. Gece yarısından sonraki kayıtlarda gün de yazılır.
String kayitSaati(DateTime kayit, DateTime vardiyaBaslangici) =>
    ayniGun(kayit, vardiyaBaslangici)
    ? saatBicimle(kayit)
    : '${saatBicimle(kayit)} (${_iki(kayit.day)}.${_iki(kayit.month)})';

/// "23.12.2026 22:00 – 06:05 (24.12)" biçiminde vardiya aralığı.
String vardiyaAraligi(DateTime baslangic, DateTime? bitis) => bitis == null
    ? '${tarihSaatBicimle(baslangic)} – devam ediyor'
    : '${tarihSaatBicimle(baslangic)} – ${kayitSaati(bitis, baslangic)}';
