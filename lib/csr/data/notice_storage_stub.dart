final _cutoffs = <String, String>{};

String? readNoticeCutoff(String key) => _cutoffs[key];

void saveNoticeCutoff(String key, String value) => _cutoffs[key] = value;
