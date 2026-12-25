import 'package:bisonstechs_pos_mobile/core/database/master_sqlite_db.dart';
import 'package:bisonstechs_pos_mobile/widgets/pos_image.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const local = '/docs/bisonstechs_pos/media/img_123.jpg';
  test('cloud refresh keeps the device photo until explicitly replaced', () {
    expect(
      MasterSqliteDb.resolvePreservedImage(
        incoming: 'https://cdn/photo.jpg',
        existing: local,
      ),
      local,
    );
    expect(
      MasterSqliteDb.resolvePreservedImage(
        incoming: '',
        existing: local,
        allowClear: true,
      ),
      '',
    );
  });
  test('only picker files qualify and missing device paths stay private', () {
    expect(MasterSqliteDb.isPickerPhoto(local), isTrue);
    expect(MasterSqliteDb.isPickerPhoto('/etc/passwd'), isFalse);
    expect(MasterSqliteDb.isPickerPhoto('https://cdn$local'), isFalse);
    expect(PosImageHelper.resolveSource(local), '');
  });
}
