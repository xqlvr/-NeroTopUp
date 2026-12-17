DateTime? _dt(Object? v) => v == null ? null : DateTime.tryParse(v as String);

/// Metode bayar untuk satu order, lengkap dengan biaya admin dan total dari server.
class PaymentChannel {
  const PaymentChannel({
    required this.code,
    required this.name,
    required this.type,
    required this.fee,
    required this.total,
    this.bank,
    this.expiryMinutes = 60,
  });

  final String code, name, type;
  final String? bank;
  final int fee, total, expiryMinutes;

  factory PaymentChannel.fromJson(Map<String, dynamic> j) => PaymentChannel(
        code: j['code'] as String,
        name: j['name'] as String,
        type: j['type'] as String,
        bank: j['bank'] as String?,
        fee: (j['fee'] as num).toInt(),
        total: (j['total'] as num).toInt(),
        expiryMinutes: (j['expiry_minutes'] as num?)?.toInt() ?? 60,
      );
}

class PaymentInfo {
  const PaymentInfo({
    required this.channel,
    required this.provider,
    required this.status,
    required this.amount,
    this.vaNumber,
    this.bank,
    this.qrString,
    this.deeplink,
    this.payUrl,
    this.expiresAt,
  });

  final String channel, provider, status;
  final int amount;
  final String? vaNumber, bank, qrString, deeplink, payUrl;
  final DateTime? expiresAt;

  factory PaymentInfo.fromJson(Map<String, dynamic> j) => PaymentInfo(
        channel: j['channel'] as String,
        provider: (j['provider'] ?? '') as String,
        status: j['status'] as String,
        amount: (j['amount'] as num).toInt(),
        vaNumber: j['va_number'] as String?,
        bank: j['bank'] as String?,
        qrString: j['qr_string'] as String?,
        deeplink: j['deeplink'] as String?,
        payUrl: j['pay_url'] as String?,
        expiresAt: _dt(j['expires_at']),
      );
}

/// Pesanan dari server. Semua angka (harga, biaya, total) berasal dari server; app hanya menampilkan.
class ServerOrder {
  const ServerOrder({
    required this.id,
    required this.status,
    required this.gameSlug,
    required this.gameName,
    required this.productSku,
    required this.productName,
    required this.targetUserId,
    required this.price,
    required this.adminFee,
    required this.total,
    this.targetServerId,
    this.nickname,
    this.channel,
    this.sandbox = true,
    this.failureReason,
    this.expiresAt,
    this.paidAt,
    this.createdAt,
    this.payment,
  });

  final String id, status, gameSlug, gameName, productSku, productName, targetUserId;
  final String? targetServerId, nickname, channel, failureReason;
  final int price, adminFee, total;
  final bool sandbox;
  final DateTime? expiresAt, paidAt, createdAt;
  final PaymentInfo? payment;

  /// Status akhir: tidak berubah lagi, polling berhenti.
  bool get isTerminal => const {'success', 'failed', 'expired', 'refunded'}.contains(status);
  bool get isPending => status == 'pending';

  factory ServerOrder.fromJson(Map<String, dynamic> j) {
    final game = j['game'] as Map<String, dynamic>;
    final product = j['product'] as Map<String, dynamic>;
    final target = j['target'] as Map<String, dynamic>;
    return ServerOrder(
      id: j['id'] as String,
      status: j['status'] as String,
      gameSlug: game['slug'] as String,
      gameName: game['name'] as String,
      productSku: product['sku'] as String,
      productName: product['name'] as String,
      targetUserId: target['user_id'] as String,
      targetServerId: target['server_id'] as String?,
      nickname: target['nickname'] as String?,
      price: (j['price'] as num).toInt(),
      adminFee: (j['admin_fee'] as num).toInt(),
      total: (j['total'] as num).toInt(),
      channel: j['channel'] as String?,
      sandbox: j['sandbox'] != false,
      failureReason: j['failure_reason'] as String?,
      expiresAt: _dt(j['expires_at']),
      paidAt: _dt(j['paid_at']),
      createdAt: _dt(j['created_at']),
      payment: j['payment'] == null ? null : PaymentInfo.fromJson(j['payment'] as Map<String, dynamic>),
    );
  }
}
