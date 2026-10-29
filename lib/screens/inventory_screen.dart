import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'dart:html' as html;

import 'package:firebase_auth/firebase_auth.dart';

import '../services/inventory_service.dart';
import '../models/product.dart';
import 'analytics_screen.dart';
import 'audit_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<InventoryService>().fetchProducts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<InventoryService>();
    final isManager = service.currentRole == UserRole.manager;

    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      appBar: AppBar(
        titleSpacing: 24,
        title: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: isManager
                    ? const Color(0xFF6366F1)
                    : const Color(0xFF10B981),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color:
                        (isManager
                                ? const Color(0xFF6366F1)
                                : const Color(0xFF10B981))
                            .withOpacity(0.6),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              isManager
                  ? "AURA CORE // EXECUTIVE TERMINAL"
                  : "AURA CORE // CASHIER CONSOLE",
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.8,
              ),
            ),
          ],
        ),
        actions: [
          if (isManager) ...[
            _buildHeaderIconButton(
              icon: Icons.add,
              tooltip: "Register Asset",
              onTap: () => _showAddProductDialog(context),
            ),
            _buildHeaderIconButton(
              icon: Icons.receipt_long_outlined,
              tooltip: "Log Overhead Expense",
              onTap: () => _showExpenseDialog(context),
            ),
            _buildHeaderIconButton(
              icon: Icons.token_outlined,
              tooltip: "Audit Ledger",
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AuditScreen()),
              ),
            ),
            _buildHeaderIconButton(
              icon: Icons.upload_file_outlined,
              tooltip: "Batch CSV Import",
              onTap: () => _pickAndUploadCsv(context),
            ),
            _buildHeaderIconButton(
              icon: Icons.query_stats_outlined,
              tooltip: "Financial Metrics",
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
              ),
            ),
          ],
          _buildHeaderIconButton(
            icon: Icons.power_settings_new,
            tooltip: "Terminate Session",
            color: const Color(0xFFF43F5E),
            onTap: () => FirebaseAuth.instance.signOut(),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: service.isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF6366F1),
                strokeWidth: 2,
              ),
            )
          : service.productsError != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(service.productsError!, textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () => service.fetchProducts(),
                    child: const Text('RETRY'),
                  ),
                ],
              ),
            )
          : service.products.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.inbox,
                    size: 48,
                    color: Colors.white.withOpacity(0.2),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "No active assets identified in vault.",
                    style: TextStyle(color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              itemCount: service.products.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final product = service.products[index];
                return _buildLuxuryProductCard(context, product, isManager);
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF4F46E5),
        elevation: 6,
        onPressed: () => _showSaleDialog(context),
        icon: const Icon(Icons.flash_on, color: Colors.white, size: 20),
        label: const Text(
          "EXECUTE TRANSACTION",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color? color,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: IconButton(
        icon: Icon(icon, size: 18, color: color ?? const Color(0xFFCBD5E1)),
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }

  Widget _buildLuxuryProductCard(
    BuildContext context,
    Product product,
    bool isManager,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF111827).withOpacity(0.8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: product.isLowStock
              ? const Color(0xFFF43F5E).withOpacity(0.3)
              : Colors.white.withOpacity(0.06),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.08),
                        ),
                      ),
                      child: Text(
                        product.sku,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    if (isManager)
                      IconButton(
                        icon: const Icon(
                          Icons.tune,
                          size: 16,
                          color: Color(0xFF818CF8),
                        ),
                        tooltip: "Adjust Parameters",
                        padding: const EdgeInsets.only(left: 8),
                        constraints: const BoxConstraints(),
                        onPressed: () => _showEditPriceDialog(context, product),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  "PRICE: \$${product.sellingPrice.toStringAsFixed(2)}${product.vatPercent > 0 ? '  •  VAT: ${product.vatPercent}%' : ''}",
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (isManager) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "COST: \$${product.costPrice?.toStringAsFixed(2) ?? 'N/A'}   |   MARGIN: +\$${product.unitProfit?.toStringAsFixed(2) ?? 'N/A'}   |   RUNOUT: ${product.daysRemaining ?? 'N/A'}",
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF818CF8),
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color:
                      (product.isLowStock
                              ? const Color(0xFFF43F5E)
                              : const Color(0xFF10B981))
                          .withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color:
                        (product.isLowStock
                                ? const Color(0xFFF43F5E)
                                : const Color(0xFF10B981))
                            .withOpacity(0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      product.isLowStock
                          ? Icons.warning_amber
                          : Icons.check_circle_outline,
                      size: 14,
                      color: product.isLowStock
                          ? const Color(0xFFF43F5E)
                          : const Color(0xFF10B981),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      "${product.currentStock} UNITS",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: product.isLowStock
                            ? const Color(0xFFFDA4AF)
                            : const Color(0xFF6EE7B7),
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
              if (isManager) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.04),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: Colors.white.withOpacity(0.08)),
                    ),
                  ),
                  icon: const Icon(
                    Icons.add_shopping_cart,
                    size: 14,
                    color: Colors.white,
                  ),
                  label: const Text(
                    "RESTOCK",
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      letterSpacing: 1.1,
                    ),
                  ),
                  onPressed: () => _showRestockDialog(context, product),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _showEditPriceDialog(BuildContext context, Product product) {
    final service = context.read<InventoryService>();
    final costCtrl = TextEditingController(
      text: product.costPrice?.toString() ?? "",
    );
    final sellCtrl = TextEditingController(
      text: product.sellingPrice.toString(),
    );
    final vatCtrl = TextEditingController(text: product.vatPercent.toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF111827),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        title: Text(
          "PARAMETER TUNING // ${product.name}",
          style: const TextStyle(
            fontSize: 14,
            letterSpacing: 1.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildDialogInput(costCtrl, "COST PRICE (\$)"),
            const SizedBox(height: 12),
            _buildDialogInput(sellCtrl, "SELLING PRICE (\$)"),
            const SizedBox(height: 12),
            _buildDialogInput(vatCtrl, "VAT RATE (%)"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              "DISMISS",
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
            ),
            onPressed: () async {
              final cost = double.tryParse(costCtrl.text.trim());
              final sell = double.tryParse(sellCtrl.text.trim());
              final vat = double.tryParse(vatCtrl.text.trim());

              final status = await service.updateProductPricing(
                sku: product.sku,
                costPrice: cost,
                sellingPrice: sell,
                vatPercent: vat,
              );
              if (!context.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(status)));
            },
            child: const Text("COMMIT"),
          ),
        ],
      ),
    );
  }

  void _showAddProductDialog(BuildContext context) {
    final service = context.read<InventoryService>();
    final skuCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final sellCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: "0");
    final vatCtrl = TextEditingController(text: "0");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF111827),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        title: const Text(
          "REGISTER NEW ASSET",
          style: TextStyle(
            fontSize: 14,
            letterSpacing: 1.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDialogInput(skuCtrl, "SKU IDENTIFIER"),
              const SizedBox(height: 12),
              _buildDialogInput(nameCtrl, "ASSET LABEL"),
              const SizedBox(height: 12),
              _buildDialogInput(costCtrl, "UNIT ACQUISITION COST (\$)"),
              const SizedBox(height: 12),
              _buildDialogInput(sellCtrl, "UNIT SELLING VALUE (\$)"),
              const SizedBox(height: 12),
              _buildDialogInput(stockCtrl, "INITIAL VAULT QUANTITY"),
              const SizedBox(height: 12),
              _buildDialogInput(vatCtrl, "APPLICABLE TAX (%)"),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              "DISMISS",
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final cost = double.tryParse(costCtrl.text.trim());
              final sell = double.tryParse(sellCtrl.text.trim());
              final stock = int.tryParse(stockCtrl.text.trim());
              final vat = double.tryParse(vatCtrl.text.trim());
              if (skuCtrl.text.trim().isEmpty ||
                  nameCtrl.text.trim().isEmpty ||
                  cost == null ||
                  !cost.isFinite ||
                  cost <= 0 ||
                  sell == null ||
                  !sell.isFinite ||
                  sell <= 0 ||
                  stock == null ||
                  stock < 0 ||
                  vat == null ||
                  !vat.isFinite ||
                  vat < 0) {
                await showDialog<void>(
                  context: ctx,
                  builder: (e) => AlertDialog(
                    title: const Text('Check product details'),
                    content: const Text(
                      'Enter SKU and label, prices greater than zero, a whole stock quantity of zero or more, and a tax rate of zero or more.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(e),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
                return;
              }
              final status = await service.addProduct(
                sku: skuCtrl.text.trim(),
                name: nameCtrl.text.trim(),
                costPrice: cost,
                sellingPrice: sell,
                initialStock: stock,
                vatPercent: vat,
              );
              if (!context.mounted || !ctx.mounted) return;
              if (status != 'SUCCESS') {
                await showDialog<void>(
                  context: ctx,
                  builder: (e) => AlertDialog(
                    title: const Text('Registration failed'),
                    content: Text(status),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(e),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
                return;
              }
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(status)));
            },
            child: const Text("REGISTER"),
          ),
        ],
      ),
    );
  }

  void _showExpenseDialog(BuildContext context) {
    final service = context.read<InventoryService>();
    String category = "Rent";
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF111827),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.white.withOpacity(0.1)),
          ),
          title: const Text(
            "LOG OVERHEAD CHARGE",
            style: TextStyle(
              fontSize: 14,
              letterSpacing: 1.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: category,
                dropdownColor: const Color(0xFF1E293B),
                decoration: _dialogInputDecoration("CATEGORY"),
                items:
                    [
                          "Rent",
                          "Payroll",
                          "Utilities (Water/Electric)",
                          "Maintenance",
                          "Supplies",
                        ]
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(
                              c,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        )
                        .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => category = v);
                },
              ),
              const SizedBox(height: 12),
              _buildDialogInput(descCtrl, "DESCRIPTION"),
              const SizedBox(height: 12),
              _buildDialogInput(amountCtrl, "TOTAL AMOUNT (\$)"),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                "DISMISS",
                style: TextStyle(color: Color(0xFF94A3B8)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
              ),
              onPressed: () async {
                final amt = double.tryParse(amountCtrl.text.trim());
                if (amt == null) return;
                final status = await service.logExpense(
                  category: category,
                  description: descCtrl.text.trim(),
                  amount: amt,
                );
                if (!context.mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(status)));
              },
              child: const Text("RECORD"),
            ),
          ],
        ),
      ),
    );
  }

  void _showRestockDialog(BuildContext context, Product product) {
    final service = context.read<InventoryService>();
    final qtyController = TextEditingController(text: "10");
    final reasonController = TextEditingController(text: "Supplier Delivery");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF111827),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        title: Text(
          "STOCK INFLOW // ${product.name}",
          style: const TextStyle(
            fontSize: 14,
            letterSpacing: 1.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildDialogInput(qtyController, "INCOMING QUANTITY"),
            const SizedBox(height: 12),
            _buildDialogInput(reasonController, "SOURCE / PO NUMBER"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              "DISMISS",
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
            ),
            onPressed: () async {
              final int? addCount = int.tryParse(qtyController.text.trim());
              if (addCount == null || addCount <= 0) return;

              final status = await service.restockProduct(
                sku: product.sku,
                quantityAdded: addCount,
                reason: reasonController.text.trim(),
              );
              if (!context.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(status)));
            },
            child: const Text("INGEST"),
          ),
        ],
      ),
    );
  }

  void _showSaleDialog(BuildContext context) {
    final service = context.read<InventoryService>();
    if (service.products.isEmpty) return;

    Product selectedProduct = service.products.first;
    int quantity = 1;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF111827),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Colors.white.withOpacity(0.1)),
              ),
              title: const Text(
                "INSTANT TRANSACTION",
                style: TextStyle(
                  fontSize: 14,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<Product>(
                    value: selectedProduct,
                    dropdownColor: const Color(0xFF1E293B),
                    decoration: _dialogInputDecoration("SELECT ASSET"),
                    items: service.products.map((p) {
                      return DropdownMenuItem(
                        value: p,
                        child: Text(
                          "${p.name} (${p.currentStock} left)",
                          style: const TextStyle(color: Colors.white),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null)
                        setModalState(() => selectedProduct = val);
                    },
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "QUANTITY",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove, color: Colors.white),
                            onPressed: quantity > 1
                                ? () => setModalState(() => quantity--)
                                : null,
                          ),
                          Text(
                            "$quantity",
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              fontFamily: 'monospace',
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add, color: Colors.white),
                            onPressed: () => setModalState(() => quantity++),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    "DISMISS",
                    style: TextStyle(color: Color(0xFF94A3B8)),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                  ),
                  onPressed: () async {
                    final status = await service.recordSale(
                      sku: selectedProduct.sku,
                      quantity: quantity,
                    );
                    if (!context.mounted) return;
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(status)));
                  },
                  child: const Text("TRANSACT"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _pickAndUploadCsv(BuildContext context) {
    final html.FileUploadInputElement uploadInput =
        html.FileUploadInputElement();
    uploadInput.accept = '.csv';
    uploadInput.click();

    uploadInput.onChange.listen((e) {
      final files = uploadInput.files;
      if (files == null || files.isEmpty) return;

      final file = files[0];
      final reader = html.FileReader();
      reader.readAsArrayBuffer(file);

      reader.onLoadEnd.listen((e) async {
        final bytes = reader.result as List<int>;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Processing batch pipeline...")),
        );
        final response = await context.read<InventoryService>().uploadSalesCsv(
          bytes,
          file.name,
        );

        if (!context.mounted) return;
        if (response.containsKey("error")) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response["error"].toString()),
              backgroundColor: const Color(0xFFF43F5E),
            ),
          );
        } else {
          _showImportReportDialog(context, response);
        }
      });
    });
  }

  void _showImportReportDialog(
    BuildContext context,
    Map<String, dynamic> report,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF111827),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        title: const Text(
          "PIPELINE EXECUTION REPORT",
          style: TextStyle(
            fontSize: 14,
            letterSpacing: 1.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Total Records Evaluated: ${report['total_records']}",
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              "Successfully Ingested: ${report['successful_records']}",
              style: const TextStyle(
                color: Color(0xFF10B981),
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Quarantined: ${report['failed_records']}",
              style: const TextStyle(
                color: Color(0xFFF43F5E),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              "CLOSE",
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogInput(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: _dialogInputDecoration(label),
    );
  }

  InputDecoration _dialogInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        color: Color(0xFF64748B),
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.1,
      ),
      filled: true,
      fillColor: const Color(0xFF0F172A),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.06)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF6366F1), width: 1.2),
      ),
    );
  }
}
