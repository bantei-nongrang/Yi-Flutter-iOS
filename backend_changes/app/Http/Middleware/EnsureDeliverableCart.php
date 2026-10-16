<?php

namespace App\Http\Middleware;

use App\Models\AddressBook;
use App\Services\DeliveryAreaService;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class EnsureDeliverableCart
{
    public function handle(Request $request, Closure $next)
    {
        $address = AddressBook::where('user_id', $request->user()->id)
            ->where('is_primary', true)->first();
        if (!$address) {
            throw ValidationException::withMessages([
                'address' => ['Please select a delivery address.'],
            ]);
        }
        app(DeliveryAreaService::class)->assertDeliverable(
            $address->latitude, $address->longitude);
        return $next($request);
    }
}
