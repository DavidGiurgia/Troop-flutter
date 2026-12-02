import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zic_flutter/core/models/user.dart';
import 'package:zic_flutter/core/repositories/auth_repository.dart';
import 'package:zic_flutter/features/auth/register_screen.dart';

class _FakeAuth implements AuthRepository {
  int registerCalls = 0;

  @override
  Future<bool> isUsernameAvailable(String username) async => true;

  @override
  Future<Me> register({
    required String fullname,
    required String username,
    required String email,
    required String password,
  }) async {
    registerCalls++;
    throw Exception('stop here');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('tapping Create account calls register', (tester) async {
    final fake = _FakeAuth();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(fake)],
        child: const MaterialApp(home: RegisterScreen()),
      ),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Jane Doe');
    await tester.enterText(fields.at(1), 'jane_doe');
    await tester.enterText(fields.at(2), 'jane@example.com');
    await tester.enterText(fields.at(3), 'password123');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Create account').last);
    await tester.pumpAndSettle();
    expect(fake.registerCalls, 1);
  });
}
