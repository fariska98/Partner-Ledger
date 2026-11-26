import 'package:flutter/material.dart';

/// Icons a category can use. Stored in Firestore by key so they survive app updates.
const Map<String, IconData> categoryIcons = {
  'shop': Icons.storefront_rounded,
  'interior': Icons.format_paint_rounded,
  'furniture': Icons.chair_rounded,
  'electrical': Icons.lightbulb_rounded,
  'travel': Icons.directions_car_rounded,
  'food': Icons.restaurant_rounded,
  'professional': Icons.engineering_rounded,
  'license': Icons.verified_rounded,
  'branding': Icons.campaign_rounded,
  'other': Icons.category_rounded,
  'stock': Icons.checkroom_rounded,
  'tools': Icons.handyman_rounded,
  'security': Icons.videocam_rounded,
  'software': Icons.point_of_sale_rounded,
  'transport': Icons.local_shipping_rounded,
  'utility': Icons.bolt_rounded,
  'gift': Icons.card_giftcard_rounded,
  'misc': Icons.auto_awesome_rounded,
};

IconData iconForKey(String key) => categoryIcons[key] ?? Icons.category_rounded;

/// Category colours an admin can pick from.
const categoryColors = <int>[
  0xFF7E22CE, 0xFFDB2777, 0xFF0EA5E9, 0xFF10B981, 0xFFF59E0B,
  0xFF6366F1, 0xFFEF4444, 0xFF14B8A6, 0xFF8B5CF6, 0xFF64748B,
];

/// Starter categories from FRD §4.3.
class CategorySeed {
  const CategorySeed(this.name, this.icon, this.color, this.hint);
  final String name;
  final String icon;
  final int color;
  final String hint;
}

const defaultCategories = <CategorySeed>[
  CategorySeed('Shop Advance & Rent', 'shop', 0xFF7E22CE, 'Shop advance, rent, deposit'),
  CategorySeed('Interior & Civil Work', 'interior', 0xFFDB2777, 'Interior, painting, false ceiling, electrical, plumbing'),
  CategorySeed('Furniture & Fixtures', 'furniture', 0xFFF59E0B, 'Racks, counter, shelf, chair, mannequin'),
  CategorySeed('Electrical & Electronics', 'electrical', 0xFF0EA5E9, 'Lights, fan, CCTV, billing machine, computer'),
  CategorySeed('Travel & Transport', 'travel', 0xFF10B981, 'Partner travel, taxi, petrol, goods transport'),
  CategorySeed('Food & Refreshments', 'food', 0xFFEF4444, 'Food, tea, water, meeting refreshments'),
  CategorySeed('Professional Fees', 'professional', 0xFF6366F1, 'Designer, contractor, consultant fees'),
  CategorySeed('License & Registration', 'license', 0xFF14B8A6, 'License, registration, professional charges'),
  CategorySeed('Branding & Marketing', 'branding', 0xFF8B5CF6, 'Board, logo, printing, advertisement'),
  CategorySeed('Other Expenses', 'other', 0xFF64748B, 'Anything else'),
];

/// Payment modes, stored by key.
class PaymentMode {
  const PaymentMode(this.key, this.label, this.icon);
  final String key;
  final String label;
  final IconData icon;
}

const paymentModes = <PaymentMode>[
  PaymentMode('cash', 'Cash', Icons.payments_rounded),
  PaymentMode('upi', 'UPI', Icons.qr_code_2_rounded),
  PaymentMode('bank', 'Bank Transfer', Icons.account_balance_rounded),
  PaymentMode('card', 'Card', Icons.credit_card_rounded),
  PaymentMode('cheque', 'Cheque', Icons.edit_note_rounded),
];

PaymentMode paymentModeFor(String key) =>
    paymentModes.firstWhere((m) => m.key == key, orElse: () => paymentModes.first);
