<?php

namespace App\Http\Controllers;

use App\Models\CartItem;
use App\Models\Product;
use App\Models\AddressBook;
use App\Models\DeliveryChargeSlab;
use App\Models\AdditionalCharge;
use App\Models\DeliveryLocation;
use App\Services\CartService;

use Illuminate\Http\Request;

class CartItemController extends Controller
{
    public function __construct(
        private CartService $cartService
    ){}

    //API to Mobile App
    public function index(Request $request)
    {
        $user = $request->user();
        $cart = $this->cartService->getFormattedCartItems(
                $user->id
            );

            if ($cart['cartItems']->isEmpty()) {
                return response()->json([
                    'success' => false,
                    'message' => 'Basket is empty.' . "\n" . 'Please add items to your basket to proceed.',
                    'logo' => asset('storage/logo/bag.svg'),
                ], 400);
            }

            $address = AddressBook::where('user_id', $user->id)
                ->where('is_primary', true)
                ->first();

            // User has no primary address
            if (!$address) {
                return response()->json([
                    'success' => true,
                    'message' => 'Please add a delivery address.',
                    'delivery_address' => null,
                    'cart_items' => $cart['items'],
                    'summary' => null,
                ]);
            }

            $summary = $this->cartService->calculateCharges(
            $cart['items'],
            $address
            );

        $distance = $summary['distance_km'];

        return response()->json([
            'success' => true,
            'delivery_address'=>$address,
            'cart_items' => $cart['items'],
            'summary' => [
                 // Product price summary
                'total_mrp' => $cart['summary']['total_mrp'],
                'total_selling_price' => $cart['summary']['total_selling_price'],
                'discount' => $cart['summary']['discount'],

                'subtotal' => round($summary['subtotal']),

                'distance_km' => $distance,
                'deliverable' => $summary['deliverable'],
                'distance_label' => $distance < 1
                    ? round($distance * 1000) . ' m'
                    : round($distance, 1) . ' Km',
                'delivery_charge' => round($summary['delivery_charge']),
                'platform_fee' => round($summary['platform_fee']),
                'carry_bag_fee' => round($summary['carry_bag_fee']),
                'late_night_charge' => round($summary['late_night_charge']),
                'grand_total' => round($summary['grand_total']),
            ],
        ]);
    }

    public function store(Request $request)
    {
		try{
        $request->validate([
            'product_id' => 'required|exists:products,id',
            'fashion_variant_id' => 'nullable|exists:product_fashions,id',
            'other_variant_id' => 'nullable|exists:product_other_items,id',
            'quantity' => 'required|integer|min:1',
        ]);

        $user = $request->user();

        if (!$request->fashion_variant_id && !$request->other_variant_id) 
        {
            return response()->json([
                'success' => false,
                'message' => 'Variant is required.'
            ], 422);
        }

        if ( $request->fashion_variant_id && $request->other_variant_id) 
        {
            return response()->json([
                'success' => false,
                'message' => 'Only one variant type can be selected.'
            ], 422);
        }

        $cartItem = CartItem::where('user_id', $user->id)
        ->where('product_id', $request->product_id)
        ->when(
            $request->fashion_variant_id,
            function($query) use ($request){
                $query->where(
                    'fashion_variant_id',
                    $request->fashion_variant_id
                );
            },
            function($query){
                $query->whereNull('fashion_variant_id');
            }
        )
        ->when(
            $request->other_variant_id,
            function($query) use ($request){
                $query->where(
                    'other_variant_id',
                    $request->other_variant_id
                );
            },
            function($query){
                $query->whereNull('other_variant_id');
            }
        )
        ->first();

        if ($cartItem) {

            $cartItem->increment(
                'quantity',
                $request->quantity
            );

        } else {

            $cartItem = CartItem::create([
                'user_id' => $user->id,
                'product_id' => $request->product_id,
                'fashion_variant_id' => $request->fashion_variant_id,
                'other_variant_id' => $request->other_variant_id,
                'quantity' => $request->quantity,
            ]);
        }

        return response()->json([
            'success' => true,
            'message' => 'Product added to cart',
            'data' => $cartItem
        ]);
		} catch (\Throwable $e) {

			return response()->json([
				'success' => false,
				'message' => $e->getMessage(),
				'file' => $e->getFile(),
				'line' => $e->getLine(),
			], 500);
		}
    }

    public function update(Request $request, CartItem $cartItem)
    {
        if ($cartItem->user_id !== $request->user()->id) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized'
            ], 403);
        }

        $request->validate([
            'quantity' => 'required|integer|min:1',
        ]);

        $quantity = $request->quantity;

        // Check Fashion Variant Stock
        if ($cartItem->fashionVariant) {

            if ($quantity > $cartItem->fashionVariant->stock_quantity) {
                return response()->json([
                    'success' => false,
                    'message' => 'Only '.$cartItem->fashionVariant->stock_quantity.' items available'
                ], 422);
            }

        }

        // Check Other Item Variant Stock
        if ($cartItem->otherVariant) {

            if ($quantity > $cartItem->otherVariant->stock_quantity) {
                return response()->json([
                    'success' => false,
                    'message' => 'Only '.$cartItem->otherVariant->stock_quantity.' items available'
                ], 422);
            }

        }

        $cartItem->update([
            'quantity' => $quantity
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Cart updated',
            'data' => $cartItem->load([
                'product',
                'fashionVariant',
                'otherVariant'
            ])
        ]);
    }

    public function destroy(Request $request, $id)
    {
        $cartItem = CartItem::where(
            'user_id',
            $request->user()->id
        )->findOrFail($id);

        $cartItem->delete();

        return response()->json([
            'success' => true,
            'message' => 'Item removed from cart'
        ]);
    }
}
