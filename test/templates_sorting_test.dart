import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/widgets/templates_tab_view.dart';

void main() {
  group('TemplatesTabView sorting', () {
    test(
      'places newly created custom templates and frequently used templates above unused starters',
      () {
        final starters = DecisionRepository.buildStarterTemplates();
        final olderNewCustom = DecisionTemplate(
          id: 'custom_old_new',
          name: 'Earlier Custom',
          prompt: 'Pick one',
          mediaType: MediaType.text,
          questionType: QuestionType.trueFalse,
          createdAt: DateTime(2026, 12, 5, 10, 0),
          updatedAt: DateTime(2026, 12, 5, 10, 0),
        );
        final newestCustom = DecisionTemplate(
          id: 'custom_newest',
          name: 'Brand New Custom',
          prompt: 'Pick one',
          mediaType: MediaType.image,
          questionType: QuestionType.trueFalse,
          createdAt: DateTime(2026, 12, 6, 0, 30),
          updatedAt: DateTime(2026, 12, 6, 0, 30),
        );
        final frequentCustom = DecisionTemplate(
          id: 'custom_freq',
          name: 'Used Custom',
          prompt: 'Pick one',
          mediaType: MediaType.text,
          questionType: QuestionType.trueFalse,
          createdAt: DateTime(2026, 12, 1, 9, 0),
          updatedAt: DateTime(2026, 12, 4, 9, 0),
        );

        final allTemplates = <DecisionTemplate>[
          ...starters,
          olderNewCustom,
          frequentCustom,
          newestCustom,
        ];

        final runCounts = <String, int>{
          starters[2].id: 5, // Photo Choice Helper -> most frequently used
          frequentCustom.id: 3, // Used Custom -> 3 runs
          starters[1].id: 1, // What to Eat -> 1 run
        };

        final sorted = TemplatesTabView.sortTemplates(
          allTemplates,
          runCountForTemplate: (id) => runCounts[id] ?? 0,
        );

        // 1. Newly created (0-run) custom templates newest-first
        expect(sorted[0].id, equals('custom_newest'));
        expect(sorted[1].id, equals('custom_old_new'));
        // 2. Frequently used templates descending by run count
        expect(sorted[2].id, equals(starters[2].id));
        expect(sorted[3].id, equals('custom_freq'));
        expect(sorted[4].id, equals(starters[1].id));
        // 3. Unused starters start with the lead starter and interleave Photo & Text
        expect(sorted[5].id, equals(starters[0].id));
        expect(sorted[6].mediaType, equals(MediaType.text));
      },
    );

    test(
      'interleaves image and text starter templates evenly when viewing All',
      () {
        final starters = DecisionRepository.buildStarterTemplates();
        final sorted = TemplatesTabView.sortTemplates(
          starters,
          runCountForTemplate: (_) => 0,
        );

        expect(sorted.length, equals(starters.length));
        expect(sorted[0].mediaType, equals(MediaType.image));
        expect(sorted[1].mediaType, equals(MediaType.text));

        // Verify no long run of only image templates (at most 3 consecutive images)
        var maxConsecutiveImages = 0;
        var currentImages = 0;
        for (final t in sorted) {
          if (t.mediaType == MediaType.image) {
            currentImages++;
            if (currentImages > maxConsecutiveImages) {
              maxConsecutiveImages = currentImages;
            }
          } else {
            currentImages = 0;
          }
        }
        expect(maxConsecutiveImages, lessThanOrEqualTo(3));
      },
    );

    testWidgets(
      'renders newly created and frequent templates at the top of TemplatesTabView with badges',
      (tester) async {
        final starters = DecisionRepository.buildStarterTemplates().take(2).toList();
        final newlyCreated = DecisionTemplate(
          id: 'custom_top_1',
          name: 'My Fresh Template',
          prompt: 'Is this great?',
          mediaType: MediaType.image,
          questionType: QuestionType.trueFalse,
          createdAt: DateTime(2026, 12, 6, 0, 40),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TemplatesTabView(
                templates: <DecisionTemplate>[...starters, newlyCreated],
                runCountForTemplate: (id) => id == starters[1].id ? 4 : 0,
                onRefresh: () async {},
                onSelectTemplate: (_) {},
                onEditTemplate: (_) {},
                onDeleteTemplate: (_) {},
                onCompareRuns: (_) {},
                onCreateTemplate: () {},
                onImportJson: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final freshY = tester.getTopLeft(find.text('My Fresh Template')).dy;
        final frequentY = tester.getTopLeft(find.text(starters[1].name)).dy;
        final unusedY = tester.getTopLeft(find.text(starters[0].name)).dy;

        expect(freshY, lessThan(frequentY));
        expect(frequentY, lessThan(unusedY));
        expect(find.text('Newly created'), findsOneWidget);
        expect(find.text('Frequent'), findsOneWidget);
      },
    );
  });
}
