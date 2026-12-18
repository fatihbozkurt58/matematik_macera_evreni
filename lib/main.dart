import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;

import 'app/adventure_theme.dart';
import 'app/student_access.dart';
import 'app/young_explorer.dart';
import 'app/student_profile.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MatematikEvreniApp());
}

class MatematikEvreniApp extends StatelessWidget {
  const MatematikEvreniApp({
    super.key,
    this.auth,
    this.profiles,
    this.platform,
    this.allowDevTestAccounts,
  });

  final StudentAuth? auth;
  final StudentProfileRepository? profiles;
  final TargetPlatform? platform;
  final bool? allowDevTestAccounts;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Matematik Macera Evreni',
      debugShowCheckedModeBanner: false,
      theme: adventureTheme(platform: platform ?? TargetPlatform.android),
      home: auth == null && profiles == null
          ? const YoungExplorer()
          : StudentAccess(
              auth: auth ?? FirebaseStudentAuth(),
              profiles: profiles ?? FirebaseStudentProfileRepository(),
              allowDevTestAccounts:
                  allowDevTestAccounts ??
                  (appFlavor == 'dev' && devTestAccountsEnabled),
              allowProductionRegistration: productionRegistrationEnabled,
            ),
    );
  }
}
