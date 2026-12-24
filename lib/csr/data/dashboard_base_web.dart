import 'package:web/web.dart' as web;

/// The page's `<base href>`, which `flutter build web --base-href` sets.
Uri dashboardBase() => Uri.parse(web.document.baseURI);
