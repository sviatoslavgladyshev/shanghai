import 'package:flutter/widgets.dart';
import 'core/config/app_bootstrap.dart';
import 'ui/my_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrapApp();
  runApp(const MyApp());
}
