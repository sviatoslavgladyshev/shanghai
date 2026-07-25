import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/config/app_bootstrap.dart';
import 'ui/my_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
    if (kDebugMode) {
      final baseUrl = (dotenv.env['API_BASE_URL'] ?? '').trim().replaceAll(
        RegExp(r'/+$'),
        '',
      );
      debugPrint('Resolved API_BASE_URL: $baseUrl');
    }
    await bootstrapApp();
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'app bootstrap',
        context: ErrorDescription('while initializing application services'),
      ),
    );

    if (kReleaseMode) {
      rethrow;
    }

    runApp(MyApp(home: _StartupErrorView(message: error.toString())));
    return;
  }

  runApp(const MyApp());
}

class _StartupErrorView extends StatelessWidget {
  const _StartupErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Startup failed:\n\n$message\n\nMost likely fix: create a root .env file with API_BASE_URL and APP_ENV.',
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        ),
      ),
    );
  }
}
