// Security-rule tests. Run with: npm test (starts the Firebase emulators itself).
import { test, before, after, beforeEach, describe } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, Timestamp, GeoPoint,
  collection, query, where, getDocs, increment,
} from 'firebase/firestore';
import { ref, uploadBytes, getBytes } from 'firebase/storage';

let env;
const REQ = 'd1_ngo1';
const hours = (h) => Timestamp.fromMillis(Date.now() + h * 3600e3);
const db = (id) => env.authenticatedContext(id, { email: `${id}@test.dev` }).firestore();
const storage = (id) => env.authenticatedContext(id).storage();
const ts = () => ({ updatedAt: serverTimestamp() });

const user = (role, extra = {}) => ({
  role, name: `Name ${role}`, email: `${role}@test.dev`, phone: '', city: 'Lahore', area: '', address: 'Street 1',
  organizationName: '', registrationNumber: '', description: '', location: null, verificationStatus: 'verified',
  verificationNote: null, verificationDocPath: null, suspended: false, verifiedDeliveries: 0,
  lastVerifiedDeliveryId: null, createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...extra,
});
const donation = (extra = {}) => ({
  restaurantId: 'rest1', restaurantName: 'Rest', title: 'Biryani', category: 'Cooked meals', description: '',
  totalQuantity: 10, availableQuantity: 10, reservedQuantity: 0, deliveredQuantity: 0, unit: 'meals',
  preparedAt: hours(-1), expiresAt: hours(6), pickupDeadline: deadline ?? hours(5), storage: '', allergens: '', imageUrl: null,
  address: 'Mall Road', city: 'Lahore', area: '', location: new GeoPoint(31.5, 74.3), status: 'available',
  lastRequestId: null, createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...extra,
});
let deadline;
const request = (extra = {}) => ({
  donationId: 'd1', donationTitle: 'Biryani', restaurantId: 'rest1', restaurantName: 'Rest', ngoId: 'ngo1',
  ngoName: 'NGO one', quantity: 4, unit: 'meals', note: '', status: 'pending', deliveryMethod: null, scheduledAt: null,
  pickupAddress: 'Mall Road', pickupLocation: null, ngoAddress: 'NGO st', ngoLocation: null, city: 'Lahore',
  pickupDeadline: deadline, rejectReason: null, completedAt: null,
  createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...extra,
});
const delivery = (extra = {}) => ({
  requestId: REQ, donationId: 'd1', donationTitle: 'Biryani', quantity: 4, unit: 'meals', restaurantId: 'rest1',
  restaurantName: 'Rest', pickupAddress: 'Mall Road', pickupLocation: null, ngoId: 'ngo1', ngoName: 'NGO one',
  dropAddress: 'NGO st', dropLocation: null, city: 'Lahore', volunteerId: null, volunteerName: null, status: 'open',
  proofNote: null, proofImageUrl: null, pickupDeadline: deadline, acceptedAt: null, pickedUpAt: null,
  deliveredAt: null, verifiedAt: null, createdAt: Timestamp.now(), updatedAt: Timestamp.now(), ...extra,
});
const seed = (docs) => env.withSecurityRulesDisabled(async (c) => {
  for (const [path, data] of Object.entries(docs)) await setDoc(doc(c.firestore(), path), data);
});
const read = async (path) => {
  let out;
  await env.withSecurityRulesDisabled(async (c) => { out = (await getDoc(doc(c.firestore(), path))).data(); });
  return out;
};

function approve(d, { id = REQ, avail = 6, reserved = 4, status = 'available' } = {}) {
  const b = writeBatch(d);
  b.update(doc(d, 'donations/d1'), { availableQuantity: avail, reservedQuantity: reserved, status, lastRequestId: id, ...ts() });
  b.update(doc(d, `donation_requests/${id}`), { status: 'approved', ...ts() });
  return b.commit();
}
function confirm(d, { count = increment(1), delivered = 4, verify = true, credit = true } = {}) {
  const b = writeBatch(d);
  b.update(doc(d, `donation_requests/${REQ}`), { status: 'completed', completedAt: serverTimestamp(), ...ts() });
  b.update(doc(d, 'donations/d1'), { reservedQuantity: 0, deliveredQuantity: delivered, lastRequestId: REQ, status: 'available', ...ts() });
  if (verify) b.update(doc(d, `deliveries/${REQ}`), { status: 'verified', verifiedAt: serverTimestamp(), ...ts() });
  if (credit) b.update(doc(d, 'users/vol1'), { verifiedDeliveries: count, lastVerifiedDeliveryId: REQ, ...ts() });
  return b.commit();
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-sharemeal',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 },
    storage: { rules: readFileSync('../storage.rules', 'utf8'), host: '127.0.0.1', port: 9199 },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  deadline = hours(5); const d = donation();
  await seed({
    'users/rest1': user('restaurant'), 'users/rest2': user('restaurant'), 'users/ngo1': user('ngo'),
    'users/ngo2': user('ngo'), 'users/vol1': user('volunteer'), 'users/vol2': user('volunteer'),
    'users/admin1': user('admin'), 'users/newngo': user('ngo', { verificationStatus: 'unsubmitted' }),
    'users/badngo': user('ngo', { suspended: true }), 'donations/d1': d,
  });
});

describe('accounts and roles', () => {
  const fresh = (role, extra) => user(role, {
    email: 'new@test.dev', verificationStatus: 'unsubmitted', createdAt: serverTimestamp(), ...ts(), ...extra });
  test('a user can register as an ordinary role', () => assertSucceeds(setDoc(doc(db('new'), 'users/new'), fresh('ngo'))));
  test('nobody can register as admin', () => assertFails(setDoc(doc(db('new'), 'users/new'), fresh('admin'))));
  test('nobody can register pre-verified', () =>
    assertFails(setDoc(doc(db('new'), 'users/new'), fresh('ngo', { verificationStatus: 'verified' }))));
  test('a user cannot change own role, verification, count or suspension', async () => {
    const me = doc(db('newngo'), 'users/newngo');
    await assertFails(updateDoc(me, { role: 'admin' }));
    await assertFails(updateDoc(me, { verificationStatus: 'verified' }));
    await assertFails(updateDoc(doc(db('vol1'), 'users/vol1'), { verifiedDeliveries: 50 }));
    await assertFails(updateDoc(doc(db('badngo'), 'users/badngo'), { suspended: false }));
  });
  test('a user can submit for verification', () =>
    assertSucceeds(updateDoc(doc(db('newngo'), 'users/newngo'), { verificationStatus: 'pending', organizationName: 'Org', ...ts() })));
  test('a verified organisation cannot swap its identity', () =>
    assertFails(updateDoc(doc(db('ngo1'), 'users/ngo1'), { registrationNumber: 'X', ...ts() })));
  test('profiles are private to the owner and admin', async () => {
    await assertFails(getDoc(doc(db('ngo1'), 'users/rest1')));
    await assertSucceeds(getDoc(doc(db('ngo1'), 'users/ngo1')));
    await assertSucceeds(getDoc(doc(db('admin1'), 'users/rest1')));
    await assertFails(getDocs(collection(db('ngo1'), 'users')));
    await assertSucceeds(getDocs(collection(db('admin1'), 'users')));
  });
  test('only admin can verify or suspend, and cannot grant admin', async () => {
    await assertSucceeds(updateDoc(doc(db('admin1'), 'users/newngo'), { verificationStatus: 'verified', ...ts() }));
    await assertSucceeds(updateDoc(doc(db('admin1'), 'users/ngo2'), { suspended: true, ...ts() }));
    await assertFails(updateDoc(doc(db('rest1'), 'users/ngo2'), { suspended: true }));
    await assertFails(updateDoc(doc(db('admin1'), 'users/ngo2'), { role: 'admin' }));
  });
});

describe('donations', () => {
  const fresh = (extra) => donation({ createdAt: serverTimestamp(), ...ts(), ...extra });
  test('verified restaurant can publish', () => assertSucceeds(setDoc(doc(db('rest1'), 'donations/n'), fresh())));
  test('NGO, or a restaurant posing as another, cannot publish', async () => {
    await assertFails(setDoc(doc(db('ngo1'), 'donations/n'), fresh({ restaurantId: 'ngo1' })));
    await assertFails(setDoc(doc(db('rest2'), 'donations/n'), fresh()));
  });
  test('invalid quantities and dates are refused', async () => {
    await assertFails(setDoc(doc(db('rest1'), 'donations/n'), fresh({ totalQuantity: 0, availableQuantity: 0 })));
    await assertFails(setDoc(doc(db('rest1'), 'donations/n'), fresh({ availableQuantity: 99 })));
    await assertFails(setDoc(doc(db('rest1'), 'donations/n'), fresh({ pickupDeadline: hours(-1) })));
    await assertFails(setDoc(doc(db('rest1'), 'donations/n'), fresh({ pickupDeadline: hours(9) })));
  });
  test('owner can edit untouched listing; others cannot; not after a reservation', async () => {
    await assertFails(updateDoc(doc(db('rest2'), 'donations/d1'), { title: 'Hacked', ...ts() }));
    await assertSucceeds(updateDoc(doc(db('rest1'), 'donations/d1'), { title: 'Rice', totalQuantity: 12, availableQuantity: 12, ...ts() }));
    await seed({ 'donations/d1': donation({ availableQuantity: 6, reservedQuantity: 4 }) });
    await assertFails(updateDoc(doc(db('rest1'), 'donations/d1'), { title: 'Rice', ...ts() }));
    await assertSucceeds(updateDoc(doc(db('rest1'), 'donations/d1'), { status: 'closed', ...ts() }));
  });
  test('suspended users cannot browse', async () => {
    await assertFails(getDoc(doc(db('badngo'), 'donations/d1')));
    await assertSucceeds(getDocs(query(collection(db('ngo1'), 'donations'), where('status', '==', 'available'))));
  });
});

describe('requests and reservation', () => {
  const fresh = (extra) => request({ createdAt: serverTimestamp(), ...ts(), ...extra });
  test('verified NGO can request within the available quantity', () =>
    assertSucceeds(setDoc(doc(db('ngo1'), `donation_requests/${REQ}`), fresh())));
  test('a second request for the same donation is refused', async () => {
    await setDoc(doc(db('ngo1'), `donation_requests/${REQ}`), fresh());
    await assertFails(setDoc(doc(db('ngo1'), `donation_requests/${REQ}`), fresh({ quantity: 5 })));
    await assertFails(setDoc(doc(db('ngo1'), 'donation_requests/other'), fresh()));
  });
  test('too much, zero, unverified and expired requests are refused', async () => {
    await assertFails(setDoc(doc(db('ngo1'), `donation_requests/${REQ}`), fresh({ quantity: 11 })));
    await assertFails(setDoc(doc(db('ngo1'), `donation_requests/${REQ}`), fresh({ quantity: 0 })));
    await assertFails(setDoc(doc(db('newngo'), 'donation_requests/d1_newngo'), fresh({ ngoId: 'newngo' })));
    deadline = hours(-1);
    await seed({ 'donations/d1': donation({ pickupDeadline: deadline }) });
    await assertFails(setDoc(doc(db('ngo1'), `donation_requests/${REQ}`), fresh()));
  });
  test('approval reserves the exact quantity', async () => {
    await seed({ [`donation_requests/${REQ}`]: request() });
    await assertSucceeds(approve(db('rest1')));
    const d = await read('donations/d1');
    if (d.availableQuantity !== 6 || d.reservedQuantity !== 4) throw new Error('wrong quantities');
  });
  test('approval without reserving, or with a wrong amount, is refused', async () => {
    await seed({ [`donation_requests/${REQ}`]: request() });
    await assertFails(updateDoc(doc(db('rest1'), `donation_requests/${REQ}`), { status: 'approved', ...ts() }));
    await assertFails(approve(db('rest1'), { avail: 9, reserved: 1 }));
    await assertFails(approve(db('rest2')));
    await assertFails(approve(db('ngo1')));
  });
  test('over-reservation is refused', async () => {
    await seed({ 'donations/d1': donation({ availableQuantity: 3, reservedQuantity: 7 }), [`donation_requests/${REQ}`]: request() });
    await assertFails(approve(db('rest1'), { avail: -1, reserved: 11 }));
    await assertFails(approve(db('rest1'), { avail: 0, reserved: 10, status: 'reserved' }));
  });
  test('two requests cannot share one reservation', async () => {
    await seed({ [`donation_requests/${REQ}`]: request(), 'donation_requests/d1_ngo2': request({ ngoId: 'ngo2' }) });
    const d = db('rest1'); const b = writeBatch(d);
    b.update(doc(d, 'donations/d1'), { availableQuantity: 6, reservedQuantity: 4, lastRequestId: REQ, ...ts() });
    b.update(doc(d, `donation_requests/${REQ}`), { status: 'approved', ...ts() });
    b.update(doc(d, 'donation_requests/d1_ngo2'), { status: 'approved', ...ts() });
    await assertFails(b.commit());
  });
  test('restaurant can reject; a rejected request is final', async () => {
    await seed({ [`donation_requests/${REQ}`]: request() });
    await assertSucceeds(updateDoc(doc(db('rest1'), `donation_requests/${REQ}`), { status: 'rejected', rejectReason: 'No', ...ts() }));
    await assertFails(approve(db('rest1')));
  });
  test('cancelling an approved request must return the food', async () => {
    await seed({ 'donations/d1': donation({ availableQuantity: 6, reservedQuantity: 4 }), [`donation_requests/${REQ}`]: request({ status: 'approved' }) });
    const d = db('ngo1');
    await assertFails(updateDoc(doc(d, `donation_requests/${REQ}`), { status: 'cancelled', ...ts() }));
    const b = writeBatch(d);
    b.update(doc(d, `donation_requests/${REQ}`), { status: 'cancelled', ...ts() });
    b.update(doc(d, 'donations/d1'), { availableQuantity: 10, reservedQuantity: 0, lastRequestId: REQ, status: 'available', ...ts() });
    await assertSucceeds(b.commit());
    await assertSucceeds(setDoc(doc(d, `donation_requests/${REQ}`), fresh({ quantity: 2 })));
  });
  test('outsiders cannot read a request', async () => {
    await seed({ [`donation_requests/${REQ}`]: request() });
    await assertFails(getDoc(doc(db('ngo2'), `donation_requests/${REQ}`)));
    await assertSucceeds(getDoc(doc(db('rest1'), `donation_requests/${REQ}`)));
  });
  test('self pickup: schedule, then confirm receipt', async () => {
    await seed({ 'donations/d1': donation({ availableQuantity: 6, reservedQuantity: 4 }), [`donation_requests/${REQ}`]: request({ status: 'approved' }) });
    await assertFails(confirm(db('ngo1'), { verify: false, credit: false }));
    await assertSucceeds(updateDoc(doc(db('ngo1'), `donation_requests/${REQ}`), { status: 'scheduled', deliveryMethod: 'self', scheduledAt: hours(2), ...ts() }));
    await assertFails(confirm(db('rest1'), { verify: false, credit: false }));
    await assertSucceeds(confirm(db('ngo1'), { verify: false, credit: false }));
  });
});

describe('volunteer delivery', () => {
  const reserved = () => donation({ availableQuantity: 6, reservedQuantity: 4 });
  const at = (status, extra = {}) => seed({
    'donations/d1': reserved(), [`donation_requests/${REQ}`]: request({ status: 'delivery', deliveryMethod: 'volunteer' }),
    [`deliveries/${REQ}`]: delivery({ status, volunteerId: status === 'open' ? null : 'vol1', volunteerName: status === 'open' ? null : 'Name volunteer', ...extra }),
  });
  const task = (id) => doc(db(id), `deliveries/${REQ}`);
  const accept = (id) => updateDoc(task(id), { status: 'accepted', volunteerId: id, volunteerName: 'Name volunteer', acceptedAt: serverTimestamp(), ...ts() });

  test('NGO creates the task together with the request change', async () => {
    await seed({ 'donations/d1': reserved(), [`donation_requests/${REQ}`]: request({ status: 'approved' }) });
    const d = db('ngo1');
    const fresh = delivery({ createdAt: serverTimestamp(), ...ts() });
    await assertFails(setDoc(doc(d, `deliveries/${REQ}`), fresh));
    const b = writeBatch(d);
    b.set(doc(d, `deliveries/${REQ}`), fresh);
    b.update(doc(d, `donation_requests/${REQ}`), { status: 'delivery', deliveryMethod: 'volunteer', ...ts() });
    await assertSucceeds(b.commit());
  });
  test('only one volunteer gets the task', async () => {
    await at('open');
    await assertFails(accept('ngo1'));
    await assertSucceeds(accept('vol1'));
    await assertFails(accept('vol2'));
  });
  test('volunteers can list open tasks but not other people\'s tasks', async () => {
    await at('open');
    await assertSucceeds(getDocs(query(collection(db('vol2'), 'deliveries'), where('status', '==', 'open'))));
    await at('accepted');
    await assertFails(getDoc(task('vol2')));
  });
  test('steps cannot be skipped and need the assigned volunteer', async () => {
    await at('accepted');
    const deliver = { status: 'delivered', proofNote: 'Left at desk', proofImageUrl: null, deliveredAt: serverTimestamp(), ...ts() };
    const pick = { status: 'picked_up', pickedUpAt: serverTimestamp(), ...ts() };
    await assertFails(updateDoc(task('vol1'), deliver));
    await assertFails(updateDoc(task('vol2'), pick));
    await assertSucceeds(updateDoc(task('vol1'), pick));
    await assertSucceeds(updateDoc(task('vol1'), deliver));
  });
  test('volunteer can release an accepted task', async () => {
    await at('accepted');
    await assertSucceeds(updateDoc(task('vol1'), { status: 'open', volunteerId: null, volunteerName: null, acceptedAt: null, ...ts() }));
  });
  test('NGO confirmation credits exactly one delivery, once', async () => {
    await at('delivered');
    await assertSucceeds(confirm(db('ngo1')));
    const v = await read('users/vol1');
    if (v.verifiedDeliveries !== 1) throw new Error('count is ' + v.verifiedDeliveries);
    await assertFails(confirm(db('ngo1')));
    if ((await read('users/vol1')).verifiedDeliveries !== 1) throw new Error('counted twice');
  });
  test('count cannot be inflated, skipped or self-awarded', async () => {
    await at('delivered');
    await assertFails(confirm(db('ngo1'), { count: 50 }));
    await assertFails(confirm(db('ngo1'), { credit: false }));
    await assertFails(confirm(db('vol1')));
    await assertFails(confirm(db('ngo2')));
    await assertFails(updateDoc(doc(db('ngo1'), 'users/vol1'), { verifiedDeliveries: 1, lastVerifiedDeliveryId: REQ, ...ts() }));
  });
  test('receipt cannot be confirmed before delivery', async () => {
    await at('picked_up');
    await assertFails(confirm(db('ngo1')));
  });
  test('NGO can cancel an open task but not one already accepted', async () => {
    const cancel = () => {
      const d = db('ngo1'); const b = writeBatch(d);
      b.update(doc(d, `deliveries/${REQ}`), { status: 'cancelled', ...ts() });
      b.update(doc(d, `donation_requests/${REQ}`), { status: 'cancelled', ...ts() });
      b.update(doc(d, 'donations/d1'), { availableQuantity: 10, reservedQuantity: 0, lastRequestId: REQ, status: 'available', ...ts() });
      return b.commit();
    };
    await at('accepted'); await assertFails(cancel());
    await at('open'); await assertSucceeds(cancel());
  });
});

describe('certificates', () => {
  const cert = (n) => ({ volunteerId: 'vol1', volunteerName: 'Name volunteer', verifiedDeliveries: n, status: 'pending',
    adminNote: null, certificateNumber: null, createdAt: serverTimestamp(), reviewedAt: null, ...ts() });
  test('49 deliveries is not enough, 50 is', async () => {
    await seed({ 'users/vol1': user('volunteer', { verifiedDeliveries: 49 }) });
    await assertFails(setDoc(doc(db('vol1'), 'certificates/vol1'), cert(49)));
    await assertFails(setDoc(doc(db('vol1'), 'certificates/vol1'), cert(50)));
    await seed({ 'users/vol1': user('volunteer', { verifiedDeliveries: 50 }) });
    await assertSucceeds(setDoc(doc(db('vol1'), 'certificates/vol1'), cert(50)));
  });
  test('first certificate needs 1 delivery, and never replaces the 50 one', async () => {
    await seed({ 'users/vol1': user('volunteer', { verifiedDeliveries: 0 }) });
    await assertSucceeds(getDoc(doc(db('vol1'), 'certificates/vol1_first')));
    await assertFails(setDoc(doc(db('vol1'), 'certificates/vol1_first'), cert(0)));
    await assertFails(setDoc(doc(db('vol1'), 'certificates/vol1_first'), cert(1)));
    await seed({ 'users/vol1': user('volunteer', { verifiedDeliveries: 1 }) });
    await assertFails(setDoc(doc(db('vol1'), 'certificates/vol1'), cert(1)));
    await assertFails(setDoc(doc(db('vol1'), 'certificates/vol1_other'), cert(1)));
    await assertFails(setDoc(doc(db('vol2'), 'certificates/vol1_first'), cert(1)));
    await assertSucceeds(setDoc(doc(db('vol1'), 'certificates/vol1_first'), cert(1)));
    await assertFails(getDoc(doc(db('vol2'), 'certificates/vol1_first')));
  });
  test('admin approval checks the target of each certificate', async () => {
    const stored = { ...cert(1), createdAt: Timestamp.now(), updatedAt: Timestamp.now() };
    const ok = { status: 'approved', certificateNumber: 'SM-1', reviewedAt: serverTimestamp(), ...ts() };
    await seed({ 'users/vol1': user('volunteer', { verifiedDeliveries: 1 }), 'certificates/vol1_first': stored, 'certificates/vol1': stored });
    await assertFails(updateDoc(doc(db('vol1'), 'certificates/vol1_first'), ok));
    await assertFails(updateDoc(doc(db('admin1'), 'certificates/vol1'), ok));
    await assertSucceeds(updateDoc(doc(db('admin1'), 'certificates/vol1_first'), ok));
  });
  test('only admin approves', async () => {
    await seed({ 'users/vol1': user('volunteer', { verifiedDeliveries: 50 }), 'certificates/vol1': { ...cert(50), createdAt: Timestamp.now(), updatedAt: Timestamp.now() } });
    const ok = { status: 'approved', certificateNumber: 'SM-1', reviewedAt: serverTimestamp(), ...ts() };
    await assertFails(updateDoc(doc(db('vol1'), 'certificates/vol1'), ok));
    await assertSucceeds(updateDoc(doc(db('admin1'), 'certificates/vol1'), ok));
  });
});

describe('notifications and reports', () => {
  const note = (from, to, refId) => ({ userId: to, type: 'x', title: 'T', body: 'B', refId, read: false, createdBy: from, createdAt: serverTimestamp() });
  test('only participants of a request can notify each other', async () => {
    await seed({ [`donation_requests/${REQ}`]: request() });
    await assertSucceeds(setDoc(doc(db('ngo1'), 'notifications/a'), note('ngo1', 'rest1', REQ)));
    await assertFails(setDoc(doc(db('ngo2'), 'notifications/b'), note('ngo2', 'rest1', REQ)));
    await assertFails(setDoc(doc(db('ngo1'), 'notifications/c'), note('ngo1', 'vol2', REQ)));
    await assertFails(getDoc(doc(db('ngo2'), 'notifications/a')));
    await assertSucceeds(updateDoc(doc(db('rest1'), 'notifications/a'), { read: true }));
    await assertSucceeds(deleteDoc(doc(db('rest1'), 'notifications/a')));
  });
  test('reports are visible to the reporter and admin only', async () => {
    await assertSucceeds(setDoc(doc(db('ngo1'), 'reports/r'), { reporterId: 'ngo1', reporterName: 'N', reporterRole: 'ngo', category: 'Food', subject: 'Cold food', description: 'It arrived very cold', refId: null, status: 'open', adminNote: null, createdAt: serverTimestamp(), ...ts() }));
    await assertFails(getDoc(doc(db('ngo2'), 'reports/r')));
    await assertFails(updateDoc(doc(db('ngo1'), 'reports/r'), { status: 'resolved' }));
    await assertSucceeds(updateDoc(doc(db('admin1'), 'reports/r'), { status: 'resolved', adminNote: 'Done', ...ts() }));
  });
});

describe('storage', () => {
  const png = new Uint8Array([137, 80, 78, 71]);
  test('images go only to your own folder and verification files stay private', async () => {
    await assertSucceeds(uploadBytes(ref(storage('ngo1'), 'verification/ngo1/a.png'), png, { contentType: 'image/png' }));
    await assertFails(uploadBytes(ref(storage('ngo1'), 'verification/ngo2/a.png'), png, { contentType: 'image/png' }));
    await assertFails(uploadBytes(ref(storage('rest1'), 'donation_images/rest1/a.exe'), png, { contentType: 'application/x-msdownload' }));
    await assertFails(getBytes(ref(storage('rest1'), 'verification/ngo1/a.png')));
    await assertSucceeds(getBytes(ref(storage('admin1'), 'verification/ngo1/a.png')));
  });
});
