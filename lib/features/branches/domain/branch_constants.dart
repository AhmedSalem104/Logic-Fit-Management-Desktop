enum BranchSectionCode { men, women, mixed }

extension BranchSectionCodeLabel on BranchSectionCode {
  String get labelAr => switch (this) {
    BranchSectionCode.men => 'رجالي',
    BranchSectionCode.women => 'سيدات',
    BranchSectionCode.mixed => 'ميكس',
  };
}

abstract final class BranchBootstrap {
  static const mainId = '7f341854-36a8-5fca-88e4-33be0d25c701';
  static const mainCode = 'MAIN';
  static const mainName = 'TOP GYM — الفرع الرئيسي';
  static const migrationAuditId = 'system:migration-v7:branch-main';

  static const sectionIds = <BranchSectionCode, String>{
    BranchSectionCode.men: '7f341854-36a8-5fca-88e4-33be0d25c711',
    BranchSectionCode.women: '7f341854-36a8-5fca-88e4-33be0d25c712',
    BranchSectionCode.mixed: '7f341854-36a8-5fca-88e4-33be0d25c713',
  };
}
