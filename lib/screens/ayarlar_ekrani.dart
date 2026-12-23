import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/defter_provider.dart';
import '../providers/tema_provider.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/ozet_satirlari.dart';
import 'kart_duzenle_ekrani.dart';
import 'kart_secim_ekrani.dart';

class AyarlarEkrani extends StatelessWidget {
  const AyarlarEkrani({super.key});

  void _git(BuildContext context, Widget ekran) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ekran));

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    final kartlar = defter.kartlar;
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BolumBasligi('Kartlar'),
                    Text(
                      'Düzenlemek için dokun, sıralamak için sağdaki tutamacı '
                      'sürükle.',
                      style: TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
            SliverReorderableList(
              itemCount: kartlar.length,
              onReorderItem: (eski, yeni) =>
                  dene(context, () => defter.kartTasi(eski, yeni)),
              itemBuilder: (context, i) {
                final kart = kartlar[i];
                return Material(
                  key: ValueKey(kart.id),
                  color: Theme.of(context).colorScheme.surface,
                  child: ListTile(
                    minTileHeight: 64,
                    onTap: () => _git(context, KartDuzenleEkrani(kart: kart)),
                    leading: RenkNoktasi(kart.renk),
                    title: Text(kart.ad),
                    subtitle: kart.aktif ? null : const Text('Pasif'),
                    trailing: ReorderableDragStartListener(
                      index: i,
                      child: const SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(
                          Icons.drag_handle,
                          size: 32,
                          semanticLabel: 'Sırayı değiştir',
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _git(
                        context,
                        const KartSecimEkrani(ilkKurulum: false),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Kart Ekle'),
                    ),
                    const BolumBasligi('Ekran'),
                    SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Açık'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Koyu'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('Telefon'),
                        ),
                      ],
                      selected: {context.watch<TemaProvider>().mod},
                      onSelectionChanged: (secim) => dene(
                        context,
                        () =>
                            context.read<TemaProvider>().degistir(secim.first),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '"Telefon" seçilirse telefonun kendi ayarına uyar.',
                      style: TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
