# Tripe Planner (Trip_planner)

A group trip planner built with **FlutterFlow**, **Firebase** and **Google Gemini** (through Firebase AI Logic).
Plan a trip, let the AI draft a day-by-day itinerary, share it with friends using an invite code, split expenses and chat as a group.

> This repository holds the app's **custom widget code**, where nearly all of the app's logic and UI lives.
> The project is built on FlutterFlow's free plan, which can't export the full generated Flutter project,
> so the visually built page shells (which simply host these widgets) are not included.

## Features

- **Accounts:** sign up / log in with Firebase Authentication
- **New trip:** real-place destination search (OpenStreetMap / Photon), dates, any world currency, group budget, travel mode, stay type, trip style and pace
- **AI itinerary draft:** Gemini writes a day-by-day plan with times and cost estimates in the trip's currency
- **Trip details:** budget / spent / left summary with tabs for
  - **Itinerary:** add, edit or "Redraft with AI"
  - **Packing:** shared checklist with "Suggest with AI"
  - **Expenses:** shared expenses with automatic "who owes whom" splitting
  - **Group:** real-time group chat; type `@ai` to ask the AI with full trip context
- **Join with code:** friends join a trip with its 6-character invite code
- **Trip AI:** a standalone travel-assistant chat
- **Profile:** trip stats, light / dark / device theme, log out

## Tech stack

| Part | Used for |
|---|---|
| FlutterFlow | UI builder, pages, navigation |
| Flutter / Dart | Custom widgets (this repo) |
| Firebase Authentication | Accounts |
| Cloud Firestore | Trips, itinerary, packing, expenses, chat (real-time) |
| Firebase AI Logic + Gemini (`gemini-3.1-flash-lite`) | All AI features, called over REST with the app's own Firebase config (no AI key stored in the app) |
| Photon (photon.komoot.io) | Free place search for destinations |

## Pages

| Page | Widget |
|---|---|
| LoginAndSignPage / SignUpPage | FlutterFlow auth pages |
| TripspageHomeListingPage (Home) | `TripList` |
| Newtrippage | `NewTripForm` |
| Tripdetailpage | `TripDetailView` |
| AiAssistantPage | `AiAssistantChat` |
| ProfilePage | `ProfileSettings` |

## Code layout

```
lib/custom_code/widgets/
  trip_list.dart           Home: greeting, trip list, join with code
  new_trip_form.dart       New trip form + AI itinerary draft
  trip_detail_view.dart    Trip details: itinerary, packing, expenses, group chat, AI
  ai_assistant_chat.dart   Standalone Trip AI chat
  profile_settings.dart    Profile, stats, theme, log out
  travel_hero.dart         Animated travel banner
  theme_toggle.dart        Light / dark toggle
```

## Firestore data

- `trips/{tripId}`: destination, dates, currency, budget, travel_mode, stay_type, stay_level, trip_types, pace, invite_code, owner_id, member_ids, member_names
  - `itinerary_items`, `packing_items`, `expenses`, `group_messages` subcollections
- `users/{uid}`: profile

## Setup (to run it yourself)

1. Create a FlutterFlow project connected to a Firebase project (Authentication + Firestore enabled).
2. In the Firebase console, enable **AI Logic** with the **Gemini Developer API** (free tier).
3. Add these files as FlutterFlow custom widgets with the same names, and place each on its page.
4. Run in Test Mode.

---
School project.
