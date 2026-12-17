import 'package:nerofy/domain/server_order.dart';

Map<String, dynamic> paymentJson({String channel = 'bca_va', String status = 'pending', int amount = 23000}) => {
      'channel': channel,
      'provider': 'mock',
      'status': status,
      'amount': amount,
      'fee': 1000,
      'va_number': '881234567890',
      'bank': 'BCA',
      'qr_string': null,
      'deeplink': null,
      'pay_url': null,
      'expires_at': '2030-01-01T00:00:00+00:00',
      'paid_at': null,
    };

Map<String, dynamic> orderJson({String id = 'NRF-01TEST', String status = 'pending', int price = 22000, int fee = 0, Map<String, dynamic>? payment}) => {
      'id': id,
      'status': status,
      'game': {'slug': 'mobilelegends', 'name': 'Mobile Legends'},
      'product': {'sku': 'mobilelegends:86-diamonds', 'name': '86 Diamonds'},
      'target': {'user_id': '123456789', 'server_id': '1234', 'nickname': null},
      'price': price,
      'admin_fee': fee,
      'total': price + fee,
      'currency': 'IDR',
      'channel': payment == null ? null : payment['channel'],
      'expires_at': '2030-01-01T00:00:00+00:00',
      'paid_at': null,
      'completed_at': null,
      'created_at': '2029-12-31T23:00:00+00:00',
      'failure_reason': null,
      'sandbox': true,
      'payment': payment,
    };

ServerOrder orderOf(String status, {String id = 'NRF-01TEST'}) => ServerOrder.fromJson(orderJson(id: id, status: status));
