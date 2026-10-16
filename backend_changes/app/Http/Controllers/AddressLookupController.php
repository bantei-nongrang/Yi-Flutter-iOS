<?php

namespace App\Http\Controllers;

use App\Services\DeliveryAreaService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Http\Client\ConnectionException;

class AddressLookupController extends Controller
{
    private function google(string $path, array $data, bool $post = false): array
    {
        $key = config('delivery.google_places_key');
        abort_unless(is_string($key) && trim($key) !== '', 503,
            'Address search is temporarily unavailable.');
        $http = Http::acceptJson()->connectTimeout(5)->timeout(10)
            ->withHeaders(['X-Goog-Api-Key' => $key]);
        if (!$post) {
            $http = $http->withHeaders([
                'X-Goog-FieldMask' => 'id,location,addressComponents',
            ]);
        }
        try {
            $response = $post
                ? $http->post('https://places.googleapis.com/v1/'.$path, $data)
                : $http->get('https://places.googleapis.com/v1/'.$path, $data);
        } catch (ConnectionException $exception) {
            abort(503, 'Address search is temporarily unavailable.');
        }
        abort_unless($response->successful() && is_array($response->json()),
            503, 'Address search is temporarily unavailable.');
        return $response->json();
    }

    public function suggestions(Request $request)
    {
        $data = $request->validate([
            'input' => 'required|string|min:3|max:255',
            'session_token' => 'required|string|max:64',
        ]);
        $response = $this->google('places:autocomplete', [
            'input' => $data['input'],
            'sessionToken' => $data['session_token'],
            'includedRegionCodes' => ['in'],
            'locationBias' => ['circle' => [
                'center' => ['latitude' => (float) config('delivery.latitude'),
                    'longitude' => (float) config('delivery.longitude')],
                'radius' => 50000.0,
            ]],
        ], true);
        $suggestions = [];
        foreach ($response['suggestions'] ?? [] as $suggestion) {
            $prediction = $suggestion['placePrediction'] ?? null;
            if (!empty($prediction['placeId']) && !empty($prediction['text']['text'])) {
                $suggestions[] = ['place_id' => $prediction['placeId'],
                    'description' => $prediction['text']['text']];
            }
        }
        return response()->json(['suggestions' => $suggestions]);
    }

    public function place(Request $request)
    {
        $data = $request->validate([
            'place_id' => ['required', 'string', 'max:255', 'regex:/^[A-Za-z0-9_-]+$/'],
            'session_token' => 'required|string|max:64',
        ]);
        $place = $this->google('places/'.rawurlencode($data['place_id']), [
            'sessionToken' => $data['session_token'],
        ]);
        $parts = [];
        foreach ($place['addressComponents'] ?? [] as $component) {
            foreach ($component['types'] ?? [] as $type) {
                $parts[$type] = $component['longText'] ?? '';
            }
        }
        return response()->json([
            'latitude' => $place['location']['latitude'] ?? null,
            'longitude' => $place['location']['longitude'] ?? null,
            'street' => trim(($parts['street_number'] ?? '').' '.($parts['route'] ?? '')),
            'locality' => $parts['sublocality_level_1'] ?? $parts['sublocality']
                ?? $parts['neighborhood'] ?? $parts['locality'] ?? '',
            'city' => $parts['locality'] ?? $parts['postal_town'] ?? '',
            'district' => $parts['administrative_area_level_3']
                ?? $parts['administrative_area_level_2'] ?? '',
            'state' => $parts['administrative_area_level_1'] ?? '',
            'country' => $parts['country'] ?? '',
            'pin_code' => $parts['postal_code'] ?? '',
        ]);
    }

    public function eligibility(Request $request, DeliveryAreaService $delivery)
    {
        return response()->json($delivery->check($request->input('latitude'),
            $request->input('longitude')));
    }
}
