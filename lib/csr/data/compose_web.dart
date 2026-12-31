import 'package:web/web.dart' as web;

void compose(Uri address) {
  if (address.scheme != 'mailto')
    throw ArgumentError('Expected an email address');
  web.window.location.href = address.toString();
}
