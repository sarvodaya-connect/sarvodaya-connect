import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/notifications/notification_destination.dart';

/// Issue #277: the phone opens the same destinations as the shared contract.
void main() {
  test('agrees with packages/api-contracts/test/notification-links.json', () {
    final cases =
        (jsonDecode(
              File('../../packages/api-contracts/test/notification-links.json')
                  .readAsStringSync(),
            ) as Map<String, dynamic>)['cases']
            as List;
    expect(cases.length, greaterThan(10));
    for (final item in cases.cast<Map<String, dynamic>>()) {
      final link = item['link'] as String?;
      final found = notificationDestination(link);
      expect(found?.kindName, item['kind'], reason: '$link');
      if (found == null) continue;
      expect(found.id, item['id'], reason: '$link');
      if (found.kind == DestinationKind.incident) {
        expect(found.actions, item['actions'], reason: '$link');
      }
    }
  });

  test('only paths inside the app count', () {
    expect(isInternalPath('/membership/corrections'), isTrue);
    for (final bad in [
      null,
      '',
      'societies/x',
      '//evil.example',
      'https://evil.example/',
      r'/\evil.example',
      '/a\nb',
    ]) {
      expect(isInternalPath(bad), isFalse, reason: '$bad');
    }
  });
}
