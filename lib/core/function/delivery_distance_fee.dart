class DeliveryQuote {
  const DeliveryQuote({required this.fee, this.distanceKm});

  final double fee;
  final double? distanceKm;
}

double? readDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

/// أجرة التوصيل = الأساسية + (المسافة فوق الحد المجاني × أجرة الكيلومتر).
DeliveryQuote quoteDeliveryFee({
  required double baseFee,
  required double freeDistanceKm,
  required double extraFeePerKm,
  required double? roadDistanceKm,
}) {
  final distance = roadDistanceKm;
  if (distance == null || extraFeePerKm <= 0) {
    return DeliveryQuote(fee: baseFee, distanceKm: distance);
  }
  final extraKm = distance - freeDistanceKm;
  if (extraKm <= 0) {
    return DeliveryQuote(fee: baseFee, distanceKm: distance);
  }
  final fee = baseFee + extraKm * extraFeePerKm;
  return DeliveryQuote(fee: fee.roundToDouble(), distanceKm: distance);
}
