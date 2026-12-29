import 'package:web/web.dart' as web;

/// Nur auf https oder localhost bietet der Browser die Verschlüsselung an,
/// die der Schlüsselspeicher braucht; auf http im eigenen Netz fehlt sie.
bool get secureContext => web.window.isSecureContext;
