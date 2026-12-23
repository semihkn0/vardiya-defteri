import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/hesap.dart';
import '../models/para.dart';
import '../models/zaman.dart';
import 'ana_sayfa_dugmesi.dart';
import 'diyaloglar.dart';
import 'tema.dart';
import 'tus_takimi.dart';

/// En son girilen kayıt ve onu silme işlemi.
typedef SonKayit = ({int kurus, DateTime saat, Future<void> Function() sil});

/// Peş peşe tutar girilen ekran. Kayıttan sonra açık kalır. Kart fişleri ve
/// nakit satışlar aynı ekranı kullanır.
class PesPeseGiris extends StatefulWidget {
  const PesPeseGiris({
    super.key,
    required this.baslik,
    required this.renk,
    required this.birim,
    required this.toplam,
    required this.son,
    required this.vardiyaBaslangici,
    required this.tekrarMi,
    required this.tekrarMesaji,
    required this.kaydet,
    required this.listeAdi,
    required this.onListe,
    this.ek,
  });

  final String baslik;
  final Color renk;

  /// "3 fiş" ya da "3 satış" içindeki sözcük.
  final String birim;
  final KartToplami toplam;
  final SonKayit? son;
  final DateTime vardiyaBaslangici;
  final bool Function(int kurus) tekrarMi;
  final String tekrarMesaji;
  final Future<void> Function(int kurus, String? not) kaydet;
  final String listeAdi;
  final VoidCallback onListe;

  /// Toplamın sağında gösterilecek düğme.
  final Widget? ek;

  @override
  State<PesPeseGiris> createState() => _PesPeseGirisState();
}

class _PesPeseGirisState extends State<PesPeseGiris> {
  String _giris = '';
  String? _not;
  bool _mesgul = false;
  bool _uyari = false;

  /// Az önce geri alınan tutar. Doluyken "Geri Al" gösterilmez; düğmeye iki kez
  /// basılınca bir önceki kayıt da silinmesin.
  int? _geriAlinan;

  /// Az önce kaydedilen tutar; kısa süre yeşil kutuda gösterilir. Alttan çıkan
  /// mesaj Kaydet düğmesini kapatıp peş peşe girişi yavaşlatırdı.
  int? _eklenen;
  int _kayitSayisi = 0;
  Timer? _eklendiSayaci;

  @override
  void dispose() {
    _eklendiSayaci?.cancel();
    super.dispose();
  }

  void _eklendiGoster(int kurus) {
    _eklenen = kurus;
    _kayitSayisi++;
    _eklendiSayaci?.cancel();
    _eklendiSayaci = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _eklenen = null);
    });
  }

  Future<void> _kaydet() async {
    if (_mesgul) return;
    final kurus = paraAyristir(_giris);
    if (kurus == null || kurus == 0) {
      HapticFeedback.heavyImpact();
      setState(() {
        _giris = '';
        _uyari = true;
      });
      return;
    }
    setState(() => _mesgul = true);
    try {
      if (widget.tekrarMi(kurus)) {
        HapticFeedback.heavyImpact();
        final eklensin = await onayla(
          context,
          baslik: paraBicimle(kurus),
          mesaj: widget.tekrarMesaji,
          evet: 'Evet, ekle',
          hayir: 'Hayır',
        );
        if (!eklensin || !mounted) return;
      }
      final oldu = await dene(context, () => widget.kaydet(kurus, _not));
      if (oldu && mounted) {
        HapticFeedback.mediumImpact();
        setState(() {
          _giris = '';
          _not = null;
          _geriAlinan = null;
          _eklendiGoster(kurus);
        });
      }
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Future<void> _geriAl(SonKayit son) async {
    if (_mesgul) return;
    setState(() => _mesgul = true);
    final oldu = await dene(context, son.sil);
    if (!mounted) return;
    setState(() {
      _mesgul = false;
      if (oldu) {
        _geriAlinan = son.kurus;
        _eklenen = null;
      }
    });
  }

  Future<void> _notYaz() async {
    final yeni = await metinSor(
      context,
      baslik: 'Not',
      baslangic: _not ?? '',
      yardim: notUyarisi,
    );
    if (yeni != null && mounted) {
      setState(() => _not = yeni.isEmpty ? null : yeni);
    }
  }

  /// Yazılıp kaydedilmemiş tutar sessizce kaybolmasın.
  Future<bool> _cikilsinMi() async {
    if (_mesgul) return false;
    final kurus = paraAyristir(_giris);
    if (kurus == null || kurus == 0) return true;
    return onayla(
      context,
      baslik: paraBicimle(kurus),
      mesaj: 'Bu tutarı kaydetmedin. Kaydetmeden çıkılsın mı?',
      evet: 'Çık',
      hayir: 'Kal',
    );
  }

  @override
  Widget build(BuildContext context) {
    final renk = widget.renk;
    final yazi = ustYazi(renk);
    final toplam = widget.toplam;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: renk,
        foregroundColor: yazi,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: yazi,
        ),
        title: Text(widget.baslik),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: yazi),
            onPressed: widget.onListe,
            icon: const Icon(Icons.list_alt),
            label: Text(widget.listeAdi),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${toplam.adet} ${widget.birim} · '
                        '${paraBicimle(toplam.kurus)}',
                        key: const Key('kartToplami'),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  if (widget.ek case final ek?) ...[
                    const SizedBox(width: 8),
                    ek,
                  ],
                ],
              ),
              const SizedBox(height: 6),
              GirisGostergesi(giris: _giris, uyari: _uyari),
              const SizedBox(height: 6),
              // Her kayıtta bir kez hafifçe büyüyüp yerine oturur; peş peşe
              // girişte yeşil kutu zaten açıkken de yeni kayıt fark edilir.
              TweenAnimationBuilder<double>(
                key: ValueKey(_kayitSayisi),
                tween: Tween(begin: _kayitSayisi == 0 ? 1 : 1.05, end: 1),
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                builder: (_, olcek, kutu) =>
                    Transform.scale(scale: olcek, child: kutu),
                child: _SonFis(
                  son: widget.son,
                  birim: widget.birim,
                  geriAlinan: _geriAlinan,
                  eklenen: _eklenen,
                  vardiyaBaslangici: widget.vardiyaBaslangici,
                  onGeriAl: _geriAl,
                ),
              ),
              const SizedBox(height: 6),
              HazirTutarlar(
                onSec: (kurus) => setState(() {
                  _uyari = false;
                  _giris = kurustanGiris(kurus);
                }),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: TusTakimi(
                  onTus: (tus) => setState(() {
                    _uyari = false;
                    _giris = tutarTusBas(_giris, tus);
                  }),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  AnaSayfaDugmesi(dar: true, cikilsinMi: _cikilsinMi),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(64, 72),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      backgroundColor: _not == null
                          ? null
                          : const Color(0xFFFFF59D),
                      foregroundColor: _not == null ? null : Colors.black,
                    ),
                    onPressed: _notYaz,
                    child: Text(_not == null ? 'Not' : 'Not ✓'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: renk,
                        foregroundColor: yazi,
                        minimumSize: const Size(0, 72),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        textStyle: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      onPressed: _kaydet,
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Kaydet'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SonFis extends StatelessWidget {
  const _SonFis({
    required this.son,
    required this.birim,
    required this.geriAlinan,
    required this.eklenen,
    required this.vardiyaBaslangici,
    required this.onGeriAl,
  });

  final SonKayit? son;
  final String birim;
  final int? geriAlinan;
  final int? eklenen;
  final DateTime vardiyaBaslangici;
  final ValueChanged<SonKayit> onGeriAl;

  @override
  Widget build(BuildContext context) {
    final son = this.son;
    final geriAlinan = this.geriAlinan;
    final eklenen = this.eklenen;
    final yazi = eklenen != null
        ? '✓ ${paraBicimle(eklenen)} eklendi'
        : geriAlinan != null
        ? '${paraBicimle(geriAlinan)} geri alındı'
        : son == null
        ? 'Henüz $birim yok'
        : 'Son: ${paraBicimle(son.kurus)} · '
              '${kayitSaati(son.saat, vardiyaBaslangici)}';
    return Container(
      height: 56,
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        color: eklenen != null
            ? const Color(0xFF1B5E20)
            : Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                yazi,
                key: const Key('sonFis'),
                style: TextStyle(
                  fontSize: eklenen != null ? 21 : 18,
                  fontWeight: FontWeight.w700,
                  color: eklenen != null ? Colors.white : null,
                ),
              ),
            ),
          ),
          if (geriAlinan == null && son != null)
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: eklenen != null
                    ? Colors.white
                    : Theme.of(context).colorScheme.error,
              ),
              onPressed: () => onGeriAl(son),
              icon: const Icon(Icons.undo),
              label: const Text('Geri Al'),
            ),
        ],
      ),
    );
  }
}
