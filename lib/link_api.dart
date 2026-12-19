class ApiLinks {
  // Base URL
  // static const String baseUrl = 'https://shbeeklbeek.com/new/index.php/api';
  // static const String baseUrl =
  //     'https://shbeeklbeek.com/shbeeklbeek_back/public/api';
  static const String baseUrl = 'https://shbeeklbeek.com/api';
  // Authentication Endpoints
  static const String login = '$baseUrl/login';
  static const String createAccount = '$baseUrl/register';
  static const String verifyCode = '$baseUrl/verify';
  static const String userProfile = '$baseUrl/user/profile';
  static const String userAccount = '$baseUrl/user/account';
  // home page Endpoints
  static const String cities = '$baseUrl/cities';
  static const String home = '$baseUrl/home/';
  // Order Endpoints
  static const String createOrder = '$baseUrl/order';
  static const String confirmOrder = '$baseUrl/order/confirm';
  static const String cancelOrder = '$baseUrl/order/cancel';
  static const String coupons = '$baseUrl/coupons/available';
  static const String couponCheck = '$baseUrl/coupons/check/';
  static const String myOrders = '$baseUrl/my_order';
  static const String addFavorite = '$baseUrl/favorites';
  static const String store = '$baseUrl/store';
  static const String productDetails = '$baseUrl/products';
  static const String productRecommended = '$baseUrl/products/recomended';
  static const String productReviews = '$baseUrl/product-reviews';
  static const String storeReviews = '$baseUrl/reviews';
  static const String userBalance = '$baseUrl/user/balance';
  static const String notifications = '$baseUrl/notifications';
<<<<<<< HEAD
  static const String fcmToken = '$baseUrl/user/fcm-token';
=======
  static const String userFcmToken = '$baseUrl/user/fcm-token';
  static const String deviceTokens = '$baseUrl/device-tokens';
>>>>>>> 75ffa7f7cdaaf16713688173c2043e814eb7bb48
  static const String externalOrders = '$baseUrl/external-orders';
  static const String settings = '$baseUrl/settings';
}
