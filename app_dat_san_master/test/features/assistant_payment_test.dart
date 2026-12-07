import 'dart:convert';

import 'package:app_dat_san_master/core/network/api_client.dart';
import 'package:app_dat_san_master/features/assistant/data/models/assistant_models.dart';
import 'package:app_dat_san_master/features/assistant/presentation/widgets/booking_payment_card.dart';
import 'package:app_dat_san_master/features/booking/data/payment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('chat checkout polls the server order and waits for PAID', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'auth_token': 'fixture-jwt'});
    var paid = false;
    var creates = 0;
    final repository = PaymentRepository(
      apiClient: ApiClient(
        baseUrl: 'http://fixture.test',
        httpClient: MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer fixture-jwt');
          final Map<String, Object> response;
          switch (request.url.path) {
            case '/api/payment/create-momo':
              expect(request.method, 'POST');
              expect(request.url.queryParameters, {'bookingId': 'BOOK_71_0'});
              creates++;
              response = {
                'resultCode': 0,
                'status': 'PENDING',
                'orderId': 'BOOK_71_P41',
                'amount': 180000,
                'qrCodeUrl': 'qr-fixture',
                'payUrl': 'https://checkout.example.test/pay',
              };
            case '/api/payment/check-status':
              expect(request.url.queryParameters['orderId'], 'BOOK_71_P41');
              response = {'status': paid ? 'PAID' : 'PENDING', 'isPaid': paid};
            case '/api/payment/bookings/71':
              response = {
                'bookingId': 71,
                'bookingDate': '2027-03-01',
                'amount': 180000,
                'status': paid ? 'PAID' : 'PENDING',
                'momoAvailable': true,
              };
            default:
              throw StateError('Unexpected path ${request.url.path}');
          }
          return http.Response(jsonEncode(response), 200);
        }),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BookingPaymentCard(bookingId: 71, repository: repository),
        ),
      ),
    );
    expect(creates, 0);
    await tester.tap(find.text('Thanh toán MoMo'));
    await tester.pumpAndSettle();
    expect(creates, 1);
    expect(find.text('Đang chờ MoMo xác nhận'), findsOneWidget);
    expect(find.text('Đã thanh toán qua MoMo'), findsNothing);
    paid = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Đã thanh toán qua MoMo'), findsOneWidget);
    expect(find.text('Thanh toán MoMo'), findsNothing);
    expect(creates, 1);
  });

  testWidgets('paid chat summary renders without a checkout action', (
    tester,
  ) async {
    final reply = AssistantReply.fromJson({
      'answer': 'MoMo đã xác nhận thanh toán.',
      'intent': 'advisory',
      'tool': {
        'name': 'booking_payment',
        'status': 'ok',
        'payment': {
          'booking_id': 71,
          'booking_date': '2027-03-01',
          'amount': 180000,
          'status': 'PAID',
          'momo_available': true,
        },
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BookingPaymentCard(bookingId: 71, payment: reply.payment),
        ),
      ),
    );
    expect(find.text('Đã thanh toán qua MoMo'), findsOneWidget);
    expect(find.text('Thanh toán MoMo'), findsNothing);
  });
}
