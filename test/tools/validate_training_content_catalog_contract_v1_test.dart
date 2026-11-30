import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/training/lesson_module_ids.dart';

import '../../tools/validate_training_content.dart' as validator;

void main() {
  late Directory temporary;
  late Directory contentRoot;

  setUp(() {
    temporary = Directory.systemTemp.createTempSync(
      'training-content-catalog-contract-',
    );
    contentRoot = Directory('${temporary.path}/content')..createSync();
  });

  tearDown(() {
    temporary.deleteSync(recursive: true);
  });

  test('active Act0 bundles pass without archived table-first bundles', () {
    _writeActiveAct0Bundles(contentRoot);

    expect(
      validator.validateActiveAct0BundlesV1(contentRoot: contentRoot),
      isEmpty,
    );
    for (final legacyId in tableFirstLessonOrder) {
      expect(Directory('${contentRoot.path}/$legacyId'), isNot(exists));
    }
  });

  test('missing active Act0 bundle fails closed', () {
    _writeActiveAct0Bundles(contentRoot);
    Directory(
      '${contentRoot.path}/${validator.kActiveAct0ModuleBundleIdsV1.first}',
    ).deleteSync(recursive: true);

    expect(
      validator.validateActiveAct0BundlesV1(contentRoot: contentRoot),
      contains(contains('missing active bundle')),
    );
  });

  test('empty active Act0 theory fails closed', () {
    _writeActiveAct0Bundles(contentRoot);
    File(
      '${contentRoot.path}/${validator.kActiveAct0ModuleBundleIdsV1.first}/v1/theory.md',
    ).writeAsStringSync('');

    expect(
      validator.validateActiveAct0BundlesV1(contentRoot: contentRoot),
      contains(contains('missing or empty theory.md')),
    );
  });

  test('duplicate active Act0 source ID fails closed', () {
    _writeActiveAct0Bundles(contentRoot);
    final moduleId = validator.kActiveAct0ModuleBundleIdsV1.first;
    final source = File('${contentRoot.path}/$moduleId/v1/drills.jsonl');
    final line = source.readAsStringSync();
    source.writeAsStringSync('$line$line');

    expect(
      validator.validateActiveAct0BundlesV1(contentRoot: contentRoot),
      contains(contains('duplicate drill id')),
    );
  });

  test('active world catalog accepts canonical IDs and authored files', () {
    _writeActiveWorldCatalog(contentRoot);

    expect(
      validator.validateActiveWorldCatalogV1(contentRoot: contentRoot),
      isEmpty,
    );
  });

  test('missing active world session fails closed', () {
    _writeActiveWorldCatalog(contentRoot);
    Directory(
      '${contentRoot.path}/worlds/world4/v1/sessions/w4.s01',
    ).deleteSync(recursive: true);

    expect(
      validator.validateActiveWorldCatalogV1(contentRoot: contentRoot),
      contains(contains('missing active session path')),
    );
  });

  test('corrupted active world drill fails closed', () {
    _writeActiveWorldCatalog(contentRoot);
    File(
      '${contentRoot.path}/worlds/world7/v1/sessions/w7.s01/drills/d.required.json',
    ).writeAsStringSync('{broken');

    expect(
      validator.validateActiveWorldCatalogV1(contentRoot: contentRoot),
      contains(contains('invalid JSON')),
    );
  });

  test('non-indexed stale manifest drill fails closed', () {
    _writeActiveWorldCatalog(contentRoot);
    final staleSource = File(
      '${contentRoot.path}/worlds/world7/v1/sessions/w7.s01/drills/d.stale.json',
    );
    staleSource.writeAsStringSync(
      jsonEncode(<String, Object>{'id': 'stale', 'prompt': 'Preserved'}),
    );
    _mutateDrillManifest(
      contentRoot,
      world: 7,
      mutate: (drills) {
        drills.add(<String, Object>{
          'id': 'stale',
          'path':
              'content/worlds/world7/v1/sessions/w7.s01/drills/d.stale.json',
        });
      },
    );

    expect(
      validator.validateActiveWorldCatalogV1(contentRoot: contentRoot),
      contains(contains('manifest contains non-indexed drill id stale')),
    );
  });

  test('missing indexed manifest drill fails closed', () {
    _writeActiveWorldCatalog(contentRoot);
    _mutateDrillManifest(
      contentRoot,
      world: 8,
      mutate: (drills) {
        drills.removeWhere((entry) => (entry as Map)['id'] == 'required');
      },
    );

    expect(
      validator.validateActiveWorldCatalogV1(contentRoot: contentRoot),
      contains(contains('manifest missing admitted drill id required')),
    );
  });

  test('duplicate and malformed admission index records fail closed', () {
    _writeActiveWorldCatalog(contentRoot);
    File(
      '${contentRoot.path}/worlds/world9/v1/sessions/w9.s01/drills/index.md',
    ).writeAsStringSync(
      '# Drills\n'
      '- required: Required drill\n'
      '- required: Duplicate drill\n'
      '- malformed record\n',
    );

    final errors = validator.validateActiveWorldCatalogV1(
      contentRoot: contentRoot,
    );
    expect(errors, contains(contains('duplicate drill admission id required')));
    expect(errors, contains(contains('malformed drill admission record')));
  });

  test('legacy compatibility checks IDs and navigation, not bundles', () {
    expect(tableFirstLessonOrder, const <String>[
      'preflop_mixed_checkpoint',
      'forced_bets_etalon',
      'action_order_btn_last',
      'position_ip_oop_basics',
      'range_advantage_basics',
      'range_advantage_continuation',
      'board_texture_buckets',
      'turn_barrel_vs_check',
      'turn_mixed_checkpoint',
      'river_value_vs_bluff',
      'river_discipline_basics',
      'river_checkback_basics',
      'river_bluff_selection',
      'river_bluffcatch_thresholds',
      'river_overbet_vs_standard',
      'river_jam_vs_blocker',
      'river_mixed_checkpoint',
      'exploit_adjustments_basics',
      'plan_builder_basics',
      'sizing_by_texture_basics',
      'blockers_basics',
      'value_targeting_basics',
      'pot_growth_basics',
      'check_vs_bet_basics',
      'bet_sizing_basics',
      'core_starting_hands',
    ]);
    expect(validator.validateLegacyTableFirstCompatibilityV1(), isEmpty);
    expect(
      validator.validateLegacyTableFirstCompatibilityV1(
        moduleIds: const <String>['valid_id', 'valid_id', 'Bad ID'],
      ),
      containsAll(<Matcher>[contains('duplicated'), contains('invalid')]),
    );
  });
}

void _writeActiveAct0Bundles(Directory contentRoot) {
  for (final id in validator.kActiveAct0ModuleBundleIdsV1) {
    final version = Directory('${contentRoot.path}/$id/v1')
      ..createSync(recursive: true);
    File('${version.path}/manifest.json').writeAsStringSync(
      jsonEncode(<String, Object>{'id': id, 'title': id, 'version': 'v1'}),
    );
    File('${version.path}/theory.md').writeAsStringSync('# Required theory\n');
    File('${version.path}/drills.jsonl').writeAsStringSync(
      '${jsonEncode(<String, Object>{'id': '${id}_drill', 'goal': 'Decide'})}\n',
    );
  }
}

void _writeActiveWorldCatalog(Directory contentRoot) {
  final sessionWorlds = <Map<String, Object?>>[];
  final drillWorlds = <Map<String, Object?>>[];
  for (var world = 0; world <= 10; world++) {
    final sessionId = 'w$world.s01';
    final relativeSessionPath =
        'content/worlds/world$world/v1/sessions/$sessionId/';
    final worldRoot = Directory('${contentRoot.path}/worlds/world$world/v1')
      ..createSync(recursive: true);
    File('${worldRoot.path}/world.md').writeAsStringSync('# World $world\n');
    Directory('${worldRoot.path}/sessions').createSync();
    File(
      '${worldRoot.path}/sessions/index.md',
    ).writeAsStringSync('# Sessions\n- $sessionId: Required session\n');
    final session = Directory('${worldRoot.path}/sessions/$sessionId')
      ..createSync(recursive: true);
    File('${session.path}/session.md').writeAsStringSync('# Session\n');
    File('${session.path}/notes.md').writeAsStringSync('# Notes\n');
    final drills = Directory('${session.path}/drills')..createSync();
    File('${drills.path}/index.md').writeAsStringSync(
      '# Drills\n'
      '- required: Required drill\n'
      '- second: Second required drill\n',
    );
    File('${drills.path}/d.required.json').writeAsStringSync(
      jsonEncode(<String, Object>{'id': 'required', 'prompt': 'Decide'}),
    );
    File('${drills.path}/d.second.json').writeAsStringSync(
      jsonEncode(<String, Object>{'id': 'second', 'prompt': 'Decide again'}),
    );
    sessionWorlds.add(<String, Object?>{
      'world': world,
      'sessions': <Object?>[
        <String, Object?>{'id': sessionId, 'path': relativeSessionPath},
      ],
    });
    drillWorlds.add(<String, Object?>{
      'world': world,
      'sessions': <Object?>[
        <String, Object?>{
          'id': sessionId,
          'path': relativeSessionPath,
          'drills': <Object?>[
            <String, Object?>{
              'id': 'required',
              'path': '${relativeSessionPath}drills/d.required.json',
            },
            <String, Object?>{
              'id': 'second',
              'path': '${relativeSessionPath}drills/d.second.json',
            },
          ],
        },
      ],
    });
  }
  final meta = Directory('${contentRoot.path}/_meta')..createSync();
  File(
    '${meta.path}/world_sessions_manifest_v1.json',
  ).writeAsStringSync(jsonEncode(<String, Object?>{'worlds': sessionWorlds}));
  File(
    '${meta.path}/world_drills_manifest_v1.json',
  ).writeAsStringSync(jsonEncode(<String, Object?>{'worlds': drillWorlds}));
}

void _mutateDrillManifest(
  Directory contentRoot, {
  required int world,
  required void Function(List<dynamic> drills) mutate,
}) {
  final file = File('${contentRoot.path}/_meta/world_drills_manifest_v1.json');
  final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final worlds = decoded['worlds']! as List<dynamic>;
  final worldEntry = worlds.cast<Map<String, dynamic>>().singleWhere(
    (entry) => entry['world'] == world,
  );
  final session = (worldEntry['sessions']! as List<dynamic>)
      .cast<Map<String, dynamic>>()
      .single;
  mutate(session['drills']! as List<dynamic>);
  file.writeAsStringSync(jsonEncode(decoded));
}

Matcher get exists =>
    predicate<FileSystemEntity>((entity) => entity.existsSync(), 'exists');
