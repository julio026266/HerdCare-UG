import 'package:flutter_test/flutter_test.dart';
import 'package:herdcare/guides/cattle_content.dart';
import 'package:herdcare/guides/goat_sheep_content.dart';

void main() {
  group('Cattle breeding plan', () {
    final served = DateTime(2026, 1, 1);
    final plan = cattleBreedingPlan(served);

    test('due date is 283 days after service', () {
      final due = plan.firstWhere((e) => e.title == 'Due to calve');
      expect(due.date, served.add(const Duration(days: 283)));
      expect(due.key, isTrue);
    });

    test('vet pregnancy test at 7 weeks, dry off 60 days before calving', () {
      expect(plan.firstWhere((e) => e.title.startsWith('Pregnancy test')).date, served.add(const Duration(days: 49)));
      expect(plan.firstWhere((e) => e.title.startsWith('Dry off')).date, served.add(const Duration(days: 223)));
    });

    test('events are in date order', () {
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].date.isBefore(plan[i - 1].date), isFalse);
      }
    });
  });

  group('Cattle life stage', () {
    test('newborn, young calf, weaner', () {
      expect(cattleLifeStage(3).name, startsWith('Newborn calf'));
      expect(cattleLifeStage(30).name, startsWith('Young calf'));
      expect(cattleLifeStage(120).name, startsWith('Weaner'));
    });

    test('S19 tip only for heifer calves', () {
      bool hasS19(String? sex) => cattleLifeStage(120, sex: sex).tips.any((t) => t.contains('S19'));
      expect(hasS19('female'), isTrue);
      expect(hasS19('male'), isFalse);
    });

    test('heifer, young bull, adult cow, breeding bull', () {
      expect(cattleLifeStage(300, sex: 'female').name, startsWith('Heifer'));
      expect(cattleLifeStage(300, sex: 'male').name, startsWith('Young bull'));
      expect(cattleLifeStage(1000, sex: 'female').name, 'Adult cow');
      expect(cattleLifeStage(1000, sex: 'male').name, 'Breeding bull');
    });
  });

  test('pregnancy stage text follows the due date', () {
    expect(cattlePregnancyStage(3), contains('any day'));
    expect(cattlePregnancyStage(20), contains('steaming up'));
    expect(cattlePregnancyStage(50), contains('Dry period'));
    expect(cattlePregnancyStage(-10), contains('Past the due date'));
  });

  test('goat plan still due 150 days after mating', () {
    final mated = DateTime(2026, 1, 1);
    final due = breedingPlan(goatBiology, mated).firstWhere((e) => e.key);
    expect(due.date, mated.add(const Duration(days: 150)));
  });

  test('cattle guide has 13 sections', () {
    expect(cattleGuide.length, 13);
  });
}
