<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use App\Http\Controllers\AddressBookController;
use App\Http\Controllers\AddressLookupController;
use App\Http\Middleware\EnsureDeliverableCart;
use App\Http\Controllers\OrderController;
use App\Http\Controllers\WishlistController;
use App\Http\Controllers\CartItemController;
use App\Http\Controllers\PaymentController;
use App\Http\Controllers\CourierLocationController;
use App\Http\Controllers\HomeScreenHeadingDetailController;
use App\Http\Controllers\TransactionReportController;

use App\Http\Controllers\Api\AuthController;
Route::post('/auth/login', [AuthController::class, 'login']);

use App\Http\Controllers\CategoryController;
Route::get('/categories-details', [CategoryController::class, 'categoriesApi']);

use App\Http\Controllers\SubCategoryController;
Route::get('/categories/{category}/subcategories', [SubCategoryController::class, 'subcategoriesApi']);

use App\Http\Controllers\BrandController;
Route::get('/subcategories/{subcategory}/brands', [BrandController::class, 'BrandApi']);

use App\Http\Controllers\ProductController;
Route::get('/subcategories/{subcategory}/products', [ProductController::class, 'ProductListApi']);
Route::get('/products/{product}',[ProductController::class, 'ProductDetailApi']);
Route::get('/search_products',[ProductController::class, 'productSearch']);
Route::get('/products-sort', [ProductController::class, 'sortProducts']);
Route::get('/subcategories/{subcategory}/brands',[ProductController::class, 'BrandListApi']);

use App\Http\Controllers\ProductImageController;
//Feature Products
Route::get('/productimage/grocery', [ProductImageController::class, 'ProductGrocery']);
Route::get('/productimage/front-page', [ProductImageController::class, 'ProductFrontPage']);
Route::get('/productimage/top-pick', [ProductImageController::class, 'ProductTopPick']);
Route::get('/productimage/new-arrival', [ProductImageController::class, 'ProductNewArrival']);
Route::get('/productimage/special-offer', [ProductImageController::class, 'ProductSpecialOffer']);
Route::get('/productimage/custom-heading', [ProductImageController::class, 'ProductCustomHeading']);

use App\Http\Controllers\CarouselController;
Route::get('/carousels', [CarouselController::class, 'carouselAPI']);
Route::get('/categories/{category}/products', [ProductController::class, 'productsByCategory']);
Route::get('/home-screen-section',[HomeScreenHeadingDetailController::class, 'apiIndex']);

Route::middleware('auth:sanctum')->group(function () {

    Route::get('/user', function (Request $request) {
        return $request->user();
    });

    Route::get('/auth/profile', [AuthController::class, 'profile']);
    Route::put('/auth/profile', [AuthController::class, 'updateProfile']);

    Route::post('/auth/logout', [AuthController::class, 'logout']);

    Route::apiResource('addresses', AddressBookController::class);
    Route::prefix('address-lookup')->middleware('throttle:60,1')->group(function () {
        Route::get('/suggestions', [AddressLookupController::class, 'suggestions']);
        Route::get('/place', [AddressLookupController::class, 'place']);
        Route::post('/eligibility', [AddressLookupController::class, 'eligibility']);
    });
    Route::post('/cart/update_address/{address}',[AddressBookController::class,'changeCartAddress']);

    Route::apiResource('wishlist', WishlistController::class);

    Route::apiResource('cart-items', CartItemController::class)->except(['show']);
    
	Route::post('/store/order', [OrderController::class, 'storeOrder'])->middleware(EnsureDeliverableCart::class);
    Route::get('/orders', [OrderController::class, 'orderList']);
    Route::get('/orders/{orderId}', [OrderController::class, 'viewOrder']);
    Route::post('/orders/cancel',[OrderController::class, 'storeCancelOrder']);

    //order status
    Route::get('/list/order-statuses', [OrderController::class, 'listStatus']);
    Route::post('/orders/{order}/status',[OrderController::class, 'updateStatus']);
    Route::get('/courier/deliver_order', [OrderController::class, 'CourrierAPI']);

    Route::post('/payment/create-order',[PaymentController::class, 'createPayment'])->middleware(EnsureDeliverableCart::class);
    Route::post('/verify-payment', [PaymentController::class, 'verifyPayment']);
    Route::post('/payment/fail', [PaymentController::class, 'failPayment']);

    Route::post('/product-reviews', [ProductController::class, 'storeRatingAndReview']);
    Route::delete('/delete/rating_and_review/{review}', [ProductController::class, 'deleteRatingAndReview']);
	
	Route::get('/single_orders/{orderDetail}/courier-location',[CourierLocationController::class, 'show']);
	Route::get('/all_orders/{order}/courier-location',[CourierLocationController::class, 'showOrder']);

    Route::get('/customer/invoice', [TransactionReportController::class, 'invoice']);
});

