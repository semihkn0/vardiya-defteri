import 'package:share_plus/share_plus.dart';

/// Android paylaşım menüsünü açar.
Future<void> metinPaylas(String metin) =>
    SharePlus.instance.share(ShareParams(text: metin));
