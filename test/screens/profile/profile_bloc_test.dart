import 'package:flutter_test/flutter_test.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/screens/profile/date_of_birth.dart';

import '../auth/auth_test_harness.dart';

MyUser _user({String name = 'Pat', String? phone = '012 345 6789', String? dob}) => MyUser(
      userId: 'u1',
      email: 'pat@example.com',
      name: name,
      phone: phone,
      dateOfBirth: dob,
      clinicLocation: 'Old clinic',
      profileImageUrl: 'https://x/photo?token=1',
    );

void main() {
  group('date of birth', () {
    test('reads ISO and the two old formats; empty or unreadable is null', () {
      expect(parseDateOfBirth('1985-08-18'), DateTime(1985, 8, 18));
      expect(parseDateOfBirth('18 Aug 1985'), DateTime(1985, 8, 18));
      expect(parseDateOfBirth('Aug 18, 1985'), DateTime(1985, 8, 18));
      expect(parseDateOfBirth(''), isNull);
      expect(parseDateOfBirth('  '), isNull);
      expect(parseDateOfBirth('soon'), isNull);
    });

    test('stored as yyyy-MM-dd, or null (never "")', () {
      expect(storeDateOfBirth(DateTime(1985, 8, 18)), '1985-08-18');
      expect(storeDateOfBirth(null), isNull);
    });
  });

  group('ProfileBloc', () {
    late FakeUserRepository users;
    late ProfileBloc bloc;

    setUp(() {
      users = FakeUserRepository();
      bloc = ProfileBloc(userRepository: users)..add(ProfileStarted(_user(dob: '18 Aug 1985')));
    });
    tearDown(() => bloc.close());

    test('save: trimmed, ISO date, clinic kept; shown only after success', () async {
      await pumpEventQueue();
      bloc.add(const ProfileUpdated(name: '  Pat Tan ', phone: ' +60 12-345 6789 ', dateOfBirth: '1990-01-02'));
      await pumpEventQueue();
      final saved = users.setUserDataCalls.single;
      expect(saved.name, 'Pat Tan');
      expect(saved.phone, '+60 12-345 6789');
      expect(saved.dateOfBirth, '1990-01-02');
      expect(saved.clinicLocation, 'Old clinic', reason: 'written back, not wiped');
      expect(bloc.state.saveStatus, ProfileSaveStatus.saved);
      expect(bloc.state.name, 'Pat Tan');
    });

    test('no date of birth is sent as null, not "" (the column is a date)', () async {
      await pumpEventQueue();
      bloc.add(const ProfileUpdated(name: 'Pat', phone: '0123456789', dateOfBirth: ''));
      await pumpEventQueue();
      expect(users.setUserDataCalls.single.dateOfBirth, isNull);
    });

    test('an old-format date already stored is written back as ISO', () async {
      await pumpEventQueue();
      bloc.add(const ProfileUpdated(name: 'Pat', phone: '0123456789'));
      await pumpEventQueue();
      expect(users.setUserDataCalls.single.dateOfBirth, '1985-08-18');
    });

    test('a failed save keeps the saved values', () async {
      await pumpEventQueue();
      users.setUserDataError = Exception('offline');
      bloc.add(const ProfileUpdated(name: 'New name', phone: '0123456789'));
      await pumpEventQueue();
      expect(bloc.state.saveStatus, ProfileSaveStatus.failed);
      expect(bloc.state.name, 'Pat');
    });

    test('photo: shown at once, saved with the storage path; a failed upload brings the old one back', () async {
      await pumpEventQueue();
      bloc.add(const ProfilePhotoUpdated('/tmp/new.jpg'));
      await pumpEventQueue();
      expect(users.setUserDataCalls.single.profileImageUrl, 'u1/profile_u1.jpg');
      expect(bloc.state.photoStatus, ProfilePhotoStatus.idle);

      users.uploadError = Exception('offline');
      bloc.add(const ProfilePhotoUpdated('/tmp/other.jpg'));
      await pumpEventQueue();
      expect(bloc.state.photoStatus, ProfilePhotoStatus.failed);
      expect(bloc.state.localImagePath, isNull, reason: 'back to the stored photo');
      expect(bloc.state.profileImageUrl, 'https://x/photo?token=1');
    });

    test('sign out calls the repository; a failure is reported', () async {
      await pumpEventQueue();
      users.logOutError = Exception('offline');
      bloc.add(const ProfileSignOutRequested());
      await pumpEventQueue();
      expect(users.logOutCalls, 1);
      expect(bloc.state.signOutStatus, ProfileSignOutStatus.failed);
    });

    test('missing booking details: name or phone empty', () async {
      await pumpEventQueue();
      expect(bloc.state.missingBookingDetails, isFalse);
      bloc.add(ProfileStarted(_user(phone: null)));
      await pumpEventQueue();
      expect(bloc.state.missingBookingDetails, isTrue);
    });
  });
}
