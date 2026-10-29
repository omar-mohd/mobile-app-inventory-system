import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

import '../models/product.dart';

enum UserRole { manager, staff }

class InventoryService extends ChangeNotifier {
  final String _baseUrl = "http://127.0.0.1:8000";

  List<Product> _products = [];
  List<Product> get products => _products;

  Map<String, dynamic>? _analyticsData;
  Map<String, dynamic>? get analyticsData => _analyticsData;

  String? productsError;
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  UserRole get currentRole {
    final email = FirebaseAuth.instance.currentUser?.email ?? "";
    return email.toLowerCase().contains("manager")
        ? UserRole.manager
        : UserRole.staff;
  }

  Future<String?> _getAuthToken() async {
    final user = FirebaseAuth.instance.currentUser;
    return await user?.getIdToken();
  }

  // ----------------- PRODUCTS & SALES -----------------

  Future<void> fetchProducts() async {
    productsError = null;
    _isLoading = true;
    notifyListeners();

    try {
      final token = await _getAuthToken();
      if (token == null) {
        productsError = 'Please sign in again.';
        return;
      }

      final response = await http.get(
        Uri.parse("$_baseUrl/api/products"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> jsonList = json.decode(response.body);
        _products = jsonList.map((item) => Product.fromJson(item)).toList();
      } else {
        productsError =
            'Inventory request failed (HTTP ${response.statusCode}). Check the backend and sign in again.';
      }
    } catch (e) {
      productsError =
          'Cannot reach the inventory server. Start the backend and retry.';
      debugPrint("Network fetch error: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String> recordSale({
    required String sku,
    required int quantity,
  }) async {
    try {
      final token = await _getAuthToken();
      final response = await http.post(
        Uri.parse("$_baseUrl/api/sales"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: json.encode({"sku": sku, "quantity": quantity}),
      );

      if (response.statusCode == 201) {
        await fetchProducts();
        if (currentRole == UserRole.manager) {
          await fetchAnalytics();
        }
        return "SUCCESS";
      } else if (response.statusCode == 409) {
        final body = json.decode(response.body);
        return body["detail"] ?? "Insufficient stock.";
      } else {
        return "Error: ${response.statusCode}";
      }
    } catch (e) {
      return "Network error: $e";
    }
  }

  Future<String> restockProduct({
    required String sku,
    required int quantityAdded,
    String reason = "Supplier Shipment",
  }) async {
    try {
      final token = await _getAuthToken();
      final response = await http.post(
        Uri.parse("$_baseUrl/api/products/restock"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: json.encode({
          "sku": sku,
          "quantity_added": quantityAdded,
          "reason": reason,
        }),
      );

      if (response.statusCode == 200) {
        await fetchProducts();
        if (currentRole == UserRole.manager) {
          await fetchAnalytics();
        }
        return "SUCCESS";
      } else {
        final error = json.decode(response.body);
        return error["detail"] ?? "Restock failed (${response.statusCode})";
      }
    } catch (e) {
      return "Network error: $e";
    }
  }

  Future<String> addProduct({
    required String sku,
    required String name,
    required double costPrice,
    required double sellingPrice,
    required int initialStock,
    required double vatPercent,
  }) async {
    try {
      final token = await _getAuthToken();
      final res = await http.post(
        Uri.parse("$_baseUrl/api/products"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: json.encode({
          "sku": sku,
          "name": name,
          "cost_price": costPrice,
          "selling_price": sellingPrice,
          "initial_stock": initialStock,
          "vat_percent": vatPercent,
        }),
      );

      if (res.statusCode == 201) {
        await fetchProducts();
        return "SUCCESS";
      }
      final body = json.decode(res.body);
      final detail = body["detail"];
      if (detail is List) {
        return detail
            .map((item) => '${item["loc"].last}: ${item["msg"]}')
            .join('\n');
      }
      return detail?.toString() ?? "Failed to add product";
    } catch (e) {
      return "Error: $e";
    }
  }

  Future<String> updateProductPricing({
    required String sku,
    double? costPrice,
    double? sellingPrice,
    double? vatPercent,
  }) async {
    try {
      final token = await _getAuthToken();
      final res = await http.patch(
        Uri.parse("$_baseUrl/api/products/$sku"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: json.encode({
          if (costPrice != null) "cost_price": costPrice,
          if (sellingPrice != null) "selling_price": sellingPrice,
          if (vatPercent != null) "vat_percent": vatPercent,
        }),
      );

      if (res.statusCode == 200) {
        await fetchProducts();
        return "SUCCESS";
      }
      final body = json.decode(res.body);
      return body["detail"] ?? "Failed to update product";
    } catch (e) {
      return "Error: $e";
    }
  }

  // ----------------- ANALYTICS & EXPENSES -----------------

  Future<void> fetchAnalytics() async {
    if (currentRole != UserRole.manager) return;

    try {
      final token = await _getAuthToken();
      final response = await http.get(
        Uri.parse("$_baseUrl/api/analytics"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        _analyticsData = json.decode(response.body);
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Failed to fetch analytics: $e");
    }
  }

  Future<String> logExpense({
    required String category,
    required String description,
    required double amount,
  }) async {
    try {
      final token = await _getAuthToken();
      final res = await http.post(
        Uri.parse("$_baseUrl/api/expenses"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: json.encode({
          "category": category,
          "description": description,
          "amount": amount,
        }),
      );

      if (res.statusCode == 201) return "SUCCESS";
      final body = json.decode(res.body);
      return body["detail"] ?? "Failed to log expense";
    } catch (e) {
      return "Error: $e";
    }
  }

  // ----------------- CSV IMPORT & AUDIT LOGS -----------------

  Future<Map<String, dynamic>> uploadSalesCsv(
    List<int> fileBytes,
    String fileName,
  ) async {
    try {
      final token = await _getAuthToken();
      final uri = Uri.parse("$_baseUrl/api/sales/upload-csv");
      final request = http.MultipartRequest("POST", uri);

      if (token != null) request.headers["Authorization"] = "Bearer $token";
      request.files.add(
        http.MultipartFile.fromBytes("file", fileBytes, filename: fileName),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        await fetchProducts();
        if (currentRole == UserRole.manager) {
          await fetchAnalytics();
        }
        return json.decode(response.body);
      } else {
        final error = json.decode(response.body);
        return {"error": error["detail"] ?? "Upload failed"};
      }
    } catch (e) {
      return {"error": "Network error during upload: $e"};
    }
  }

  Future<List<Map<String, dynamic>>> fetchAuditLogs() async {
    try {
      final token = await _getAuthToken();
      final res = await http.get(
        Uri.parse("$_baseUrl/api/logs"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (res.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(res.body));
      } else {
        debugPrint("Logs fetch error: ${res.statusCode}");
      }
    } catch (e) {
      debugPrint("Failed to load logs: $e");
    }
    return [];
  }
}
