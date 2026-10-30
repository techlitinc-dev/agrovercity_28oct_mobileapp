/// Represents a financial/wallet transaction from /v1/payments/transactions
class TransactionItem {
  final String id;
  final double amount;
  final String direction; // 'in' or 'out'
  final String status; // 'completed', 'pending', 'failed'
  final String type; // 'procurement', 'order', 'refund', 'coins_reward', etc.
  final String title;
  final String subtitle;
  final DateTime createdAt;
  final String paymentMethod;
  final String? refId;

  TransactionItem({
    required this.id,
    required this.amount,
    required this.direction,
    required this.status,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.createdAt,
    this.paymentMethod = 'UPI / Razorpay',
    this.refId,
  });

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      id: json['id']?.toString() ?? json['transactionId']?.toString() ?? '',
      amount: ((json['amount'] ?? json['amountPaisa'] ?? 0) as num).toDouble() /
          (json.containsKey('amountPaisa') ? 100.0 : 1.0),
      direction: json['direction']?.toString().toLowerCase() ?? 'in',
      status: json['status']?.toString().toLowerCase() ?? 'completed',
      type: json['type']?.toString() ?? 'payment',
      title: json['title']?.toString() ?? json['purpose']?.toString() ?? 'Transaction',
      subtitle: json['subtitle']?.toString() ??
          (json['counterparty'] != null ? 'To/From: ${json['counterparty']}' : 'Agrovercity Settlement'),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      paymentMethod: json['paymentMethod']?.toString() ?? 'UPI Payment',
      refId: json['refId']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'direction': direction,
        'status': status,
        'type': type,
        'title': title,
        'subtitle': subtitle,
        'createdAt': createdAt.toIso8601String(),
        'paymentMethod': paymentMethod,
        'refId': refId,
      };
}

/// Represents Ratings & Reviews from /v1/ratings/mine and /v1/ratings/given
class RatingReviewItem {
  final String id;
  final int stars;
  final String comment;
  final String bookingKind;
  final String bookingId;
  final String reviewerName;
  final String reviewerRole;
  final List<String> tags;
  final DateTime createdAt;
  final String? reply;

  RatingReviewItem({
    required this.id,
    required this.stars,
    required this.comment,
    required this.bookingKind,
    required this.bookingId,
    required this.reviewerName,
    required this.reviewerRole,
    this.tags = const [],
    required this.createdAt,
    this.reply,
  });

  factory RatingReviewItem.fromJson(Map<String, dynamic> json) {
    return RatingReviewItem(
      id: json['id']?.toString() ?? json['ratingId']?.toString() ?? '',
      stars: (json['stars'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString() ?? '',
      bookingKind: json['bookingKind']?.toString() ?? 'general',
      bookingId: json['bookingId']?.toString() ?? '',
      reviewerName: json['reviewerName']?.toString() ??
          (json['targetRole'] == 'farmer' ? 'Kisan Trader / Mandi Buyer' : 'Verified Farmer'),
      reviewerRole: json['reviewerRole']?.toString() ??
          (json['targetRole'] ?? 'Buyer / Transporter'),
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      reply: json['reply']?.toString(),
    );
  }
}

/// Represents Saved Item from /v1/users/me/saved
class SavedItem {
  final String id;
  final String kind; // 'mandi-rate', 'tree', 'article', 'ad'
  final String refId;
  final String title;
  final Map<String, dynamic> snapshot;
  final DateTime createdAt;

  SavedItem({
    required this.id,
    required this.kind,
    required this.refId,
    required this.title,
    this.snapshot = const {},
    required this.createdAt,
  });

  factory SavedItem.fromJson(Map<String, dynamic> json) {
    return SavedItem(
      id: json['id']?.toString() ?? '',
      kind: json['kind']?.toString() ?? 'article',
      refId: json['refId']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Saved Item',
      snapshot: (json['snapshot'] as Map<String, dynamic>?) ?? {},
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Represents Followed entity from /v1/users/me/follows
class FollowedUser {
  final String userId;
  final String name;
  final String persona;
  final DateTime since;
  final String? avatarUrl;

  FollowedUser({
    required this.userId,
    required this.name,
    required this.persona,
    required this.since,
    this.avatarUrl,
  });

  factory FollowedUser.fromJson(Map<String, dynamic> json) {
    return FollowedUser(
      userId: json['userId']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Agri Specialist',
      persona: json['persona']?.toString() ?? 'Expert',
      since: json['since'] != null
          ? DateTime.tryParse(json['since'].toString()) ?? DateTime.now()
          : DateTime.now(),
      avatarUrl: json['avatarUrl']?.toString(),
    );
  }
}

/// Represents Referrals summary from /v1/referrals/summary and /v1/referrals
class ReferralInfo {
  final String referralCode;
  final String shareLink;
  final String shareMessage;
  final int totalInvited;
  final int totalJoined;
  final int totalCoinsEarned;
  final List<Map<String, dynamic>> milestones;
  final List<Map<String, dynamic>> recentInvites;

  ReferralInfo({
    required this.referralCode,
    required this.shareLink,
    required this.shareMessage,
    this.totalInvited = 0,
    this.totalJoined = 0,
    this.totalCoinsEarned = 0,
    this.milestones = const [],
    this.recentInvites = const [],
  });

  factory ReferralInfo.fromJson(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>? ?? {};
    final miles = (json['milestones'] as List<dynamic>?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        [];
    final invites = (json['invites'] as List<dynamic>?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        [];

    return ReferralInfo(
      referralCode: json['referralCode']?.toString() ?? 'AGRO-FARM-2026',
      shareLink: json['shareLink']?.toString() ?? 'https://agrovercity.in/r/farmer',
      shareMessage: json['shareMessage']?.toString() ??
          'Join Agrovercity with my code to earn 100 AgriCoins!',
      totalInvited: (stats['invited'] as num?)?.toInt() ??
          (json['totalInvited'] as num?)?.toInt() ??
          0,
      totalJoined: (stats['joined'] as num?)?.toInt() ??
          (json['totalJoined'] as num?)?.toInt() ??
          0,
      totalCoinsEarned: (stats['totalEarnedCoins'] as num?)?.toInt() ??
          (json['agriCoinsEarned'] as num?)?.toInt() ??
          0,
      milestones: miles,
      recentInvites: invites,
    );
  }
}

/// Represents Document in Document Vault from /v1/vault/documents
class VaultDocument {
  final String id;
  final String docType; // 'aadhaar', '712', 'bankPassbook', 'soilHealthCard', 'other'
  final String fileName;
  final String? downloadUrl;
  final DateTime uploadedAt;
  final int sizeBytes;

  VaultDocument({
    required this.id,
    required this.docType,
    required this.fileName,
    this.downloadUrl,
    required this.uploadedAt,
    this.sizeBytes = 0,
  });

  factory VaultDocument.fromJson(Map<String, dynamic> json) {
    return VaultDocument(
      id: json['id']?.toString() ?? '',
      docType: json['docType']?.toString() ?? 'other',
      fileName: json['fileName']?.toString() ?? 'document.pdf',
      downloadUrl: json['downloadUrl']?.toString(),
      uploadedAt: json['uploadedAt'] != null
          ? DateTime.tryParse(json['uploadedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
    );
  }

  String get readableType {
    switch (docType) {
      case 'aadhaar':
        return 'Aadhaar Card';
      case '712':
        return '7/12 Land Record (Satbara)';
      case 'bankPassbook':
        return 'Bank Passbook / Cheque';
      case 'soilHealthCard':
        return 'Soil Health Card';
      case 'other':
      default:
        return 'Agri Document';
    }
  }

  String get readableSize {
    if (sizeBytes <= 0) return 'Verified Document';
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
