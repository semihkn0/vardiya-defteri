import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/zaman.dart';
import '../providers/defter_provider.dart';
import '../widgets/diyaloglar.dart';
import 'kapatma_ekrani.dart';

/// Ana sayfa görünür olduğunda uzun süredir açık kalmış vardiyayı sorar.
///
/// Yalnızca ana sayfa öndeyken sorulur; tutar yazılıyken araya girmez.
class UnutulanVardiyaDenetimi extends StatefulWidget {
  const UnutulanVardiyaDenetimi({
    super.key,
    required this.sorulabilir,
    required this.child,
  });

  final bool sorulabilir;
  final Widget child;

  @override
  State<UnutulanVardiyaDenetimi> createState() =>
      _UnutulanVardiyaDenetimiState();
}

class _UnutulanVardiyaDenetimiState extends State<UnutulanVardiyaDenetimi> {
  late final AppLifecycleListener _dinleyici;
  bool _mesgul = false;

  @override
  void initState() {
    super.initState();
    _dinleyici = AppLifecycleListener(onResume: _denetle);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Başka ekrandan ana sayfaya her dönüşte yeniden çağrılır.
    if (ModalRoute.isCurrentOf(context) ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _denetle());
    }
  }

  @override
  void dispose() {
    _dinleyici.dispose();
    super.dispose();
  }

  bool get _onde =>
      mounted &&
      widget.sorulabilir &&
      (ModalRoute.of(context)?.isCurrent ?? false);

  Future<void> _denetle() async {
    if (_mesgul || !_onde) return;
    _mesgul = true;
    try {
      final defter = context.read<DefterProvider>();
      if (!await defter.uzunVardiyaSorulsunMu() || !_onde) return;
      final vardiya = defter.acik?.vardiya;
      if (vardiya == null || !mounted) return;
      final kapat = await onayla(
        context,
        baslik: 'Vardiya hâlâ açık',
        mesaj: vardiya.bitis == null
            ? 'Bu vardiya ${tarihSaatBicimle(vardiya.baslangic)} saatinde '
                  'başladı. Bittiyse kapat, yeni fişler ona karışmasın.'
            : '${tarihBicimle(vardiya.baslangic)} vardiyasını yeniden '
                  'açmıştın. Düzeltmen bittiyse kapat, yeni fişler ona '
                  'karışmasın.',
        evet: 'Vardiyayı Kapat',
        hayir: 'Devam ediyorum',
      );
      await defter.uzunVardiyaSoruldu(vardiya.id);
      if (kapat && mounted) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => const KapatmaEkrani()),
        );
      }
    } finally {
      _mesgul = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
