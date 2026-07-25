import 'package:flutter/widgets.dart';

import '../../../core/config/legal_config.dart';
import '../room/web_view_screen.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return WebViewScreen(
      url: LegalConfig.termsOfServiceUrl,
      title: 'Условия использования',
      subtitle: 'Юридический документ',
    );
  }
}
