import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/core/design/design.dart';

void main() {
  test('M07 color tokens match the project spec', () {
    expect(AppColors.appBackgroundNavy.toARGB32(), 0xFF071A2E);
    expect(AppColors.deepNavySurface.toARGB32(), 0xFF0B223A);
    expect(AppColors.navySurfaceLight.toARGB32(), 0xFF102B47);
    expect(AppColors.champagneGold.toARGB32(), 0xFFC9A45C);
    expect(AppColors.warmGoldSoft.toARGB32(), 0xFFE7D3A0);
    expect(AppColors.warmWhite.toARGB32(), 0xFFFFF9EE);
    expect(AppColors.textPrimaryDark.toARGB32(), 0xFF102033);
    expect(AppColors.textPrimaryLight.toARGB32(), 0xFFF8FAFC);
    expect(AppColors.textSecondary.toARGB32(), 0xFF667085);
    expect(AppColors.softMasculineBlue.toARGB32(), 0xFFD7ECFF);
    expect(AppColors.softFemininePink.toARGB32(), 0xFFFFE0EA);
    expect(AppColors.dangerSoft.toARGB32(), 0xFFFDE2E2);
    expect(AppColors.successSoft.toARGB32(), 0xFFDFF7E8);
    expect(AppColors.disabledGrey.toARGB32(), 0xFFB8C0CC);
  });

  test('noun gender parser accepts only current noun gender codes', () {
    expect(NounGender.tryParse('m'), NounGender.masculine);
    expect(NounGender.tryParse('f'), NounGender.feminine);
    expect(NounGender.tryParse('mf'), NounGender.mixed);
    expect(NounGender.tryParse('x'), isNull);
    expect(NounGender.tryParse(''), isNull);
  });
}
