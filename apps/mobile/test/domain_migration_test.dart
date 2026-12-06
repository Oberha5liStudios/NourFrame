import 'package:flutter_test/flutter_test.dart';
import 'package:healthos/src/providers.dart';
import 'package:uuid/uuid.dart';

void main() {
  test('a migrated account reopens its original database and isolates other accounts', () {
    const issuer = 'https://auth.nourframe.com/realms/healthos';
    const previous = 'https://146.190.140.70/realms/healthos';
    final oldName = const Uuid().v5(Namespace.url.value, '["$previous","account-a"]');
    final filename = accountDatabaseFilename(issuer, 'account-a');
    expect(filename, 'nutrition-$oldName.sqlite');
    expect(accountDatabaseFilename(issuer, 'account-b'), isNot(filename));
    expect(accountDatabaseFilename('https://other.example/realms/healthos', 'account-a'), isNot(filename));
  });
}
