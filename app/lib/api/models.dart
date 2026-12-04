DateTime? _date(dynamic v) => v is String ? DateTime.tryParse(v) : null;
int _int(dynamic v) => v is num ? v.toInt() : 0;

class TicketSummary {
  final String id;
  final String title;
  final String category;
  final String categoryName;
  final String venue;
  final String? posterUrl;
  final int minPrice;
  final String status; // ON_SALE / SOLD_OUT / COMING_SOON
  final int remaining;
  final DateTime? nextShowAt;
  final int? rank;

  TicketSummary({
    required this.id,
    required this.title,
    required this.category,
    required this.categoryName,
    required this.venue,
    required this.posterUrl,
    required this.minPrice,
    required this.status,
    required this.remaining,
    required this.nextShowAt,
    this.rank,
  });

  factory TicketSummary.fromJson(Map<String, dynamic> j) => TicketSummary(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        category: (j['category'] ?? '') as String,
        categoryName: (j['categoryName'] ?? '') as String,
        venue: (j['venue'] ?? '') as String,
        posterUrl: j['posterUrl'] as String?,
        minPrice: _int(j['minPrice']),
        status: (j['status'] ?? 'ON_SALE') as String,
        remaining: _int(j['remaining']),
        nextShowAt: _date(j['nextShowAt']),
        rank: j['rank'] is num ? (j['rank'] as num).toInt() : null,
      );
}

class Show {
  final String id;
  final DateTime startsAt;
  final int price;
  final int remaining;

  Show({required this.id, required this.startsAt, required this.price, required this.remaining});

  factory Show.fromJson(Map<String, dynamic> j) => Show(
        id: j['id'] as String,
        startsAt: _date(j['startsAt']) ?? DateTime.now().toUtc(),
        price: _int(j['price']),
        remaining: _int(j['remaining']),
      );
}

class TicketDetail extends TicketSummary {
  final String description;
  final String notice;
  final int maxPerOrder;
  final DateTime? saleOpensAt;
  final List<Show> shows;

  TicketDetail({
    required super.id,
    required super.title,
    required super.category,
    required super.categoryName,
    required super.venue,
    required super.posterUrl,
    required super.minPrice,
    required super.status,
    required super.remaining,
    required super.nextShowAt,
    required this.description,
    required this.notice,
    required this.maxPerOrder,
    required this.saleOpensAt,
    required this.shows,
  });

  factory TicketDetail.fromJson(Map<String, dynamic> j) {
    final s = TicketSummary.fromJson(j);
    return TicketDetail(
      id: s.id,
      title: s.title,
      category: s.category,
      categoryName: s.categoryName,
      venue: s.venue,
      posterUrl: s.posterUrl,
      minPrice: s.minPrice,
      status: s.status,
      remaining: s.remaining,
      nextShowAt: s.nextShowAt,
      description: (j['description'] ?? '') as String,
      notice: (j['notice'] ?? '') as String,
      maxPerOrder: j['maxPerOrder'] is num ? (j['maxPerOrder'] as num).toInt() : 1,
      saleOpensAt: _date(j['saleOpensAt']),
      shows: ((j['shows'] as List?) ?? [])
          .map((e) => Show.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class TicketPage {
  final List<TicketSummary> items;
  final String? nextCursor;
  final int total;
  TicketPage(this.items, this.nextCursor, this.total);

  factory TicketPage.fromJson(Map<String, dynamic> j) => TicketPage(
        ((j['items'] as List?) ?? [])
            .map((e) => TicketSummary.fromJson(e as Map<String, dynamic>))
            .toList(),
        j['nextCursor'] as String?,
        _int(j['total']),
      );
}

class User {
  final String id;
  final String name;
  final String username;
  final String? phone;
  User({required this.id, required this.name, required this.username, this.phone});

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: '${j['id'] ?? ''}',
        name: (j['name'] ?? '') as String,
        username: (j['username'] ?? '') as String,
        phone: j['phone'] as String?,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'username': username, 'phone': phone};
}

class AuthSession {
  final User user;
  final String accessToken;
  final String refreshToken;
  AuthSession(this.user, this.accessToken, this.refreshToken);

  factory AuthSession.fromJson(Map<String, dynamic> j) => AuthSession(
        User.fromJson((j['user'] as Map?)?.cast<String, dynamic>() ?? const {}),
        j['accessToken'] as String,
        j['refreshToken'] as String,
      );
}

class Reservation {
  final String id;
  final String status;
  final int quantity;
  final int unitPrice;
  final int totalPrice;
  final DateTime? createdAt;
  final String ticketId;
  final String ticketTitle;
  final String venue;
  final String? posterUrl;
  final DateTime? showStartsAt;

  Reservation({
    required this.id,
    required this.status,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    required this.createdAt,
    required this.ticketId,
    required this.ticketTitle,
    required this.venue,
    required this.posterUrl,
    required this.showStartsAt,
  });

  factory Reservation.fromJson(Map<String, dynamic> j) {
    final t = (j['ticket'] as Map?)?.cast<String, dynamic>() ?? const {};
    final s = (j['show'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Reservation(
      id: '${j['id'] ?? ''}',
      status: (j['status'] ?? '') as String,
      quantity: _int(j['quantity']),
      unitPrice: _int(j['unitPrice']),
      totalPrice: _int(j['totalPrice']),
      createdAt: _date(j['createdAt']),
      ticketId: '${t['id'] ?? ''}',
      ticketTitle: (t['title'] ?? '') as String,
      venue: (t['venue'] ?? '') as String,
      posterUrl: t['posterUrl'] as String?,
      showStartsAt: _date(s['startsAt']),
    );
  }
}
