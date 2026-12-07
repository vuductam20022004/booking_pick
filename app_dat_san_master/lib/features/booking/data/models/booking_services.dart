class AddonSelection {
  const AddonSelection(this.serviceId, this.quantity);

  final int serviceId;
  final int quantity;

  Map<String, int> toJson() => {'serviceId': serviceId, 'quantity': quantity};
}

class BookedAddon {
  const BookedAddon({
    required this.name,
    required this.unit,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  final String name;
  final String unit;
  final int quantity;
  final int unitPrice;
  final int lineTotal;

  factory BookedAddon.fromJson(Map<String, dynamic> json) => BookedAddon(
    name: json['name'] as String,
    unit: json['unit'] as String,
    quantity: (json['quantity'] as num).toInt(),
    unitPrice: (json['unitPrice'] as num).toInt(),
    lineTotal: (json['lineTotal'] as num).toInt(),
  );
}

class BookingQuote {
  const BookingQuote({
    required this.totalHour,
    required this.totalPrice,
    required this.courtTotal,
    required this.serviceTotal,
    required this.services,
  });

  final int totalHour;
  final int totalPrice;
  final int courtTotal;
  final int serviceTotal;
  final List<BookedAddon> services;

  factory BookingQuote.fromJson(Map<String, dynamic> json) => BookingQuote(
    totalHour: (json['totalHour'] as num).toInt(),
    totalPrice: (json['totalPrice'] as num).toInt(),
    courtTotal: ((json['courtTotal'] ?? json['totalPrice']) as num).toInt(),
    serviceTotal: (json['serviceTotal'] as num?)?.toInt() ?? 0,
    services:
        (json['services'] as List? ?? const [])
            .cast<Map<String, dynamic>>()
            .map(BookedAddon.fromJson)
            .toList(),
  );
}

class BookingReceipt {
  const BookingReceipt({required this.id, required this.totalPrice});

  final int id;
  final int totalPrice;
}
