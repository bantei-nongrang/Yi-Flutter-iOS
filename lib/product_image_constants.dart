/// Laravel product image dimensions (width x height in pixels).
const double kLaravelProductImageWidth = 400;
const double kLaravelProductImageHeight = 500;

/// Width / height ratio used for Flutter layout.
const double kLaravelProductImageAspectRatio =
    kLaravelProductImageWidth / kLaravelProductImageHeight;

/// Scales display height to preserve Laravel's 400x500 proportions.
double productImageHeightForWidth(double width) {
  return width * (kLaravelProductImageHeight / kLaravelProductImageWidth);
}

/// Front-page horizontal product list display sizes.
const double kFrontPageCardWidth = 144;
const double kFrontPageImageWidth = 132;
const double kFrontPageImageHeight = kFrontPageImageWidth *
    (kLaravelProductImageHeight / kLaravelProductImageWidth);
const double kFrontPageCardHeight = 270;
