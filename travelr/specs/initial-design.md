# Travelr: Initial Design

A group trip-planning app for iOS and Android (Flutter). It works like a dating app: members swipe on hotels, attractions, restaurants and rental cars, the app collects the group's matches, and **Smart Plan** turns them into a trip.

Items marked **(proposed)** were not part of the original idea and need confirmation. Unresolved points are under [Open questions](#open-questions).

## Reference mockup

![Main pages](appMainPages.jpeg)

The mockup sets the layout direction. It uses the name "Roam", and its text and icons are not final.

## User flow

1. Log in or create an account.
2. Create a group (a trip).
3. Invite people.
4. Each member sets their trip preferences.
5. Members swipe on items.
6. Matches appear on the group page.
7. Press **Smart Plan** to generate the trip.

## Screens

### Login
Account sign-up and sign-in, with SMS two-factor authentication. See [auth-and-groups.md](auth-and-groups.md).

### Create group
| Field | Notes |
|---|---|
| Group name | e.g. "Amalfi Crew" |
| Country | Destination |
| Airport | Arrival point, used as the start and end of the plan |
| Duration | Number of days **(proposed: exact start and end dates, since prices and availability depend on them)** |
| Price limit | Excludes flights |
| Other limits | To be defined |

The creator invites people by link **(proposed)**.

### Profile and preferences
Each member picks what they like, for example: theme parks, nature, museums. The list is not final. Preferences affect the order of the swipe deck.

### Discover (main page)
- Header switches the category: **All, Hotels, Attractions, Restaurants, Rental cars**. **All** mixes every category in one deck. (The mockup calls it "Mixed" and does not show Restaurants yet.)
- A card stack of full-size images with a short overlay: name, price, rating.
- Swipe **right = yes**, **left = no**. Buttons do the same for people who don't want to swipe.
- Tapping a card opens details **(proposed)**.
- Undo of the last swipe **(proposed)**.
- A member in several groups needs to see which group they are swiping for **(proposed: group selector in the header)**.

### Group page
- Members, with an **Add** button.
- Members can exit the group. Only the owner (its creator) can delete it.
- One section per category showing its item count, top pick and "View list".
- Each list holds every item that at least one member swiped right on, sorted by most yes votes, and is **paginated**.
- **Smart Plan** button.

### Smart Trip Plan
- Map with the chosen places and route.
- Totals: distance, duration, estimated cost.
- Chosen hotel, attractions, restaurants and rental car, each opening its details.
- Share **(proposed)**.

### Navigation
The mockup has: Discover, Saved, Groups, Chat, Profile. **(proposed)** The first version ships Discover, Groups and Profile. Saved and Chat come later.

## Matching

An item counts as a match as soon as **any** member swipes right on it. All such items stay on the group page, sorted by number of yes votes (most first). Left swipes don't remove an item.

**(proposed)** Ties are ordered by rating. Lists load 20 items per page.

Everyone in a group must see the same items for votes to overlap, so the deck is built per group. Preferences change the order, not the contents.

## Smart Plan

Input: the matches, all members' preferences, and the trip limits (airport, duration, price limit).

**(proposed)** First version, a rule-based planner with no AI:

Items with more yes votes get priority at every step.

1. Choose the hotel: best balance of votes, price and distance to the matched attractions.
2. Choose a rental car from the matches, if any.
3. Split attractions into days by location, so each day stays in one area.
4. Order each day's stops to keep travel short, and add matched restaurants near them.
5. Check the total against the price limit. If it is over, swap in cheaper matches and say what changed. If it still doesn't fit, show by how much.

If a category has no matches, the plan says so and does not fill it with items the group didn't choose.

## Data model (proposed)

| Entity | Main fields |
|---|---|
| User | id, name, email, photo, preferences |
| Group | id, name, owner, country, airport, start and end date, price limit, currency |
| Membership | group, user, role |
| Item | id, category, name, images, price, price unit, rating, location, tags, source |
| Swipe | group, user, item, yes/no |
| TripPlan | group, days, ordered stops, hotel, car, total cost, total distance |

Matches are computed from swipes.

## Technology (proposed)

- **App:** Flutter, one codebase for iOS and Android.
- **Backend:** Firebase for login, database, live group updates and server logic. See [auth-and-groups.md](auth-and-groups.md).
- **Maps:** Google Maps for the map, places and travel distances.
- **Item data:** Google Places for restaurants and attractions. Hotels and rental cars with live prices need a partner or affiliate API, which usually requires approval.

API keys for paid services stay on the backend, not in the app.

## Scope of the first version (proposed)

**In:** login, groups and invites, preferences, swiping, matches, Smart Plan.

**Out:** flights, in-app booking and payment, chat.

Start with a small hand-made set of items for one destination, to test the swipe and planning flow before connecting real data providers.

## Open questions

1. Is the price limit per person or for the whole group? Total for the trip or per day?
2. Can the group creator set other limits, such as minimum rating or hotel rooms needed?
3. Do all four categories ship in the first version? Hotel and car data are the hardest to get.
4. Who can press Smart Plan, and can the result be edited by hand?
5. Is the app name Travelr or Roam?
