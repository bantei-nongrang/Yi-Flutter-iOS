<?php

namespace App\Services;
use App\Models\CartItem;
use App\Models\AddressBook;
use App\Models\DeliveryChargeSlab;
use App\Models\AdditionalCharge;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Storage;

class CartService
{
    //Helper Function
    public function calculateDistance(
    $lat1,
    $lon1,
    $lat2,
    $lon2
    ) {
        $earthRadius = 6371;

        $dLat = deg2rad($lat2 - $lat1);
        $dLon = deg2rad($lon2 - $lon1);

        $a = sin($dLat / 2) * sin($dLat / 2)
            + cos(deg2rad($lat1))
            * cos(deg2rad($lat2))
            * sin($dLon / 2)
            * sin($dLon / 2);

        $c = 2 * atan2(
            sqrt($a),
            sqrt(1 - $a)
        );

        return $earthRadius * $c;
    }

    public function getFormattedCartItems($userId)
    {
        $cartItems = CartItem::with([
            'product.productImages',
            'product.brand',
            'fashionVariant',
            'otherVariant',
        ])
        ->where('user_id', $userId)
        ->orderBy('id')
        ->get();

        $items = $cartItems->map(function ($item) {

            $product = $item->product;

            $primaryImage = $product?->productImages
                ?->firstWhere('is_primary', true);

            $variantType = null;
            $variantName = '';
			$unitValue=0;
			$unit='';

            if ($item->fashionVariant) {

                $variantType = 'fashion';

                $variantName = collect([
                    $item->fashionVariant->colour,
                    $item->fashionVariant->size,
                ])
                    ->filter()
                    ->implode(' • ');

            } elseif ($item->otherVariant) {

                $variantType = 'other';

                $variantName = $item->otherVariant->variant_name ?? '';
				//$unitValue= $item->otherVariant->unit_value;
				$unit= $item->otherVariant->unit?->unit_short;
            }

            $mrp = (float) (
                $item->fashionVariant?->mrp
                ?? $item->otherVariant?->mrp
                ?? 0
            );

            $sellingPrice = (float) (
                $item->fashionVariant?->selling_price
                ?? $item->otherVariant?->selling_price
                ?? 0
            );

            $quantity = (int) $item->quantity;

            $totalMrp = $mrp * $quantity;

            $totalSellingPrice = $sellingPrice * $quantity;

            $discount = $totalMrp - $totalSellingPrice;

            return [
                'cart_item_id' => $item->id,

                'product_id' => $product?->id,

                'product_name' => $product?->product_name,

                'brand_name' => $product?->brand?->brand_name,

                'variant_type' => $variantType,

                'variant_name' => $variantName,

                'size' => $item->fashionVariant?->size->size,

                'colour' => $item->fashionVariant?->colour->colour,

                // Unit prices
                'mrp' => round($mrp),
                'unit_price' => round($sellingPrice),

                // Quantity
                'quantity' => $quantity,
				
				//'unit'=> $unitValue * $quantity.' '.$unit, //suppose unit value= 2 kg for patato, when custome update quantity-> 2 then unit value=4kg

                // Item totals
                'total_mrp' => round($totalMrp),
                'total_selling_price' => round($totalSellingPrice),
                'discount' => round($discount),

                // Line total
                'line_total' => round($totalSellingPrice),

                // Image
                'image_url' => $primaryImage
                    ? Storage::url($primaryImage->image)
                    : null,
            ];
        });

        /* Cart Totals*/

        $totalMrp = $items->sum('total_mrp');

        $totalSellingPrice = $items->sum('total_selling_price');

        $discount = $totalMrp - $totalSellingPrice;

        return [
            'cartItems' => $cartItems,

            'items' => $items,

            'summary' => [
                'total_mrp' => round($totalMrp),
                'total_selling_price' => round($totalSellingPrice),
                'discount' => round($discount),
            ],
        ];
    }

    //Helper Function
    public function calculateCharges(
    Collection $items,
    AddressBook $address
    ): array
    {
        $subtotal = $items->sum('line_total');

        $eligibility = app(DeliveryAreaService::class)->check(
            $address->latitude, $address->longitude);
        $distance = $eligibility['distance_km'];

        $deliverySlab = DeliveryChargeSlab::where(
                'from_km',
                '<=',
                $distance
            )
            ->where(
                'to_km',
                '>=',
                $distance
            )
            ->first();

        $deliveryCharge =
            $deliverySlab?->delivery_charge ?? 0;

        if ($subtotal > 500) {
            $deliveryCharge = 0;
        }

        $additionalCharge =
            AdditionalCharge::latest()->first();

        $platformFee =
            $additionalCharge?->platform_fee ?? 0;

        $carryBagFee =
            $additionalCharge?->carry_bag_fee ?? 0;

        $lateNightCharge = 0;

        if (
            $additionalCharge &&
            $additionalCharge->late_night_start_time &&
            $additionalCharge->late_night_end_time
        ) {
            $now = now()->format('H:i:s');

            if (
                $now >= $additionalCharge->late_night_start_time &&
                $now <= $additionalCharge->late_night_end_time
            ) {
                $lateNightCharge =
                    $additionalCharge->late_night_charge;
            }
        }

        return [
            'subtotal' => round($subtotal),
            'distance_km' => $distance,
            'deliverable' => $eligibility['deliverable'],
            'delivery_charge' => $deliveryCharge,
            'platform_fee' => $platformFee,
            'carry_bag_fee' => $carryBagFee,
            'late_night_charge' => $lateNightCharge,
            'grand_total' => $subtotal +
                $deliveryCharge +
                $platformFee +
                $carryBagFee +
                $lateNightCharge,
        ];
    }
}
