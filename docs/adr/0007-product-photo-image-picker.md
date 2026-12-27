# ADR-0007: Product photo with image_picker

- Status: accepted (Saleh, 2026-12-21)
- Date: 2026-12-21

## Context

`POST /products` in the v12 collection takes an optional multipart file
`image`. The add-product form (PR 49) had no photo because the app had no way
to choose one from the camera or the photo library. The photo-recognition
camera (`camera` package, Phase 5) captures frames for recognition; it has no
library access and no system camera UI.

## Decision

- Add `image_picker` ^1.2.4 (publisher flutter.dev, all platforms, null-safe;
  latest stable on 2026-12-21). It opens the system camera or photo picker
  and asks for access in context.
- Only the web implementation (`image_picker_for_web`) imports
  `package:flutter/material.dart`; the app's `MaterialUiCompatibilityBridge`
  already covers it (check.sh material import audit).
- Wrap it behind `PhotoPicker` (`core/services/photo/`) so cubits and tests
  never touch the plugin; `ImagePickerPhotoPicker` is the only real
  implementation. Photos are scaled to at most 1600 px, JPEG quality 85.
- A refused camera or library shows "لا يمكن فتح الكاميرا أو الصور. اسمح
  بها من إعدادات الهاتف." under the photo. iOS gets
  `NSPhotoLibraryUsageDescription`; the camera text already existed.

## Consequences

- The photo is sent once with the product and never cached by the app.
- No editing or cropping; a later need for it is a new decision.

## Update 2026-12-23: up to 6 photos

- The library picker chooses several at once (`pickMultiImage` with a limit);
  the camera adds one at a time. Old Android pickers can ignore the limit, so
  the form keeps the first 6 and says so.
- All photos are sent, in order, as `images[]` (since 2026-12-27).
- "صور المنتج" (admin, from the product's page) adds, orders and deletes the
  photos of a saved product; each change is saved at once. The app always
  makes the first photo the main one.
