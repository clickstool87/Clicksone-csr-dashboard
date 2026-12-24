import 'package:clicksone_csr_dashboard/csr/data/dashboard_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String link(String base, Map<String, String> query) =>
      dashboardUrl(query, base: Uri.parse(base)).toString();

  test('Email links keep the folder the dashboard is hosted in', () {
    expect(
      link('https://clicksone.com/team/', {'signin': '1'}),
      'https://clicksone.com/team/?signin=1',
    );
    expect(
      link('https://clicksone.com/team/index.html?old=1#/', {'signin': '1'}),
      'https://clicksone.com/team/?signin=1',
    );
    expect(
      link('https://clicksone.com/team/', {'invite': 'new@example.com'}),
      'https://clicksone.com/team/?invite=new%40example.com',
    );
  });

  test('Email links still work at the top of a domain and locally', () {
    expect(
      link('https://clicksone-csr.vercel.app/', {'signin': '1'}),
      'https://clicksone-csr.vercel.app/?signin=1',
    );
    expect(
      link('http://localhost:5000/', {'signin': '1'}),
      'http://localhost:5000/?signin=1',
    );
  });
}
