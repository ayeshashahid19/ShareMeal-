// Runs the app's real repositories on a device against the local Firebase
// emulators, with firestore.rules active. See TESTING.md for the command.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:sharemeal/config/firebase_bootstrap.dart';
import 'package:sharemeal/domain/workflow.dart';
import 'package:sharemeal/models/app_user.dart';
import 'package:sharemeal/models/delivery.dart';
import 'package:sharemeal/models/donation.dart';
import 'package:sharemeal/models/donation_request.dart';
import 'package:sharemeal/models/enums.dart';
import 'package:sharemeal/repositories/admin_repository.dart';
import 'package:sharemeal/repositories/donation_repository.dart';
import 'package:sharemeal/repositories/notification_repository.dart';
import 'package:sharemeal/repositories/user_repository.dart';
import 'package:sharemeal/repositories/workflow_repository.dart';

const _password = String.fromEnvironment('DEMO_PASSWORD');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late FirebaseFirestore db;
  late UserRepository users;
  late DonationRepository donations;
  late WorkflowRepository workflow;
  late AdminRepository admin;
  late NotificationRepository notifications;

  Future<AppUser> signIn(String who) async {
    await FirebaseAuth.instance.signOut();
    final c = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: '$who@sharemeal.test',
      password: _password,
    );
    return (await users.watch(c.user!.uid).first)!;
  }

  DonationInput input(int quantity) {
    final now = DateTime.now();
    return DonationInput(
      title: 'Test rice',
      category: 'Cooked meals',
      description: '',
      quantity: quantity,
      unit: 'meals',
      preparedAt: now.subtract(const Duration(hours: 1)),
      pickupDeadline: now.add(const Duration(hours: 4)),
      expiresAt: now.add(const Duration(hours: 6)),
      storage: 'Keep hot',
      allergens: 'None',
      imageUrl: null,
      address: '1 Test Street',
      city: 'Lahore',
      area: '',
      location: const LatLng(31.52, 74.35),
    );
  }

  Future<Donation> publish(int quantity) async {
    final restaurant = await signIn('restaurant');
    await donations.create(restaurant, input(quantity));
    return donations
        .watchByRestaurant(restaurant.id)
        .expand((l) => l)
        .firstWhere(
          (d) => d.title == 'Test rice' && d.status == DonationStatus.available,
        );
  }

  final refused = throwsA(
    anyOf(isA<WorkflowException>(), isA<FirebaseException>()),
  );

  setUpAll(() async {
    expect(_password, isNotEmpty, reason: 'Pass --dart-define=DEMO_PASSWORD');
    expect(await startFirebase(), isTrue);
    db = FirebaseFirestore.instance;
    // Read from the server each time, never from an older cached copy.
    db.settings = db.settings.copyWith(persistenceEnabled: false);
    users = UserRepository(db);
    notifications = NotificationRepository(db, FirebaseAuth.instance);
    donations = DonationRepository(db);
    workflow = WorkflowRepository(db, notifications);
    admin = AdminRepository(db);
  });

  test('donation to certificate, through a volunteer', () async {
    final donation = await publish(10);

    final ngo = await signIn('ngo');
    Future<void> ask(int n) => workflow.requestFood(
      donation: donation,
      ngo: ngo,
      quantity: n,
      note: 'Dinner',
    );
    await expectLater(ask(11), refused);
    await ask(10);
    await expectLater(ask(2), refused); // Duplicate.
    final id = DonationRequest.idFor(donation.id, ngo.id);
    Future<DonationRequest> request() async =>
        (await workflow.watchRequest(id).first)!;
    Future<Delivery> delivery() async =>
        (await workflow.watchDelivery(id).first)!;

    await signIn('restaurant');
    await workflow.approve(await request());
    await expectLater(workflow.approve(await request()), refused);
    var d = (await donations.watch(donation.id).first)!;
    expect((d.availableQuantity, d.reservedQuantity), (0, 10));
    expect(d.status, DonationStatus.reserved);

    await signIn('ngo');
    await workflow.requestVolunteer(await request());
    await expectLater(workflow.confirmReceipt(await request()), refused);

    final inDelivery = await request();
    final volunteer = await signIn('volunteer');
    final before = volunteer.verifiedDeliveries;
    const first = CertificateKind.firstDelivery;
    const fifty = CertificateKind.fiftyDeliveries;
    await expectLater(admin.requestCertificate(volunteer, fifty), refused);
    await admin.requestCertificate(volunteer, first);
    final task = (await workflow.watchOpenDeliveries().first).firstWhere(
      (t) => t.id == id,
    );
    await workflow.acceptDelivery(task, volunteer);
    await expectLater(
      workflow.completeDelivery(await delivery(), proofNote: 'Too early'),
      refused,
    );
    await workflow.confirmPickup(await delivery());
    await workflow.completeDelivery(
      await delivery(),
      proofNote: 'Handed to the front desk',
    );
    // The volunteer cannot confirm their own delivery.
    await expectLater(workflow.confirmReceipt(inDelivery), refused);

    await signIn('ngo');
    await workflow.confirmReceipt(await request());
    await expectLater(workflow.confirmReceipt(await request()), refused);
    d = (await donations.watch(donation.id).first)!;
    expect(d.status, DonationStatus.completed);
    expect(d.deliveredQuantity, 10);

    final credited = await signIn('volunteer');
    expect(credited.verifiedDeliveries, before + 1);
    expect(
      Workflow.isCertificateEligible(fifty, credited.verifiedDeliveries),
      isTrue,
    );
    await admin.requestCertificate(credited, fifty);
    final titles = (await notifications.watch(credited.id).first).map(
      (n) => n.title,
    );
    expect(titles, contains('Delivery verified'));

    await signIn('admin');
    final pending = await admin.watchCertificates().first;
    expect(pending.map((c) => c.kind).toSet(), {first, fifty});
    for (final c in pending) {
      await admin.reviewCertificate(c, approve: true);
      expect(
        (await admin.watchCertificate(credited.id, c.kind).first)!.status,
        CertificateStatus.approved,
      );
    }
    final stats = await admin.loadStats();
    expect(stats['verifiedDeliveries'], greaterThan(0));
    expect(stats['restaurants'], 1);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('self pickup, cancelling and asking again', () async {
    final donation = await publish(6);
    final ngo = await signIn('ngo');
    Future<void> ask(int n) => workflow.requestFood(
      donation: donation,
      ngo: ngo,
      quantity: n,
      note: '',
    );
    final id = DonationRequest.idFor(donation.id, ngo.id);
    Future<DonationRequest> request() async =>
        (await workflow.watchRequest(id).first)!;

    await ask(4);
    await signIn('restaurant');
    await workflow.approve(await request());
    await signIn('ngo');
    await workflow.requestVolunteer(await request());
    await workflow.cancelRequest(await request());
    expect((await donations.watch(donation.id).first)!.availableQuantity, 6);

    await ask(3);
    await signIn('restaurant');
    await workflow.approve(await request());
    await signIn('ngo');
    await workflow.scheduleSelfPickup(
      await request(),
      DateTime.now().add(const Duration(hours: 1)),
    );
    await workflow.confirmReceipt(await request());
    final d = (await donations.watch(donation.id).first)!;
    expect((d.availableQuantity, d.deliveredQuantity), (3, 3));
    expect(d.status, DonationStatus.available);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('users cannot read others or act without verification', () async {
    final volunteer = await signIn('volunteer');
    await expectLater(users.watchByRole(UserRole.ngo).first, refused);
    final me = db.doc('users/${volunteer.id}');
    await expectLater(me.update({'role': 'admin'}), refused);
    await expectLater(me.update({'verifiedDeliveries': 500}), refused);
    final newcomer = await signIn('newngo');
    final any = (await donations.watchAvailable().first).first;
    await expectLater(
      workflow.requestFood(donation: any, ngo: newcomer, quantity: 1, note: ''),
      refused,
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
