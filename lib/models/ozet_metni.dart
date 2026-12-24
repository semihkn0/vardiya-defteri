import 'hesap.dart';
import 'kart.dart';
import 'para.dart';
import 'vardiya_detayi.dart';
import 'zaman.dart';

/// "150,00 TL AÇIK", "20,00 TL FAZLA", "TAM" gibi sonuç yazısı.
String sonucYazisi(SonucDurumu durum, int? farkKurus) => switch (durum) {
  SonucDurumu.acik => '${paraBicimle(farkKurus!.abs())} AÇIK',
  SonucDurumu.fazla => '${paraBicimle(farkKurus!)} FAZLA',
  SonucDurumu.tam => 'TAM',
  SonucDurumu.pompaGirilmedi => 'Pompa satışı girilmedi',
  SonucDurumu.nakitSayilmadi => 'Nakit sayılmadı',
};

/// WhatsApp gibi uygulamalarla paylaşılan düz metin özet.
String vardiyaOzetMetni(VardiyaDetayi detay, List<Kart> kartlar) {
  final v = detay.vardiya;
  final h = vardiyaHesapla(detay);
  final satirlar = <String>[
    'VARDİYA ÖZETİ',
    vardiyaAraligi(v.baslangic, v.acik ? null : v.bitis),
    '',
    'KARTLAR',
    for (final k in kartlar)
      if (h.kart(k.id!).adet > 0)
        '${k.ad}: ${h.kart(k.id!).adet} fiş, ${paraBicimle(h.kart(k.id!).kurus)}',
    'Kart toplamı: ${h.fisAdedi} fiş, ${paraBicimle(h.kartToplamKurus)}',
    '',
    'NAKİT',
    if (h.alinanNakit.adet > 0)
      'Alınan nakit: ${h.alinanNakit.adet} satış, '
          '${paraBicimle(h.alinanNakit.kurus)}',
    if (!h.sade && h.sayilanNakitKurus != null)
      'Sayılan nakit: ${paraBicimle(h.sayilanNakitKurus!)}',
    'Ara teslim: ${paraBicimle(h.teslimKurus)}',
    if (h.baslangicBozukKurus != 0)
      'Başlangıç bozuk para: ${paraBicimle(h.baslangicBozukKurus)}',
    if (h.netNakitKurus != null) 'Net nakit: ${paraBicimle(h.netNakitKurus!)}',
    '',
    if (h.tahsilatKurus != null)
      'Toplam tahsilat: ${paraBicimle(h.tahsilatKurus!)}',
    if (h.pompaSatisKurus != null)
      'Pompa satışı: ${paraBicimle(h.pompaSatisKurus!)}',
    if (h.farkKurus != null) 'SONUÇ: ${sonucYazisi(h.durum, h.farkKurus)}',
    if (v.not != null) ...['', 'Not: ${v.not}'],
  ];
  return satirlar.join('\n');
}
