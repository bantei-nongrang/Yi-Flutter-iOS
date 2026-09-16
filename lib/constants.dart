const appCurrencySybmbol = "₹";

enum RequestingMethods { get, post, put, delete }

const List<String> kDummyProducts = [
  "Apple",
  "Banana",
  "Cherry",
  "Date",
  "Elderberry",
  "Fig",
  "Grape",
  "Honeydew",
  "Jackfruit",
  "Kiwi",
  "Lemon",
  "Mango",
  "Nectarine",
  "Orange",
  "Papaya",
  "Quince",
  "Raspberry",
  "Strawberry",
  "Tangerine",
  "Ugli fruit",
  "Vanilla bean",
  "Watermelon",
  "Xigua melon",
  "Yellow passion fruit",
  "Zucchini",
];

const introParagraph = '''Welcome to Yï - Shillong's fastest grocery app.

Yï is Shillong's own 10-minute grocery delivery app. Unlike other apps, we don't depend on other stores. We have our own stock and our own dark stores in Shillong, so everything is fresh, quality-checked and ready to deliver.

Whether you need vegetables, fruits, meat, rice, oil, snacks, cold drinks, dairy, or daily essentials - we have it in our own stock.

Our Promise: Order on Yï and our delivery agent will deliver it to your doorstep in under 10 minutes.

We are made for Shillong, by people who understand Shillong. No more waiting, no more going to market.

Yï - Our Own Stock. Delivered in 10 Minutes.''';

const termsAndConditionsContent = '''By using Yï, you agree to these terms:

1. Service: Yï is a quick-commerce grocery delivery service. All products listed are owned and stocked by Yï.

2. Service Area: Currently our service is available only in Shillong and serviceable areas. We will check your pin code at checkout.

3. Delivery Time: Our standard delivery time is under 10 minutes. However, it may take longer due to heavy rain, traffic, high demand, or your exact location. 10 minutes is our target, not a legal guarantee.

4. Pricing & Stock: All prices are set by Yï. Prices can change at any time due to market rates. If an item goes out of stock after you order, we will refund or replace it.

5. Order Cancellation: You can cancel your order before it is packed. Once our agent is out for delivery, you cannot cancel it.

6. User Account: You are responsible for your account, OTP and phone number. Do not share your OTP.

7. Correct Address: Please provide correct address and live location. If our agent cannot reach you after 2-3 attempts, the order will be marked as delivered.

8. Payment: We accept UPI, Online Payment and Cash on Delivery (COD).

9. Right to Refuse: Yï reserves the right to cancel any order or block any account if we find fraud, misuse or wrong information.''';

const faqContent = '''Q1. What is Yï?
Yï is Shillong's 10-minute grocery delivery app. We have our own stock, so we can deliver superfast.

Q2. How do you deliver in 10 minutes?
Because we have our own stock stored in small warehouses (dark stores) near your area in Shillong. Once you order, our delivery agent picks it and reaches you in under 10 minutes.

Q3. What can I order?
Everything daily need - Fresh Vegetables, Fruits, Rice, Atta, Oil, Meat, Eggs, Milk, Biscuits, Maggi, Cold Drinks, Soap, and more.

Q4. Is Yï available in my area?
We are live in all of Shillong. Enter your location in the app to check.

Q5. What are the delivery charges?
Delivery charges are shown at checkout.

Q6. Can I return items?
Yes, we have a 24 Hour Return Policy. See Return Policy below.

Q7. What if I get a damaged or expired item?
We have our own quality-checked stock, but if you get any wrong/damaged item, report within 24 hours with a photo and we will replace/refund it.

Q8. How to contact us?
Contact us via App > Help & Support.
''';

const returnPolicyContent =
    '''1. 24 Hour Window: You can request a return or complaint within 24 hours of delivery.

2. Conditions:
- Product must be in original condition, unused and unopened.
- For fresh items like vegetables, fruits, milk, meat, bread - you must complain within 2 hours of delivery with a clear photo.
- Wrong item, damaged item, expired item, or missing item is eligible for full return/replacement.

3. Non-Returnable: We cannot accept return if the product is opened, used, or if vegetables/fruits are complained after 2 hours, unless it is a quality issue.

4. How to Return: Go to My Orders > Select Item > Click Return/Replace. Upload photo and reason.

5. Refund: After approval, refund will be done within 24-48 hours to your original payment method. 

6. No Questions Asked: If you receive a wrong or bad quality product from our own stock, we will replace it immediately at no extra cost.''';

const helpAndSupportContent =
    '''Need help with an order, payment, delivery, refund, or account issue? Contact the Yi support team from the app or through the official support channels shared by Yi.

Please keep your order ID, registered phone number, and a short description of the issue ready so we can help you faster.

For urgent delivery issues, contact support immediately after placing or receiving your order.''';

List kDummyCoupons = [
  {
    "headline": "Get 10% off on your first order",
    "couponCode": "NEWUSER",
    "dataPoints": [
      "Get 10% off on your first order",
      "Minimum order value: ₹500",
      "Maximum discount: ₹100",
      "Valid till: 31st December 2021",
    ],
  },
  {
    "headline": "Flat ₹50 off on fruits",
    "couponCode": "FRUITS50",
    "dataPoints": [
      "Flat ₹50 off on fruits",
      "Minimum order value: ₹200",
      "Valid till: 31st December 2021",
    ],
  },
  {
    "headline": "Buy 1 get 1 free on vegetables",
    "couponCode": "VEGGIES",
    "dataPoints": [
      "Buy 1 get 1 free on vegetables",
      "Valid till: 31st December 2021",
    ],
  },
  {
    "headline": "₹100 off on groceries",
    "couponCode": "GROCERY100",
    "dataPoints": [
      "₹100 off on groceries",
      "Minimum order value: ₹1000",
      "Valid till: 31st December 2021",
    ],
  },
  {
    "headline": "Flat 20% off on dairy products",
    "couponCode": "DAIRY20",
    "dataPoints": [
      "Flat 20% off on dairy products",
      "Minimum order value: ₹300",
      "Maximum discount: ₹50",
      "Valid till: 31st December 2021",
    ],
  },
  {
    "headline": "₹75 off on personal care items",
    "couponCode": "CARE75",
    "dataPoints": [
      "₹75 off on personal care items",
      "Minimum order value: ₹500",
      "Valid till: 31st December 2021",
    ],
  },
  {
    "headline": "Flat 15% off on household products",
    "couponCode": "HOUSE15",
    "dataPoints": [
      "Flat 15% off on household products",
      "Minimum order value: ₹400",
      "Maximum discount: ₹100",
      "Valid till: 31st December 2021",
    ],
  },
  {
    "headline": "Buy 2 get 1 free on snacks",
    "couponCode": "SNACKS",
    "dataPoints": [
      "Buy 2 get 1 free on snacks",
      "Valid till: 31st December 2021",
    ],
  },
  {
    "headline": "Flat ₹30 off on beverages",
    "couponCode": "BEV30",
    "dataPoints": [
      "Flat ₹30 off on beverages",
      "Minimum order value: ₹200",
      "Valid till: 31st December 2021",
    ],
  }
];

const kCategoriesTitles = [
  "Paan Corner",
  "Dairy, Bread & Eggs",
  "Fruits & Vegetables",
  "Cold Drinks & Juices",
  "Snacks & Munchies",
  "Breakfast & Instandt Food",
  "Sweet Tooth",
  "Bakery & Biscuits",
  "Tea & Coffee",
  "Atta, Rice & Dal",
  "Masala & Oil",
  "Sauces & Spreads",
  "Chicken, Meat & Fish",
  "Organic & Healthy Living",
  "Baby Care",
  "Pharma & Wellness",
  "Cleaning Essentials",
  "Home & Office",
  "Personal Care",
  "Pet Care"
];

const kSvgIcons = [
  "https://img.icons8.com/ios/50/wallet--v1.png",
  "https://img.icons8.com/ios/50/filled-chat.png",
  "https://img.icons8.com/dotty/80/token-card-code.png"
];
