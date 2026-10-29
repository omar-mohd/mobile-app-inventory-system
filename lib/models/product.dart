class Product {
  final int id;
  final String sku;
  final String name;
  final double? costPrice;
  final double sellingPrice;
  final int currentStock;
  final int reorderThreshold;
  final String? daysRemaining;
  final double vatPercent;

  Product({
    required this.id,
    required this.sku,
    required this.name,
    this.costPrice,
    required this.sellingPrice,
    required this.currentStock,
    required this.reorderThreshold,
    this.daysRemaining,
    this.vatPercent = 0.0,
  });

  bool get isLowStock => currentStock <= reorderThreshold;
  double? get unitProfit => costPrice != null ? sellingPrice - costPrice! : null;

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'],
      sku: json['sku'],
      name: json['name'],
      costPrice: json['cost_price'] != null ? (json['cost_price'] as num).toDouble() : null,
      sellingPrice: (json['selling_price'] as num).toDouble(),
      currentStock: json['current_stock'],
      reorderThreshold: json['reorder_threshold'] ?? 5,
      daysRemaining: json['days_remaining'],
      vatPercent: json['vat_percent'] != null ? (json['vat_percent'] as num).toDouble() : 0.0,
    );
  }
}