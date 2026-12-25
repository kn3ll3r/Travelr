# Travelr: Accounts, Groups and Firebase

Companion to [initial-design.md](initial-design.md). Items marked **(proposed)** need confirmation.

## Firebase services

| Need | Service |
|---|---|
| Login and 2FA | Firebase Authentication with Identity Platform |
| Database | Cloud Firestore **(proposed, over Realtime Database, for its queries and pagination)** |
| Server logic | Cloud Functions |

Cloud Functions and SMS require the pay-as-you-go (Blaze) plan.

## Registration and login

Two factors are required: a first sign-in method, then an SMS code to the user's phone.

**Registration**
1. Sign up with email and password, Google or Apple **(proposed set)**.
2. Verify the email address. Firebase requires this before a second factor can be added.
3. Enter a phone number and the SMS code to enroll it.
4. The account can use the app only after step 3.

**Login:** first factor, then the SMS code.

The first factor can't be phone sign-in: Firebase doesn't allow it with multi-factor authentication.

**Setup** ([FlutterFire MFA guide](https://firebase.google.com/docs/auth/flutter/multi-factor))
- Upgrade the project to Identity Platform and enable SMS multi-factor.
- iOS: enable push notifications, add the APNs key to Firebase, enable remote-notification background mode.
- Android: add the app's SHA-256 fingerprint.
- Add test phone numbers for development.

**Risks**
- Each SMS costs money and can be abused to run up charges. Limit SMS to the countries you serve.
- SMS is a weak second factor, and Firebase's guide advises against it. An authenticator app (TOTP) could be offered later.

**(proposed)** Recovery when a user loses their phone number is handled by support at first.

## Groups

The creator is the group's **owner**. Everyone else is a **member**.

| Action | Owner | Member |
|---|---|---|
| View group and matches, swipe | Yes | Yes |
| Exit the group | See below | Yes |
| Delete the group | Yes | No |
| Edit trip settings **(proposed: owner only)** | Yes | No |
| Invite people **(proposed: everyone)** | Yes | Yes |

- **Exit:** the member loses access, and their swipes are removed so match counts reflect current members **(proposed)**.
- **Owner exit (proposed):** the owner can't exit and leave the group without an owner. They either transfer ownership to a member and then exit, or delete the group.
- **Delete:** asks for confirmation, then permanently removes the group, memberships, swipes, matches, plans and invites. Firestore does not delete subcollections with their parent, so a Cloud Function does this.

## Firestore layout (proposed)

```
users/{uid}                      name, email, photo, preferences
items/{itemId}                   category, name, images, price, rating, location, tags
groups/{groupId}                 name, ownerId, memberIds, country, airport, dates, priceLimit
  members/{uid}                  name, photo, joinedAt
  swipes/{uid_itemId}            uid, itemId, liked
  matches/{itemId}               category, yesCount, rating
  plans/{planId}                 days, stops, totals
invites/{code}                   groupId, expiresAt
```

- `matches` is updated by a Cloud Function on each swipe change, including removals. An item with no yes votes is removed. This lets the group page sort by `yesCount`, then `rating`, and page with query cursors, 20 at a time.
- "My groups" is a query on `memberIds`.

## Access rules (proposed)

Enforced by Firestore Security Rules and functions, not only by hiding buttons.

- Every read and write requires a login that passed the second factor.
- A user reads and writes only their own `users` document.
- Only members read a group and its subcollections.
- A member writes only their own swipes.
- Only functions write `matches`, `members`, `memberIds` and `ownerId`. Joining, exiting and transferring ownership go through functions.
- Only the owner can delete the group or edit its settings.

## Account deletion

The app needs in-app account deletion (an Apple App Store requirement for apps with accounts). **(proposed)** A user who owns groups must first transfer or delete them.

## Open questions

1. Did you mean login with email or social account plus SMS (as written here), or phone number and SMS only? The second is simpler but is not 2FA.
2. Should ownership transfer exist, or must an owner delete the group to leave?
3. Can the owner remove a member?
4. Should a member's swipes be kept if they exit?
