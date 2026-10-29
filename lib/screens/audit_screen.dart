import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/inventory_service.dart';

class AuditScreen extends StatefulWidget {
  const AuditScreen({super.key});

  @override
  State<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<AuditScreen> {
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    final logs = await context.read<InventoryService>().fetchAuditLogs();
    if (mounted) {
      setState(() {
        _logs = logs;
        _loading = false;
      });
    }
  }

  Color _getBadgeColor(String changeType) {
    switch (changeType) {
      case 'RESTOCK':
        return const Color(0xFF10B981);
      case 'PRICE_UPDATE':
        return const Color(0xFFF59E0B);
      case 'PRODUCT_CREATED':
        return const Color(0xFF6366F1);
      case 'EXPENSE_LOGGED':
        return const Color(0xFFEC4899);
      case 'SALE':
      case 'CSV_SALE':
        return const Color(0xFF3B82F6);
      default:
        return const Color(0xFF64748B);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      appBar: AppBar(
        title: const Text("SYSTEM AUDIT // IMMUTABLE LEDGER", style: TextStyle(fontSize: 14, letterSpacing: 1.5, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: () {
              setState(() => _loading = true);
              _loadLogs();
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1), strokeWidth: 2))
          : _logs.isEmpty
              ? const Center(child: Text("Zero ledger entries registered.", style: TextStyle(color: Color(0xFF64748B))))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  itemCount: _logs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final item = _logs[i];
                    final changeType = item['change_type'] ?? 'EVENT';
                    final badgeColor = _getBadgeColor(changeType);

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827).withOpacity(0.8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withOpacity(0.06)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: badgeColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.security, size: 16, color: badgeColor),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['details'] ?? '',
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.white),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "${item['performed_by']}   •   ${item['created_at']}",
                                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 11, fontFamily: 'monospace'),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: badgeColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: badgeColor.withOpacity(0.3)),
                            ),
                            child: Text(
                              changeType,
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: badgeColor, letterSpacing: 1),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}