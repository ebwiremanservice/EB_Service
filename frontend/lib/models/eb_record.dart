library;

class EbRecord {
  final String? id;
  final String zone;
  final String ebNumber;
  final List<String> ebNumbers;
  final String consumerName;
  final String mobileNumber;
  final String landmarkNotes;
  final double latitude;
  final double longitude;
  final String address;
  final DateTime? scheduledDate;
  final String visitStatus;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EbRecord({
    this.id,
    this.zone = 'General',
    required this.ebNumber,
    this.ebNumbers = const [],
    this.consumerName = '',
    this.mobileNumber = '',
    this.landmarkNotes = '',
    required this.latitude,
    required this.longitude,
    this.address = '',
    this.scheduledDate,
    this.visitStatus = 'Pending',
    this.createdAt,
    this.updatedAt,
  });

  /// Returns all EB numbers associated with this house/address, falling back to [ebNumber].
  List<String> get allEbNumbers {
    if (ebNumbers.isNotEmpty) return ebNumbers;
    return ebNumber.isNotEmpty ? [ebNumber] : const [];
  }

  // ── Helper Getters for Scheduling ──────────────────────────────────────────
  bool get isScheduled => scheduledDate != null;

  bool get isToday {
    if (scheduledDate == null) return false;
    final now = DateTime.now();
    final s = scheduledDate!.toLocal();
    return s.year == now.year && s.month == now.month && s.day == now.day;
  }

  bool get isTomorrow {
    if (scheduledDate == null) return false;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final s = scheduledDate!.toLocal();
    return s.year == tomorrow.year &&
        s.month == tomorrow.month &&
        s.day == tomorrow.day;
  }

  // ── Deserialise from JSON (API response) ──────────────────────────────────
  factory EbRecord.fromJson(Map<String, dynamic> json) {
    final coords = json['location']?['coordinates'] as List<dynamic>?;
    final lng = (coords != null && coords.length == 2)
        ? (coords[0] as num).toDouble()
        : 0.0;
    final lat = (coords != null && coords.length == 2)
        ? (coords[1] as num).toDouble()
        : 0.0;

    final primaryEb = (json['ebNumber'] as String? ?? '').trim();
    final rawEbList = (json['ebNumbers'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        [];
    final normalizedEbList = rawEbList.isNotEmpty
        ? rawEbList
        : (primaryEb.isNotEmpty ? [primaryEb] : <String>[]);

    return EbRecord(
      id: json['_id'] as String?,
      zone: json['zone'] as String? ?? 'General',
      ebNumber: primaryEb.isNotEmpty
          ? primaryEb
          : (normalizedEbList.isNotEmpty ? normalizedEbList.first : ''),
      ebNumbers: normalizedEbList,
      consumerName: json['consumerName'] as String? ?? '',
      mobileNumber: json['mobileNumber'] as String? ?? '',
      landmarkNotes: json['landmarkNotes'] as String? ?? '',
      latitude: lat,
      longitude: lng,
      address: json['address'] as String? ?? '',
      scheduledDate: json['scheduledDate'] != null
          ? DateTime.tryParse(json['scheduledDate'] as String)
          : null,
      visitStatus: json['visitStatus'] as String? ?? 'Pending',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }

  // ── Serialise to JSON (for POST / PUT request body) ──────────────────────
  Map<String, dynamic> toJson() => {
        'zone': zone,
        'ebNumber': ebNumber,
        'ebNumbers': allEbNumbers,
        'consumerName': consumerName,
        'mobileNumber': mobileNumber,
        'landmarkNotes': landmarkNotes,
        'latitude': latitude,
        'longitude': longitude,
        'address': address,
        if (scheduledDate != null)
          'scheduledDate': scheduledDate!.toIso8601String(),
        'visitStatus': visitStatus,
      };

  EbRecord copyWith({
    String? id,
    String? zone,
    String? ebNumber,
    List<String>? ebNumbers,
    String? consumerName,
    String? mobileNumber,
    String? landmarkNotes,
    double? latitude,
    double? longitude,
    String? address,
    DateTime? scheduledDate,
    String? visitStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EbRecord(
      id: id ?? this.id,
      zone: zone ?? this.zone,
      ebNumber: ebNumber ?? this.ebNumber,
      ebNumbers: ebNumbers ?? this.ebNumbers,
      consumerName: consumerName ?? this.consumerName,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      landmarkNotes: landmarkNotes ?? this.landmarkNotes,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      visitStatus: visitStatus ?? this.visitStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() =>
      'EbRecord(zone: $zone, ebNumber: $ebNumber, lat: $latitude, lng: $longitude, scheduled: $scheduledDate)';
}
