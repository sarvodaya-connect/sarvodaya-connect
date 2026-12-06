import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/activity_catalogue.dart';

/// Issue #275: the phone's catalogue is the shared contract's, entry by entry.
void main() {
  test('matches packages/api-contracts/src/activity-catalogue.ts', () {
    final source = File(
      '../../packages/api-contracts/src/activity-catalogue.ts',
    ).readAsStringSync();
    final rows = RegExp(
      r'\{ ref: "([\d.]+)", area: (\d+), name: "([^"]+)", dimension: "(\w+)", sectors: \[([^\]]*)\], sdgs: \[([^\]]*)\] \}',
    ).allMatches(source).toList();
    expect(rows, hasLength(51));
    expect(activityCatalogue, hasLength(rows.length));
    for (final (index, row) in rows.indexed) {
      final entry = activityCatalogue[index];
      expect(entry.ref, row[1]);
      expect(entry.area, int.parse(row[2]!));
      expect(entry.name, row[3]);
      expect(entry.dimension, row[4]);
      expect(entry.sectors, [
        for (final s in row[5]!.split(',')) s.trim().replaceAll('"', ''),
      ]);
      expect(entry.sdgs, [
        for (final n in row[6]!.split(',')) int.parse(n.trim()),
      ]);
    }
    final areas = RegExp(r'\{ number: (\d+), name: "([^"]+)" \}')
        .allMatches(source)
        .map((m) => '${m[1]} ${m[2]}');
    expect(programmeAreas.map((a) => '${a.number} ${a.name}'), areas);
    expect(
      source,
      contains('ACTIVITY_CATALOGUE_VERSION = "$activityCatalogueVersion"'),
    );
    expect(source, contains('OTHER_ACTIVITY_REF = "$otherActivityRef"'));
  });

  test('finds activities by name, reference and programme area', () {
    List<String> refs(String q) => [for (final a in matchCatalogue(q)) a.ref];
    expect(refs('tree'), ['10.1']);
    expect(refs('10.1'), ['10.1']);
    expect(refs('women'), ['7.1', '7.2', '7.3', '7.4']);
    expect(refs('disaster management'), ['11.1', '11.2', '11.3', '11.4']);
    expect(refs('childrens groups'), ['6.1']);
    expect(matchCatalogue(''), hasLength(51));
    expect(matchCatalogue('nothing like this'), isEmpty);
  });
}
