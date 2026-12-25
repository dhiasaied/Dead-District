import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'core/dev_options.dart';
import 'core/progress.dart';
import 'core/quality.dart';
import 'core/settings.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]),
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
  ]);
  final settings = await Settings.load(), campaign = await Campaign.load();
  final dev = DevOptions.current;
  if (Quality.values.asNameMap()[dev.text('quality')] case final q?) settings.quality = q;
  if (dev.flag('en')) settings.french = false;
  if (dev.flag('fr')) settings.french = true;
  if (dev.flag('fps')) settings.firstPerson = true;
  if (dev.flag('nointro')) settings.introduced = true;
  if (dev.flag('standard')) settings.gentle = false;
  runApp(DeadDistrictApp(settings, campaign));
}
