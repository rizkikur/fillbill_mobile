# Feature: Cellular Pulsa & Data Packages — FillBill Mobile

## 1. Overview & UI Screen
- **Screen**: `PulsaDataScreen` (`lib/features/products/presentation/screens/pulsa_data_screen.dart`)
- **Category**: `ProductType.pulsa` and `ProductType.data`
- **Notifier**: `ProductNotifier` (`productNotifierProvider`)

## 2. Business Flow & Operator Detection
1. User enters a mobile phone number or selects a number from the system contact picker on Android or iOS. The picker returns the selected number only, and Indonesian mobile numbers are filled in as `08…`.
2. System detects operator prefix automatically (e.g. `0811`, `0812`, `0852` -> Telkomsel; `0817`, `0818` -> XL; `0896`, `0895` -> Tri).
3. The catalog filters to match the detected operator.
4. User toggles between "Pulsa" (regular airtime) and "Paket Data" (internet quota).
5. User selects denomination and proceeds to checkout.
