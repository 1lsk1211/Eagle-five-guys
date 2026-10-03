import 'package:flutter_test/flutter_test.dart';
import 'package:seasonal_table_seasonal_food/supabase_service.dart';

void main() {
  test('client access fails clearly before Supabase is initialized', () {
    expect(SupabaseService.isInitialized, isFalse);
    expect(() => SupabaseService.client, throwsA(isA<StateError>()));
  });
}
