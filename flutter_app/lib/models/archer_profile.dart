import 'dart:math';

import 'archery_session.dart';

String _randomHex(int length) {
  final rand = Random.secure();
  return List<String>.generate(
    length,
    (_) => rand.nextInt(16).toRadixString(16),
  ).join();
}

String generateBowId() => 'bow-${_randomHex(8)}';

String generateArcherId([String? dateWib]) {
  final compactDate = (dateWib ?? getTodayWib()).replaceAll('-', '');
  return 'arc-prof-$compactDate-${_randomHex(8)}';
}

double? parseOptionalPositiveMetric(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final parsed = double.tryParse(trimmed.replaceAll(',', '.'));
  if (parsed == null || !parsed.isFinite || parsed <= 0) {
    return null;
  }
  return parsed;
}

/// Memvalidasi angka opsional positif (mis. Berat Tarik `#` atau Draw Length `"`).
String? validateOptionalPositiveMetric(
  String raw, {
  required String fieldLabel,
  required double min,
  required double max,
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final parsed = double.tryParse(trimmed.replaceAll(',', '.'));
  if (parsed == null || !parsed.isFinite || parsed <= 0) {
    return '$fieldLabel harus berupa angka positif.';
  }
  if (parsed < min || parsed > max) {
    return '$fieldLabel harus di antara ${formatNumberValue(min)}–${formatNumberValue(max)}.';
  }
  return null;
}

/// Validasi ketat alamat Gmail unik (case-insensitive) antar profil pemanah.
String? validateGmailAddress(
  String raw, {
  Iterable<ArcherProfile> existing = const <ArcherProfile>[],
  String? excludeArcherId,
}) {
  final normalized = raw.trim().toLowerCase();
  if (normalized.isEmpty) {
    return 'Akun Gmail wajib diisi.';
  }
  if (RegExp(r'\s').hasMatch(normalized)) {
    return 'Alamat Gmail tidak boleh mengandung spasi.';
  }
  final parts = normalized.split('@');
  if (parts.length != 2 || parts[1] != 'gmail.com') {
    return 'Gunakan alamat akun @gmail.com yang valid.';
  }
  final local = parts[0];
  final validSingle = RegExp(r'^[a-z0-9]$');
  final validMulti = RegExp(r'^[a-z0-9][a-z0-9._+-]{0,62}[a-z0-9]$');
  if ((!validSingle.hasMatch(local) && !validMulti.hasMatch(local)) ||
      local.contains('..')) {
    return 'Format nama pengguna @gmail.com tidak valid.';
  }
  final duplicate = existing.any(
    (item) =>
        item.id != excludeArcherId &&
        item.gmail.trim().toLowerCase() == normalized,
  );
  if (duplicate) {
    return 'Akun Gmail ini sudah terdaftar untuk pemanah lain.';
  }
  return null;
}

/// Model busur terstruktur milik seorang pemanah (offline-first).
class ArcherBow {
  const ArcherBow({
    required this.id,
    required this.name,
    this.drawWeightLb,
    this.drawLengthIn,
  });

  final String id;
  final String name;
  final double? drawWeightLb;
  final double? drawLengthIn;

  String get specSummary {
    final parts = <String>[
      if (drawWeightLb != null) '${formatNumberValue(drawWeightLb!)}#',
      if (drawLengthIn != null) '${formatNumberValue(drawLengthIn!)}"',
    ];
    return parts.join(' · ');
  }

  String get drawLengthPresetValue =>
      drawLengthIn != null ? '${formatNumberValue(drawLengthIn!)}"' : '';

  ArcherBow copyWith({
    String? id,
    String? name,
    double? drawWeightLb,
    bool clearDrawWeightLb = false,
    double? drawLengthIn,
    bool clearDrawLengthIn = false,
  }) {
    return ArcherBow(
      id: id ?? this.id,
      name: name ?? this.name,
      drawWeightLb:
          clearDrawWeightLb ? null : (drawWeightLb ?? this.drawWeightLb),
      drawLengthIn:
          clearDrawLengthIn ? null : (drawLengthIn ?? this.drawLengthIn),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name.trim(),
      if (drawWeightLb != null) 'drawWeightLb': drawWeightLb,
      if (drawLengthIn != null) 'drawLengthIn': drawLengthIn,
    };
  }

  factory ArcherBow.fromJson(Object? raw) {
    if (raw is String) {
      final trimmed = raw.trim();
      return ArcherBow(id: generateBowId(), name: trimmed);
    }
    if (raw is Map<dynamic, dynamic>) {
      final map = Map<String, dynamic>.from(raw);
      final rawWeight = map['drawWeightLb'];
      final rawLength = map['drawLengthIn'];
      final weight = switch (rawWeight) {
        num n when n.isFinite && n > 0 => n.toDouble(),
        String s => parseOptionalPositiveMetric(s),
        _ => null,
      };
      final length = switch (rawLength) {
        num n when n.isFinite && n > 0 => n.toDouble(),
        String s => parseOptionalPositiveMetric(s),
        _ => null,
      };
      final idRaw = (map['id'] ?? '').toString().trim();
      return ArcherBow(
        id: idRaw.isNotEmpty ? idRaw : generateBowId(),
        name: (map['name'] ?? '').toString().trim(),
        drawWeightLb: weight,
        drawLengthIn: length,
      );
    }
    return ArcherBow(id: generateBowId(), name: '');
  }
}

/// Profil pemanah offline-only (Gmail adalah PII lokal dan tidak pernah dikirim ke server AI).
class ArcherProfile {
  const ArcherProfile({
    required this.id,
    required this.name,
    required this.gmail,
    this.bows = const <ArcherBow>[],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String gmail;
  final List<ArcherBow> bows;
  final String createdAt;
  final String updatedAt;

  String get initials {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) {
      return 'P';
    }
    if (words.length == 1) {
      final w = words.first;
      return w.substring(0, w.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  ArcherProfile copyWith({
    String? id,
    String? name,
    String? gmail,
    List<ArcherBow>? bows,
    String? createdAt,
    String? updatedAt,
  }) {
    return ArcherProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      gmail: gmail ?? this.gmail,
      bows: bows ?? this.bows,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name.trim(),
      'gmail': gmail.trim().toLowerCase(),
      'bows': bows.map((b) => b.toJson()).toList(),
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  factory ArcherProfile.fromJson(Map<String, dynamic> map) {
    final rawBows = map['bows'];
    final parsedBows = rawBows is List<dynamic>
        ? rawBows
            .map(ArcherBow.fromJson)
            .where((b) => b.name.isNotEmpty)
            .toList()
        : <ArcherBow>[];
    final idRaw = (map['id'] ?? '').toString().trim();
    final createdRaw = (map['createdAt'] ?? '').toString().trim();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final createdAt = createdRaw.isNotEmpty ? createdRaw : nowIso;
    final updatedRaw = (map['updatedAt'] ?? '').toString().trim();

    return ArcherProfile(
      id: idRaw.isNotEmpty ? idRaw : generateArcherId(),
      name: (map['name'] ?? '').toString().trim(),
      gmail: (map['gmail'] ?? '').toString().trim().toLowerCase(),
      bows: parsedBows,
      createdAt: createdAt,
      updatedAt: updatedRaw.isNotEmpty ? updatedRaw : createdAt,
    );
  }
}
