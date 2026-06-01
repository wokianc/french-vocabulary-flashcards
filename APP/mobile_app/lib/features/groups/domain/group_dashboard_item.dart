class HomeDashboardData {
  const HomeDashboardData({
    required this.libraryName,
    required this.syncStatusText,
    required this.groups,
    required this.hasLibrary,
  });

  final String libraryName;
  final String syncStatusText;
  final List<GroupDashboardItem> groups;
  final bool hasLibrary;

  bool get hasGroups => groups.isNotEmpty;
}

class GroupDashboardItem {
  const GroupDashboardItem({
    required this.id,
    required this.name,
    required this.visibleCardCount,
    required this.progressPercent,
    required this.hasPendingSync,
  });

  final String id;
  final String name;
  final int visibleCardCount;
  final double progressPercent;
  final bool hasPendingSync;

  bool get isEnabled => visibleCardCount > 0;

  String get progressLabel => '${progressPercent.toStringAsFixed(1)}%';

  String get visibleCardCountLabel {
    if (visibleCardCount == 1) {
      return '1 active card';
    }
    return '$visibleCardCount active cards';
  }
}
