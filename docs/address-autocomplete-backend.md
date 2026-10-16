# Address autocomplete rollout

## Current state

Flutter implementation is in this workspace. Laravel changes are staged under
`backend_changes/`, based on `E:\Flutter\shopyi\yi-app`. Approval to copy them
into that repository was declined, so they have NOT been applied or deployed.
The migration has NOT been run. No Google Places credentials have been configured.

`ADDRESS_LOOKUP_ENABLED` defaults to false to preserve existing address saving
until the server endpoints are available. Do not enable it against the old server.

## Backend deployment

Review the staged files and merge their changes into the Laravel repository:

- `AddressLookupController`: authenticated autocomplete, place details, eligibility.
- `DeliveryAreaService`: shared unrounded, inclusive 15 km straight-line radius check.
- `AddressBookController`: validates coordinates and radius on create, update, and
  cart address selection; persists city, state, and country.
- `EnsureDeliverableCart`: validates the primary address before payment initiation
  and direct order creation, including addresses saved before this change.
- `CartService` and `CartItemController`: use the same store configuration and
  preserve precise distance for the frontend boundary check.
- Migration adds nullable `city` and `state`; `country` already exists.

The store defaults (25.5689200, 91.8831300) match the existing CartService. Override
with `STORE_LATITUDE` and `STORE_LONGITUDE` if the store moves. Never accept store
coordinates, delivery eligibility, or a radius from the client.

Enable Google Places API (New) in the server's Google Cloud project, configure
billing and a server-restricted key, then set `GOOGLE_PLACES_API_KEY` privately
in Laravel's environment. The key is never shipped to Flutter.

After reviewing the migration against the deployed schema:

```sh
php artisan migrate
php artisan optimize:clear
php artisan config:cache
php vendor/phpunit/phpunit/phpunit tests/Feature/AddressLookupTest.php
```

Deploy the backend before enabling the client:

```sh
flutter run --dart-define=ADDRESS_LOOKUP_ENABLED=true
```

Use the same define on release builds. Use `LARAVEL_API_BASE_URL` if testing a
local backend rather than the default hosted server.

## API contract

All routes below are beneath `/api/address-lookup`, use Sanctum bearer auth and
are rate-limited. Provider failures return 503; malformed requests return 422.

| Method/path | Input | Output |
| --- | --- | --- |
| GET `/suggestions` | `input`, `session_token` | `suggestions: [{place_id, description}]` |
| GET `/place` | `place_id`, `session_token` | `latitude`, `longitude`, `street`, `locality`, `city`, `district`, `state`, `country`, `pin_code` |
| POST `/eligibility` | `latitude`, `longitude` | `deliverable` (boolean), `distance_km` (unrounded), `radius_km` |

Outside locations return a normal eligibility response with `deliverable: false`.
Address writes and checkout instead return 422 with
`Sorry, we don't deliver to this area yet.` Unknown coordinates are never treated
as zero distance. Missing place components remain empty and editable.

Changes to street, locality, city, district, state, country, or PIN invalidate the
selected coordinates and eligibility. House number, building name and landmark
can be edited without moving the selected location. A manual address is geocoded
using the existing platform geocoder when the user presses Check delivery.
Delivery is rechecked before Save and enforced independently on the server.

## Verification and limitations

Flutter tests cover parsing, invalid coordinates, 15 km eligibility, debouncing,
stale responses, selection/session continuity, and errors. PHP files were syntax
checked; backend feature tests are supplied but require installation into the
Laravel repository to run. No live Google request or authenticated save has been
verified. This is a straight-line radius, matching the existing backend, not road
distance. Test below, at, and above 15 km before production release.

## Provider references

- [Autocomplete and session tokens](https://developers.google.com/maps/documentation/places/web-service/using-session-tokens)
- [Place Details fields](https://developers.google.com/maps/documentation/places/web-service/place-details)
- [Google Maps attribution requirements](https://developers.google.com/maps/documentation/places/web-service/policies)
- [Laravel validation](https://laravel.com/docs/12.x/validation)
