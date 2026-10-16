<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use App\Models\AddressBook;
use App\Services\DeliveryAreaService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Support\Facades\Redirect;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Inertia\Inertia;
use Inertia\Response;

class AddressBookController extends Controller
{
    public function index(Request $request)
    {
        $addresses = AddressBook::where(
            'user_id',
            $request->user()->id
        )
        ->latest()
        ->get()
        ->map(function ($address) {

            return [
                'id' => $address->id,
                'full_name' => $address->full_name,
                'phone_number' => $address->phone_number,
                'house_flat_no' => $address->house_flat_no,
                'address_line_1' => $address->address_line_1,
                'address_line_2' => $address->address_line_2,
                'locality' => $address->locality,
                'city' => $address->city,
                'state' => $address->state,
                'country' => $address->country,
                'district' => $address->district,
                'pin_code' => $address->pin_code,
                'landmark' => $address->landmark,
                'latitude' => $address->latitude,
                'longitude' => $address->longitude,
                'is_active'=>$address->is_active,
                'is_primary' => $address->is_primary,
            ];
        });

        return response()->json([
            'success' => true,
            'data' => $addresses
        ]);
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'full_name' => 'required|string|max:255',
            'phone_number' => 'required|string|max:20',
            'house_flat_no' => 'required|string|max:255',
            'address_line_1' => 'required|string',
            'address_line_2' => 'nullable|string',
            'latitude' => 'required|numeric|between:-90,90',
            'longitude' => 'required|numeric|between:-180,180',
            'city' => 'nullable|string|max:255',
            'state' => 'nullable|string|max:255',
            'country' => 'nullable|string|max:255',
            'pin_code' => 'required|string|max:10',
            'locality' => 'required|string|max:255',
            'district' => 'required|string|max:255',
            'landmark' => 'nullable|string|max:255',
        ]);

        app(DeliveryAreaService::class)->assertDeliverable(
            $validated['latitude'], $validated['longitude']);

        $userId = $request->user()->id;

        $hasAddress = AddressBook::where('user_id',$userId)->exists();

        $validated['user_id'] = $userId;

        if (!$hasAddress) {
            $validated['is_primary'] = true;
        } else {
            $validated['is_primary'] = false;
        }

        $address = AddressBook::create($validated);

        return response()->json([
            'success' => true,
            'message' => 'Address saved successfully',
            'data' => $address,
        ]);
    }

    public function show(Request $request, AddressBook $address)
    {
        if ($address->user_id !== $request->user()->id) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized'
            ], 403);
        }

        return response()->json([
            'success' => true,
            'data' => $address
        ]);
    }

    public function update(Request $request, AddressBook $address)
    {
        if ($address->user_id !== $request->user()->id) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized'
            ], 403);
        }

        $validated = $request->validate([
            'full_name' => 'required|string|max:255',
            'phone_number' => 'required|string|max:20',
            'house_flat_no' => 'required|string|max:255',
            'address_line_1' => 'required|string',
            'address_line_2' => 'nullable|string',
            'latitude' => 'required|numeric|between:-90,90',
            'longitude' => 'required|numeric|between:-180,180',
            'city' => 'nullable|string|max:255',
            'state' => 'nullable|string|max:255',
            'country' => 'nullable|string|max:255',
            'pin_code' => 'required|string|max:10',
            'locality' => 'required|string|max:255',
            'district' => 'required|string|max:255',
            'landmark' => 'nullable|string|max:255',
        ]);

        app(DeliveryAreaService::class)->assertDeliverable(
            $validated['latitude'], $validated['longitude']);
        $address->update($validated);

        return response()->json([
            'success' => true,
            'message' => 'Address updated successfully',
            'data' => $address->fresh()
        ]);
    }

    public function destroy( Request $request, AddressBook $address)
    {
        if ($address->user_id !== $request->user()->id) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized'
            ], 403);
        }

        $address->delete();

        return response()->json([
            'success' => true,
            'message' => 'Address deleted successfully'
        ]);
    }

    public function changeCartAddress(Request $request, AddressBook $address)
    {
        $userId = $request->user()->id;

        if($address->user_id != $userId){

            return response()->json([
                'success'=>false,
                'message'=>'Unauthorized'
            ],403);

        }

        app(DeliveryAreaService::class)->assertDeliverable(
            $address->latitude, $address->longitude);

        // Remove current primary address
        AddressBook::where('user_id',$userId)->update([
            'is_primary'=>false
        ]);

        // Set selected address as primary
        $address->update([
            'is_primary'=>true
        ]);

        return response()->json([
            'success'=>true,
            'message'=>'Delivery address updated',
            'address'=>$address
        ]);
    }
}
