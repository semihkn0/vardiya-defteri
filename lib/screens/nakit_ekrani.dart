import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/nakit.dart';
import '../models/para.dart';
import '../models/zaman.dart';
import '../providers/defter_provider.dart';
import '../widgets/ana_sayfa_dugmesi.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/kayit_listesi.dart';
import '../widgets/ozet_satirlari.dart';
import 'tutar_ekrani.dart';

/// Teslim tutarını sorup kaydeder. Kaydedilen tutarı, vazgeçilirse null döner.
Future<int?> teslimEkle(BuildContext context) async {
  final defter = context.read<DefterProvider>();
  final sonuc = await tutarSor(
    context,
    baslik: 'Kasaya Teslim',
    onay: 'Teslimi Kaydet',
    notSorulsun: true,
  );
  if (sonuc == null || !context.mounted) return null;
  final oldu = await dene(
    context,
    () => defter.nakitEkle(NakitTuru.teslim, sonuc.kurus, not: sonuc.not),
  );
  return oldu ? sonuc.kurus : null;
}

/// Alınan nakitlerin ve kasaya yapılan ara teslimlerin listesi.
class NakitEkrani extends StatelessWidget {
  const NakitEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    if (defter.acik == null) return const Scaffold();
    final hesap = defter.hesap!;
    final renkler = Theme.of(context).colorScheme;
    const sekmeYazisi = TextStyle(fontSize: 18, fontWeight: FontWeight.w800);
    return DefaultTabController(
      length: NakitTuru.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Nakit Listesi'),
          bottom: TabBar(
            labelColor: renkler.onSurface,
            unselectedLabelColor: renkler.onSurfaceVariant,
            indicatorColor: renkler.primary,
            indicatorWeight: 4,
            labelStyle: sekmeYazisi,
            unselectedLabelStyle: sekmeYazisi,
            tabs: const [
              Tab(height: 52, text: 'Alınan'),
              Tab(height: 52, text: 'Kasaya Teslim'),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  border: Border.all(width: 3, color: renkler.outline),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: TutarSatiri(
                  'Elinde olması gereken',
                  hesap.beklenenNakitKurus,
                  kalin: true,
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final tur in NakitTuru.values) _Liste(tur: tur),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Liste extends StatelessWidget {
  const _Liste({required this.tur});

  final NakitTuru tur;

  bool get _teslim => tur == NakitTuru.teslim;

  Future<void> _duzenle(BuildContext context, NakitKaydi kayit) async {
    final defter = context.read<DefterProvider>();
    final sonuc = await tutarSor(
      context,
      baslik: _teslim ? 'Teslimi Düzenle' : 'Nakiti Düzenle',
      onay: 'Kaydet',
      baslangicKurus: kayit.tutarKurus,
      notSorulsun: true,
      not: kayit.not,
    );
    if (sonuc == null || !context.mounted) return;
    await dene(
      context,
      () =>
          defter.nakitGuncelle(kayit, tutarKurus: sonuc.kurus, not: sonuc.not),
    );
  }

  Future<void> _sil(BuildContext context, NakitKaydi kayit, String saat) async {
    final onay = await onayla(
      context,
      baslik: _teslim ? 'Teslim silinsin mi?' : 'Nakit silinsin mi?',
      mesaj: '${paraBicimle(kayit.tutarKurus)} · $saat',
      evet: 'Sil',
      tehlikeli: true,
    );
    if (!onay || !context.mounted) return;
    await dene(context, () => context.read<DefterProvider>().nakitSil(kayit));
  }

  @override
  Widget build(BuildContext context) {
    final detay = context.watch<DefterProvider>().acik!;
    final kayitlar = _teslim ? detay.teslimler : detay.nakitGirisleri;
    return Column(
      children: [
        Expanded(
          child: kayitlar.isEmpty
              ? Center(
                  child: Text(
                    _teslim ? 'Henüz teslim yok' : 'Henüz nakit satış yok',
                    style: const TextStyle(fontSize: 20),
                  ),
                )
              : ListView.separated(
                  itemCount: kayitlar.length,
                  separatorBuilder: (_, _) => const Divider(),
                  // En yeni kayıt üstte.
                  itemBuilder: (context, i) {
                    final sira = kayitlar.length - i;
                    final kayit = kayitlar[sira - 1];
                    final saat = kayitSaati(
                      kayit.saat,
                      detay.vardiya.baslangic,
                    );
                    return KayitKutucugu(
                      sira: sira,
                      tutarKurus: kayit.tutarKurus,
                      saat: saat,
                      not: kayit.not,
                      onDuzenle: () => _duzenle(context, kayit),
                      onSil: () => _sil(context, kayit, saat),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: _teslim
              ? Row(
                  children: [
                    const AnaSayfaDugmesi(dar: true),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 72),
                        ),
                        onPressed: () => teslimEkle(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Teslim Ekle'),
                      ),
                    ),
                  ],
                )
              : const AnaSayfaDugmesi(),
        ),
      ],
    );
  }
}
