import 'package:app/core/function/resolve_media_url.dart';
import 'package:app/data/datasource/model/item_model.dart';

class StoreModel {
  int? id;
  String? name;
  String? logoUrl;
  String? imageUrl;
  String? deliveryFee;
  String? minOrder;
  double? latitude;
  double? longitude;
  double freeDeliveryDistanceKm = 0;
  double extraFeePerKm = 0;
  int? categoryId;
  String? categoryName;
  double? rating;
  int? productsCount;

  // products قديمة/موجودة حسب الـ API
  List<Products>? products;

  // ✅ Inner categories (الموجودة في رد store/$storeId)
  List<InnerCategory>? innerCategories;

  StoreModel({
    this.id,
    this.name,
    this.logoUrl,
    this.imageUrl,
    this.deliveryFee,
    this.minOrder,
    this.latitude,
    this.longitude,
    this.freeDeliveryDistanceKm = 0,
    this.extraFeePerKm = 0,
    this.categoryId,
    this.categoryName,
    this.rating,
    this.productsCount,
    this.products,
    this.innerCategories,
  });

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  StoreModel.fromJson(Map<String, dynamic> json) {
    id = _toInt(json['id']);
    name = json['name']?.toString();
    logoUrl = resolveMediaUrl(json['logo_url']?.toString());
    imageUrl = resolveMediaUrl(json['image_url']?.toString());
    deliveryFee = json['delivery_fee']?.toString();
    minOrder = json['min_order']?.toString();
    latitude = _toDouble(json['latitude']);
    longitude = _toDouble(json['longitude']);
    freeDeliveryDistanceKm = _toDouble(json['free_delivery_distance_km']) ?? 0;
    extraFeePerKm = _toDouble(json['extra_fee_per_km']) ?? 0;
    categoryId = _toInt(json['category_id']);
    categoryName = json['category_name']?.toString();
    rating = _toDouble(json['rating']);
    productsCount = _toInt(json['products_count']);

    final p = json['products'];
    if (p is List) {
      products = p
          .map((e) => e is Map<String, dynamic> ? Products.fromJson(e) : null)
          .whereType<Products>()
          .toList();
    }

    // ✅ inner_categories
    final innerCats = json['inner_categories'];
    if (innerCats is List) {
      innerCategories = innerCats
          .map(
            (e) => e is Map<String, dynamic> ? InnerCategory.fromJson(e) : null,
          )
          .whereType<InnerCategory>()
          .toList();
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['name'] = name;
    data['logo_url'] = logoUrl;
    data['image_url'] = imageUrl;
    data['delivery_fee'] = deliveryFee;
    data['min_order'] = minOrder;
    data['category_id'] = categoryId;
    data['category_name'] = categoryName;
    data['rating'] = rating;
    data['products_count'] = productsCount;
    if (products != null) {
      data['products'] = products!.map((v) => v.toJson()).toList();
    }
    return data;
  }
}
