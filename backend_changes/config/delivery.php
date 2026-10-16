<?php

return [
    // Defaults preserve the store coordinates previously used by CartService.
    'latitude' => env('STORE_LATITUDE', 25.5689200),
    'longitude' => env('STORE_LONGITUDE', 91.8831300),
    'google_places_key' => env('GOOGLE_PLACES_API_KEY'),
];
