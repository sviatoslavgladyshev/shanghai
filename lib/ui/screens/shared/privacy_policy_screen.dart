import 'package:flutter/widgets.dart';

import '../../../core/config/legal_config.dart';
import '../room/web_view_screen.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return WebViewScreen(
      url: LegalConfig.privacyPolicyUrl,
      title: 'Политика конфиденциальности',
      subtitle: 'Юридический документ',
    );
  }
}
