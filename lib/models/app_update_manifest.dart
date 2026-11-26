class AppUpdateManifest {
  const AppUpdateManifest({
    required this.version,
    required this.downloadUrl,
    this.buildNumber,
    this.releaseNotes,
  });

  final String version;
  final Uri downloadUrl;
  final int? buildNumber;
  final String? releaseNotes;

  factory AppUpdateManifest.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final downloadUrlValue = json['download_url'];
    final buildNumberValue = json['build_number'];
    final releaseNotesValue = json['release_notes'];

    if (version is! String || version.trim().isEmpty) {
      throw const FormatException('Update manifest version is missing.');
    }
    if (downloadUrlValue is! String || downloadUrlValue.trim().isEmpty) {
      throw const FormatException('Update manifest download_url is missing.');
    }

    final downloadUrl = Uri.tryParse(downloadUrlValue);
    if (downloadUrl == null ||
        downloadUrl.scheme != 'https' ||
        downloadUrl.host.isEmpty) {
      throw const FormatException(
        'Update download URL must be a valid HTTPS URL.',
      );
    }

    int? buildNumber;
    if (buildNumberValue != null) {
      buildNumber = int.tryParse(buildNumberValue.toString());
      if (buildNumber == null || buildNumber < 1) {
        throw const FormatException('Update build_number must be positive.');
      }
    }

    return AppUpdateManifest(
      version: version.trim(),
      downloadUrl: downloadUrl,
      buildNumber: buildNumber,
      releaseNotes: releaseNotesValue is String
          ? releaseNotesValue.trim()
          : null,
    );
  }

  bool isNewerThan({
    required String currentVersion,
    required String currentBuildNumber,
  }) {
    if (buildNumber != null) {
      final installedBuild = int.tryParse(currentBuildNumber);
      return installedBuild != null && buildNumber! > installedBuild;
    }
    return compareVersions(version, currentVersion) > 0;
  }
}

int compareVersions(String first, String second) {
  final firstParts = _parseVersion(first);
  final secondParts = _parseVersion(second);
  if (firstParts == null || secondParts == null) {
    throw const FormatException('Version must contain numeric components.');
  }

  final length = firstParts.length > secondParts.length
      ? firstParts.length
      : secondParts.length;
  for (var index = 0; index < length; index++) {
    final firstPart = index < firstParts.length ? firstParts[index] : 0;
    final secondPart = index < secondParts.length ? secondParts[index] : 0;
    if (firstPart != secondPart) return firstPart.compareTo(secondPart);
  }
  return 0;
}

List<int>? _parseVersion(String version) {
  final normalized = version.trim().replaceFirst(RegExp(r'^[vV]'), '');
  if (normalized.isEmpty) return null;
  final parts = normalized.split('.');
  final parsed = <int>[];
  for (final part in parts) {
    final number = int.tryParse(part);
    if (number == null || number < 0) return null;
    parsed.add(number);
  }
  return parsed;
}
