# Architecture and demonstration guide

## The main idea

```text
Screen  ->  Repository  ->  Firestore  ->  firestore.rules
(shows)     (transaction)   (stores)       (decides)
```

- **Screens** only display data and call repositories.
- **Repositories** contain all database code. `workflow_repository.dart` holds the donation workflow.
- **Domain** (`workflow.dart`) holds the business rules in plain Dart, so they can be tested without Firebase.
- **Security rules** run on Google's servers and check every write again. A modified app cannot get around them.

**Why Provider?** The app has little shared state: the signed-in user. Provider handles this with less code and fewer concepts than Riverpod or Bloc. Lists come straight from live Firestore streams through one widget, `LiveView`, which gives every screen the same loading, empty and error states.

**Why rules instead of Cloud Functions for the critical logic?** Functions need a paid plan. Firestore rules can compare the data before (`get`) and after (`getAfter`) a transaction, which gives the same protection on the free plan. Functions only add push messages and clean-up.

## Database

| Collection | Document ID | Purpose |
|---|---|---|
| `users` | Auth user ID | Role, profile, verification, suspension, verified delivery count |
| `donations` | automatic | Food and its available, reserved and delivered quantities |
| `donation_requests` | `{donationId}_{ngoId}` | One NGO's request for one donation |
| `deliveries` | same as the request | Volunteer task |
| `certificates` | `{volunteerId}_first` or `{volunteerId}` | Two per volunteer: after 1 and after 50 verified deliveries |
| `notifications` | automatic | In-app messages |
| `reports` | automatic | Problems reported to the admin |

Restaurants, NGOs and volunteers share the `users` collection, separated by `role`. Profiles are private to their owner and the admin, so names and addresses that others need are copied into the request or delivery.

## Workflow

```text
Request:   pending -> approved -> scheduled (self-pickup) -> completed
                             \-> delivery (volunteer)    -> completed
           pending -> rejected          before completion -> cancelled

Delivery:  open -> accepted -> picked_up -> delivered -> verified
```

| Problem | How it is prevented |
|---|---|
| Two NGOs reserve the same food | Approval is a transaction that lowers `available` and raises `reserved` together. Rules refuse a wrong or negative amount |
| An NGO requests the same food twice | The request ID is built from the donation and NGO, so a second one has nowhere to go |
| Two volunteers take one task | Only `open -> accepted` is allowed, so the second attempt fails |
| A volunteer inflates their count | Volunteers cannot write it. Only the receiving NGO can, by exactly 1, in the same transaction that changes that delivery from `delivered` to `verified` |
| A delivery counts twice | `verified` is final |
| A certificate below its target (1 or 50 deliveries) | Rules read the server's count when it is requested and when it is approved |
| Someone becomes admin | Rules refuse `admin` at registration and never allow a role change. The first admin is set in the Firebase console |

## Demonstration script (about 6 minutes)

Use the local emulators and the seeded accounts. The demo volunteer starts with **49** deliveries so that the certificate can be shown. Say so openly: it is demo data.

1. **Admin:** Users → To verify → Roshni Trust → Verify.
2. **NGO:** Discover → switch to the map → open Chicken biryani → request 10 meals. Try 500 first to show the quantity check.
3. **Restaurant:** Requests → approve. The available number drops from 40 to 30.
4. **NGO:** open the request → Request a volunteer.
5. **Volunteer:** Tasks → accept → collected → write a delivery note → delivered. The count is still 49.
6. **NGO:** Confirm food received.
7. **Volunteer:** the count is now 50 → request the 50 deliveries certificate. The first delivery certificate can be requested too.
8. **Admin:** Reviews → approve. The volunteer can now open the certificate.

## Likely questions

**What if two restaurants' staff approve at the same moment?** Firestore retries a transaction when its data changed meanwhile. The second attempt reads the new amount and fails if there is not enough.

**Is hiding the admin page enough security?** No. `route_guard.dart` only controls what is shown. The rules check the role on the server for every read and write.

**Does the map give driving directions?** No. It shows markers and a straight line with the distance.

**Is location tracked?** No. The position is read once, only when the user taps a location button.
