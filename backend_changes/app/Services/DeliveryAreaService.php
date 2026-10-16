<?php

namespace App\Services;

use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\ValidationException;

class DeliveryAreaService
{
    public const RADIUS_KM = 15.0;
    public const OUTSIDE_MESSAGE = "Sorry, we don't deliver to this area yet.";

    public function check($latitude, $longitude): array
    {
        Validator::make(compact('latitude', 'longitude'), [
            'latitude' => ['required', 'numeric', 'between:-90,90'],
            'longitude' => ['required', 'numeric', 'between:-180,180'],
        ])->validate();
        $storeLat = config('delivery.latitude');
        $storeLon = config('delivery.longitude');
        abort_unless(is_numeric($storeLat) && is_numeric($storeLon)
            && abs((float) $storeLat) <= 90 && abs((float) $storeLon) <= 180,
            503, 'Delivery availability is temporarily unavailable.');

        $distance = self::distanceKm((float) $storeLat, (float) $storeLon,
            (float) $latitude, (float) $longitude);
        return [
            'deliverable' => $distance <= self::RADIUS_KM,
            'distance_km' => $distance,
            'radius_km' => self::RADIUS_KM,
        ];
    }

    public function assertDeliverable($latitude, $longitude): void
    {
        if (!$this->check($latitude, $longitude)['deliverable']) {
            throw ValidationException::withMessages([
                'latitude' => [self::OUTSIDE_MESSAGE],
            ]);
        }
    }

    public static function distanceKm(float $lat1, float $lon1, float $lat2, float $lon2): float
    {
        $a = sin(deg2rad($lat2 - $lat1) / 2) ** 2
            + cos(deg2rad($lat1)) * cos(deg2rad($lat2))
            * sin(deg2rad($lon2 - $lon1) / 2) ** 2;
        $a = max(0.0, min(1.0, $a));
        return 6371.0 * 2 * atan2(sqrt($a), sqrt(1 - $a));
    }
}
