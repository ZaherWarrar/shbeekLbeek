import 'package:app/controller/address/address_controller.dart';
import 'package:app/controller/cart/cart_controller.dart';
import 'package:app/core/constant/payment_method.dart';
import 'package:get/get.dart';

Map<String, dynamic> buildOrderPayload({
  required CartController cart,
  String? notes,
}) {
  final items = cart.cartItems
      .where((item) => item['productId'] != null)
      .map(
        (item) => {
          'product': {'id': item['productId'] as int},
          'quantity': item['quantity'] as int,
          'variation_name': item['variationName']?.toString(),
          'notes': item['itemNotes']?.toString(),
        },
      )
      .toList();

  final addressController = Get.find<AddressController>();
  final checkoutAddress = cart.checkoutAddress;

  final latitude = checkoutAddress?.lat ?? addressController.selectedLat.value;
  final longitude = checkoutAddress?.lng ?? addressController.selectedLng.value;

  final payload = <String, dynamic>{
    'cart': {'items': items},
    'latitude': latitude,
    'longitude': longitude,
    'payment_method': PaymentMethod.fromUseWallet(cart.useWallet),
  };

  if (notes != null && notes.trim().isNotEmpty) {
    payload['notes'] = notes.trim();
  }

  final discountCode = cart.discountCode?.trim();
  if (discountCode != null && discountCode.isNotEmpty) {
    payload['apply_coupon'] = discountCode;
  }

  payload['store_distances'] = _storeDistances(cart);
  return payload;
}

List<Map<String, dynamic>> _storeDistances(CartController cart) {
  final seen = <int>{};
  final distances = <Map<String, dynamic>>[];
  for (final item in cart.cartItems) {
    final shopId = item['shopId'];
    final id = shopId is int ? shopId : int.tryParse('$shopId');
    if (id == null || id <= 0 || !seen.add(id)) continue;
    final raw = item['distanceKm'];
    final km = raw is num ? raw.toDouble() : double.tryParse('$raw') ?? 0;
    distances.add({
      'store_id': id,
      'distance_km': double.parse(km.toStringAsFixed(2)),
    });
  }
  return distances;
}
