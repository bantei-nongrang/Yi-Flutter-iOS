<?php

namespace Tests\Feature;

use App\Http\Controllers\AddressBookController;
use App\Http\Controllers\AddressLookupController;
use App\Services\DeliveryAreaService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

class AddressLookupTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        config(['delivery.latitude' => 0, 'delivery.longitude' => 0,
            'delivery.google_places_key' => 'test-only']);
        Http::preventStrayRequests();
    }

    public function test_radius_boundary_and_outside_locations(): void
    {
        $service = new DeliveryAreaService;
        $this->assertTrue($service->check(0, 0)['deliverable']);
        $this->assertTrue($service->check(rad2deg(14.999 / 6371), 0)['deliverable']);
        $this->assertEqualsWithDelta(15, $service->check(rad2deg(15 / 6371), 0)['distance_km'], 1e-10);
        $this->assertFalse($service->check(rad2deg(15.001 / 6371), 0)['deliverable']);
    }

    public function test_missing_coordinates_are_rejected(): void
    {
        $this->expectException(ValidationException::class);
        (new DeliveryAreaService)->check(null, null);
    }

    public function test_address_store_rejects_outside_location_before_writing(): void
    {
        $request = Request::create('/api/addresses', 'POST', [
            'full_name' => 'Test Customer', 'phone_number' => '1234567890',
            'house_flat_no' => '1', 'address_line_1' => 'Test Street',
            'pin_code' => '123456', 'locality' => 'Test Area', 'district' => 'Test District',
            'latitude' => 1, 'longitude' => 1,
        ]);
        $this->expectException(ValidationException::class);
        $this->expectExceptionMessage(DeliveryAreaService::OUTSIDE_MESSAGE);
        (new AddressBookController)->store($request);
    }

    public function test_suggestions_proxy_forwards_session_and_normalizes_results(): void
    {
        Http::fake(['places.googleapis.com/*' => Http::response([
            'suggestions' => [['placePrediction' => [
                'placeId' => 'test-place', 'text' => ['text' => 'Test Street'],
            ]]],
        ])]);
        $request = Request::create('/', 'GET', ['input' => 'Test', 'session_token' => 'session-1']);
        $response = (new AddressLookupController)->suggestions($request);
        $this->assertSame('test-place', $response->getData(true)['suggestions'][0]['place_id']);
        Http::assertSent(fn ($request) => $request['sessionToken'] === 'session-1');
    }

    public function test_place_details_tolerate_missing_components(): void
    {
        Http::fake(['places.googleapis.com/*' => Http::response([
            'location' => ['latitude' => 1, 'longitude' => 2],
            'addressComponents' => [
                ['longText' => 'Test City', 'types' => ['locality']],
                ['longText' => 'Test State', 'types' => ['administrative_area_level_1']],
            ],
        ])]);
        $response = (new AddressLookupController)->place(Request::create('/', 'GET', [
            'place_id' => 'test-place', 'session_token' => 'session-1',
        ]))->getData(true);
        $this->assertSame('Test City', $response['city']);
        $this->assertSame('', $response['pin_code']);
        $this->assertSame(1, $response['latitude']);
    }

    public function test_lookup_routes_require_authentication(): void
    {
        $this->getJson('/api/address-lookup/suggestions?input=Test&session_token=test')->assertUnauthorized();
        Http::assertNothingSent();
    }
}
