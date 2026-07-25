import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'core/config/app_bootstrap.dart';
import 'ui/my_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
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

    runApp(
      MyApp(
        home: _StartupErrorView(message: error.toString()),
      ),
    );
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
          'Startup failed:\n\n$message\n\nMost likely fix: run with --dart-define-from-file=.env.json',
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        ),
      ),
    );
  }
}
