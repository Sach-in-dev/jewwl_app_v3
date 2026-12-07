import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jewwl_app/services/catalog_store.dart';
import 'package:jewwl_app/services/enquiry_service.dart';
import 'package:jewwl_app/services/mock_data_service.dart';
import 'package:jewwl_app/services/session_service_local.dart';
import 'package:jewwl_app/services/sync_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SyncClient.instance.resetForTest();
  });

  test('seedProducts includes the two Varso website earrings by default', () {
    final seeds = MockDataService.seedProducts();
    expect(seeds.any((p) => p.designCode == '211035' && p.name == 'Earing 211035'), isTrue);
    expect(seeds.any((p) => p.designCode == '211262' && p.name == 'Earring 211262'), isTrue);
  });

  test('SyncClient normalizes ngrok and local URLs', () {
    expect(
      SyncClient.normalizeUrl('demo-varso.ngrok-free.app/'),
      'https://demo-varso.ngrok-free.app',
    );
    expect(
      SyncClient.normalizeUrl('192.168.1.25:8080/'),
      'http://192.168.1.25:8080',
    );
    expect(
      SyncClient.normalizeUrl('https://my-host.ngrok.io///'),
      'https://my-host.ngrok.io',
    );
  });

  test('SyncClient connects with ngrok-skip-browser-warning header and syncs catalog/users/enquiries', () async {
    final serverState = <String, dynamic>{
      'catalogInitialized': true,
      'products': [
        {
          'id': 'remote_1',
          'name': 'Synced Necklace',
          'designCode': 'SYNC-001',
          'description': 'From PC server',
          'categoryId': 'cat_necklaces',
          'categoryName': 'Necklaces',
          'imageUrls': ['https://varsojewels.com/wp-content/uploads/2021/01/211035.jpg'],
          'variations': [],
          'isAvailable': true,
          'isFeatured': true,
          'isNewArrival': true,
          'sortOrder': 0,
          'createdAt': '2026-12-07T00:00:00.000',
        },
      ],
      'categories': [
        {
          'id': 'cat_necklaces',
          'name': 'Necklaces',
          'imageUrl': '',
          'sortOrder': 1,
        },
      ],
      'users': [],
      'defaultDurationHours': 24,
      'enquiries': [],
      'cartActivity': [],
    };

    final mockHttp = MockClient((request) async {
      expect(request.headers['ngrok-skip-browser-warning'], 'true');
      final path = request.url.path;

      if (request.method == 'GET' && path == '/api/health') {
        return http.Response(
          jsonEncode({'ok': true, 'app': 'varso', 'productCount': 1}),
          200,
        );
      }
      if (request.method == 'GET' && path == '/api/catalog') {
        return http.Response(
          jsonEncode({
            'initialized': serverState['catalogInitialized'],
            'products': serverState['products'],
            'categories': serverState['categories'],
          }),
          200,
        );
      }
      if (request.method == 'GET' && path == '/api/users') {
        return http.Response(
          jsonEncode({
            'users': serverState['users'],
            'defaultDurationHours': serverState['defaultDurationHours'],
          }),
          200,
        );
      }
      if (request.method == 'POST' && path == '/api/users/register') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        (serverState['users'] as List).add(body);
        return http.Response(jsonEncode({'ok': true}), 200);
      }
      if (request.method == 'GET' && path == '/api/enquiries') {
        return http.Response(jsonEncode({'enquiries': serverState['enquiries']}), 200);
      }
      if (request.method == 'POST' && path == '/api/enquiries') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        (serverState['enquiries'] as List).insert(0, body);
        return http.Response(jsonEncode({'ok': true}), 200);
      }
      return http.Response('{}', 404);
    });

    SyncClient.instance.setHttpClientForTest(mockHttp);
    final health = await SyncClient.instance.connectAndSave('demo.ngrok-free.app');
    expect(health, isNotNull);
    expect(SyncClient.instance.isConnected, isTrue);

    await CatalogStore.instance.load();
    final synced = await CatalogStore.instance.syncFromServer();
    expect(synced, isTrue);
    expect(CatalogStore.instance.byId('remote_1')?.name, 'Synced Necklace');

    final session = SessionService();
    await session.registerUser(phone: '+919876543210', firstName: 'Asha', lastName: 'Shah');
    expect((serverState['users'] as List).length, 1);

    final enquiryService = EnquiryService();
    final eid = await enquiryService.submitEnquiry(
      userName: 'Asha',
      userPhone: '+919876543210',
      businessName: 'Asha Jewels',
      timeline: 'Standard (7-14 days)',
      notes: 'Urgent',
      items: [{'productName': 'Synced Necklace', 'quantity': 5}],
    );
    expect(eid, startsWith('ENQ-'));
    expect((serverState['enquiries'] as List).length, 1);
  });
}
