import 'package:flutter_test/flutter_test.dart';
import 'package:civic_pulse/services/social_auth_service.dart';

void main() {
  group('isFacebookAppIdConfigured', () {
    test('placeholder values are not configured', () {
      expect(
        isFacebookAppIdConfigured('REPLACE_WITH_FACEBOOK_APP_ID'),
        isFalse,
      );
      expect(isFacebookAppIdConfigured('YOUR_FACEBOOK_APP_ID_HERE'), isFalse);
      expect(isFacebookAppIdConfigured(''), isFalse);
      expect(isFacebookAppIdConfigured(null), isFalse);
    });

    test('numeric app id is configured', () {
      expect(isFacebookAppIdConfigured('1234567890123456'), isTrue);
      expect(isFacebookAppIdConfigured(' 1234567890 '), isTrue);
    });
  });
}
