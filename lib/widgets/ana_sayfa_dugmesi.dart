import 'package:flutter/material.dart';

/// Ekranın altında, tek elle basılabilen "Ana Sayfa" düğmesi. Arada kaç ekran
/// olursa olsun doğrudan ana sayfaya döner.
class AnaSayfaDugmesi extends StatelessWidget {
  const AnaSayfaDugmesi({super.key, this.dar = false, this.cikilsinMi});

  /// Yanında başka düğme varken simge üstte, yazı altta durur.
  final bool dar;

  /// Verilirse çıkmadan önce sorulur; false dönerse ekranda kalınır.
  final Future<bool> Function()? cikilsinMi;

  Future<void> _don(BuildContext context) async {
    if (cikilsinMi != null && !await cikilsinMi!()) return;
    if (!context.mounted) return;
    Navigator.popUntil(context, (yol) => yol.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    if (!dar) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => _don(context),
          icon: const Icon(Icons.home, size: 28),
          label: const Text('Ana Sayfa'),
        ),
      );
    }
    return DarDugme(
      simge: Icons.home,
      yazi: 'Ana Sayfa',
      onPressed: () => _don(context),
    );
  }
}

/// Alt sırada büyük düğmenin yanında duran küçük düğme: simge üstte, yazı altta.
class DarDugme extends StatelessWidget {
  const DarDugme({
    super.key,
    required this.simge,
    required this.yazi,
    required this.onPressed,
  });

  final IconData simge;
  final String yazi;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 84,
    height: 72,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      onPressed: onPressed,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(simge, size: 32),
            Text(yazi, style: const TextStyle(fontSize: 14)),
          ],
        ),
      ),
    ),
  );
}
