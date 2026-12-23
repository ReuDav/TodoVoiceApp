import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/todo_item.dart';

/// Teendő megosztása üzenetként.
///
/// Őszintén: egy saját app hivatalosan nem tud üzenetet küldeni a
/// felhasználó saját Messenger-fiókjára (nincs ilyen API). Amit lehet:
/// megosztó felület (share intent), ahol a Messenger választható, illetve
/// Messenger deep link megnyitása. A küldést a felhasználó erősíti meg.
class ShareService {
  String messageFor(TodoItem item) {
    final df = DateFormat('yyyy. MMMM d. (EEEE) HH:mm', 'hu_HU');
    final place = item.location != null ? '\nHelyszín: ${item.location}' : '';
    return 'Teendő: ${item.title}\nIdőpont: ${df.format(item.when)}$place';
  }

  Future<void> shareTodo(TodoItem item) async {
    await Share.share(messageFor(item), subject: item.title);
  }

  /// Messenger megnyitása megosztáshoz; ha nincs telepítve,
  /// a rendszer megosztó felülete nyílik.
  Future<void> shareViaMessenger(TodoItem item) async {
    final uri = Uri.parse('fb-messenger://share');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      // A deep link szöveget nem tud megbízhatóan átadni, ezért a
      // megosztó felületet is felajánljuk ugyanazzal a szöveggel.
      await shareTodo(item);
    } else {
      await shareTodo(item);
    }
  }
}
