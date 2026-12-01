/// Categories used in public application release notes.
enum ReleaseChangeType {
  newFeature,
  improvement,
  bugFix,
  security,
  removed,
}

extension ReleaseChangeTypeLabel on ReleaseChangeType {
  String get label {
    switch (this) {
      case ReleaseChangeType.newFeature:
        return 'New Features';
      case ReleaseChangeType.improvement:
        return 'Improvements';
      case ReleaseChangeType.bugFix:
        return 'Bug Fixes';
      case ReleaseChangeType.security:
        return 'Security Updates';
      case ReleaseChangeType.removed:
        return 'Removed Features';
    }
  }
}

/// An individual change included in a public release.
class ReleaseChange {
  final ReleaseChangeType type;
  final String description;

  const ReleaseChange({
    required this.type,
    required this.description,
  });
}

/// A verified public application release.
class AppRelease {
  final String version;
  final int buildNumber;
  final String releaseDate;
  final String summary;
  final List<ReleaseChange> changes;

  const AppRelease({
    required this.version,
    required this.buildNumber,
    required this.releaseDate,
    required this.summary,
    required this.changes,
  });

  String get identifier => '$version+$buildNumber';

  List<ReleaseChange> changesOfType(ReleaseChangeType type) {
    return changes
        .where((change) => change.type == type)
        .toList(growable: false);
  }
}

/// Permanent, offline-accessible public release history.
///
/// Add verified release notes before each public release.
/// Keep previous entries intact.
/// Do not include unpublished development builds.
class ReleaseHistory {
  ReleaseHistory._();

  static const List<AppRelease> releases = <AppRelease>[
    AppRelease(
      version: '1.2.0',
      buildNumber: 17,
      releaseDate: '1 December 2026',
      summary: 'Introducing Hazard Hunter and 156 editable '
          'occupational health and safety document templates.',
      changes: <ReleaseChange>[
        ReleaseChange(
          type: ReleaseChangeType.newFeature,
          description: 'Hazard Hunter: six interactive safety '
              'missions featuring 33 workplace hazards.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.newFeature,
          description: 'XP, achievements, player rankings and '
              'campaign progression.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.newFeature,
          description: '108 safety checklists and compliance audits.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.newFeature,
          description: '43 editable legal appointment documents.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.newFeature,
          description: 'Five Excel registers and logs.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.improvement,
          description: 'Automatic cloud saving and restoration '
              'of Hazard Hunter progress.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.improvement,
          description: 'Categorised and searchable document libraries.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.improvement,
          description: 'Editable Word and Excel documents with '
              'native Save As functionality.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.improvement,
          description: 'Shared daily document allowances of '
              '2 for Free users and 20 for Pro users.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.bugFix,
          description: 'Moved Hazard Hunter from Home to Safety Tools.',
        ),
        ReleaseChange(
          type: ReleaseChangeType.bugFix,
          description: 'Restored release information in the Updates section.',
        ),
      ],
    ),
  ];

  static List<AppRelease> get newestFirst {
    final sorted = List<AppRelease>.of(releases);
    sorted.sort(
      (a, b) => b.buildNumber.compareTo(a.buildNumber),
    );
    return List<AppRelease>.unmodifiable(sorted);
  }

  static AppRelease? get latest {
    final sorted = newestFirst;
    return sorted.isEmpty ? null : sorted.first;
  }

  static AppRelease? findByBuild(int buildNumber) {
    for (final release in releases) {
      if (release.buildNumber == buildNumber) {
        return release;
      }
    }
    return null;
  }
}