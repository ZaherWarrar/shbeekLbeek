import 'package:app/core/function/delivery_distance_fee.dart';
import 'package:app/data/datasource/remot/routing_data.dart';

double? parseDeliveryFee(dynamic raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toDouble();
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  final cleaned = s.replaceAll(RegExp(r'[^0-9.]'), '');
  return double.tryParse(cleaned);
}

/// يجمع أجرة التوصيل لكل متجر مرة واحدة فقط.
/// إذا كان المتجر أجرته 0 → 0، ولا توجد قيمة افتراضية.
double deriveDeliveryFeeFromCart(List<Map<String, dynamic>> cartItems) {
  final feeByShop = <dynamic, double>{};

  for (final item in cartItems) {
    final shopId = item['shopId'];
    if (shopId == null) continue;
    if (feeByShop.containsKey(shopId)) continue;

    final raw = item['deliveryFee'] ?? item['shopDeliveryFee'];
    final parsed = parseDeliveryFee(raw);
    feeByShop[shopId] = parsed ?? 0.0;
  }

  return feeByShop.values.fold(0.0, (sum, fee) => sum + fee);
}

/// مسافة القيادة على الطرق لكل متجر، ثم الأجرة حسبها.
Future<void> applyDistanceFees(
  List<Map<String, dynamic>> cartItems, {
  required double? customerLat,
  required double? customerLng,
  RoutingData? routing,
}) async {
  final roadKm = await _roadKilometers(
    cartItems,
    customerLat: customerLat,
    customerLng: customerLng,
    routing: routing ?? RoutingData(),
  );
  for (final item in cartItems) {
    final base =
        parseDeliveryFee(item['baseDeliveryFee'] ?? item['deliveryFee']) ?? 0;
    item['baseDeliveryFee'] ??= base;
    final quote = quoteDeliveryFee(
      baseFee: base,
      freeDistanceKm: readDouble(item['freeDeliveryDistanceKm']) ?? 0,
      extraFeePerKm: readDouble(item['extraFeePerKm']) ?? 0,
      roadDistanceKm: roadKm['${item['shopId']}'],
    );
    item['deliveryFee'] = quote.fee;
    item['distanceKm'] = quote.distanceKm;
  }
}

Future<Map<String, double?>> _roadKilometers(
  List<Map<String, dynamic>> cartItems, {
  required double? customerLat,
  required double? customerLng,
  required RoutingData routing,
}) async {
  final result = <String, double?>{};
  final jobs = <Future<void>>[];
  for (final item in cartItems) {
    final key = '${item['shopId']}';
    if (result.containsKey(key)) continue;
    result[key] = null;
    final storeLat = readDouble(item['storeLat']);
    final storeLng = readDouble(item['storeLng']);
    if (!_isPoint(storeLat, storeLng) || !_isPoint(customerLat, customerLng)) {
      continue;
    }
    jobs.add(() async {
      final route = await routing.getRoute(
        fromLat: customerLat!,
        fromLng: customerLng!,
        toLat: storeLat!,
        toLng: storeLng!,
      );
      if (route == null) return;
      result[key] = double.parse(route.distanceKm.toStringAsFixed(2));
    }());
  }
  await Future.wait(jobs);
  return result;
}

bool _isPoint(double? lat, double? lng) {
  if (lat == null || lng == null) return false;
  if (lat == 0 && lng == 0) return false;
  return lat.abs() <= 90 && lng.abs() <= 180;
}

double calculateSubtotal(List<Map<String, dynamic>> cartItems) {
  double total = 0.0;
  for (final item in cartItems) {
    final subtotalValue = item['subtotal'];
    if (subtotalValue is int) {
      total += subtotalValue.toDouble();
    } else if (subtotalValue is double) {
      total += subtotalValue;
    }
  }
  return total;
}

double calculateDiscount({
  required double subtotal,
  required String? discountCode,
  required double discountPercentage,
  required double discountAmount,
}) {
  if (discountCode == null || discountCode.isEmpty) return 0.0;
  if (discountPercentage > 0) {
    return subtotal * (discountPercentage / 100);
  }
  return discountAmount;
}

int parseItemQuantity(Map<String, dynamic> item) {
  final q = item['quantity'];
  if (q is int) return q;
  if (q is double) return q.toInt();
  return int.tryParse(q?.toString() ?? '') ?? 0;
}

int totalItemCount(List<Map<String, dynamic>> cartItems) {
  return cartItems.fold(0, (sum, item) => sum + parseItemQuantity(item));
}
