import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/inventory_service.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<InventoryService>().fetchAnalytics();
    });
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<InventoryService>();
    final data = service.analyticsData;

    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      appBar: AppBar(
        title: const Text("EXECUTIVE METRICS // FINANCIAL COCKPIT", style: TextStyle(fontSize: 14, letterSpacing: 1.5, fontWeight: FontWeight.bold)),
      ),
      body: data == null
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1), strokeWidth: 2))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: _buildMetricCard("GROSS REVENUE", "\$${data['total_revenue'] ?? '0.00'}", const Color(0xFF60A5FA), Icons.payments_outlined)),
                      const SizedBox(width: 14),
                      Expanded(child: _buildMetricCard("GROSS PROFIT", "\$${data['total_gross_profit'] ?? '0.00'}", const Color(0xFF34D399), Icons.trending_up)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: _buildMetricCard("OPERATING EXPENSES", "\$${data['total_expenses'] ?? '0.00'}", const Color(0xFFF43F5E), Icons.account_balance_wallet_outlined)),
                      const SizedBox(width: 14),
                      Expanded(child: _buildMetricCard("NET PROFIT", "\$${data['net_profit'] ?? '0.00'}", const Color(0xFF818CF8), Icons.diamond_outlined, isHighlighted: true)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: _buildMetricCard("UNITS TRANSACTED", "${data['total_units_sold'] ?? 0}", const Color(0xFFFBBF24), Icons.inventory_2_outlined)),
                      const SizedBox(width: 14),
                      Expanded(child: _buildMetricCard("GROSS MARGIN", "${data['margin_percentage'] ?? 0.0}%", const Color(0xFFA78BFA), Icons.pie_chart_outline)),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _buildSectionCard("HIGHEST VELOCITY (VOLUME)", data['top_by_volume'] ?? []),
                  const SizedBox(height: 20),
                  _buildSectionCard("HIGHEST YIELD (PROFIT)", data['top_by_profit'] ?? [], isProfit: true),
                ],
              ),
            ),
    );
  }

  Widget _buildMetricCard(String title, String value, Color color, IconData icon, {bool isHighlighted = false}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isHighlighted ? const Color(0xFF1E1B4B).withOpacity(0.6) : const Color(0xFF111827).withOpacity(0.8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isHighlighted ? const Color(0xFF6366F1).withOpacity(0.5) : Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: Color(0xFF94A3B8))),
              Icon(icon, size: 16, color: color),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white, fontFamily: 'monospace', letterSpacing: 1),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(String title, List<dynamic> items, {bool isProfit = false}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF111827).withOpacity(0.8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Color(0xFF818CF8))),
          const SizedBox(height: 16),
          if (items.isEmpty)
            const Text("No transactions recorded.", style: TextStyle(color: Color(0xFF64748B), fontSize: 13))
          else
            ...items.map((item) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(item['name'] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                    Text(
                      isProfit ? "+\$${item['profit']}" : "${item['units_sold']} units",
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                        color: isProfit ? const Color(0xFF34D399) : const Color(0xFF60A5FA),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
        ],
      ),
    );
  }
}