import 'dashboard_base_stub.dart'
    if (dart.library.js_interop) 'dashboard_base_web.dart';

/// The dashboard's own address with [query] added, for links in emails.
///
/// Keeps the folder the dashboard is hosted in, e.g.
/// `https://clicksone.com/team/?signin=1`, so a link never opens the website
/// at the top of the domain. [base] is the page's base address (tests set it).
Uri dashboardUrl(Map<String, String> query, {Uri? base}) {
  // '.' drops a file name such as index.html, the query and the fragment.
  final folder = (base ?? dashboardBase()).resolve('.');
  return folder.replace(queryParameters: query);
}
