// backend/models/categoryModel.js
import mongoose from 'mongoose';

const categorySchema = new mongoose.Schema(
  {
    name: { type: String, required: true, unique: true, trim: true, maxlength: 60 },
    slug: { type: String, unique: true, trim: true, lowercase: true },
    description: { type: String, trim: true, maxlength: 300, default: '' },
    // Material icon key used by the Flutter client (e.g. "devices", "checkroom").
    icon: { type: String, trim: true, default: 'shopping_bag' },
    parent: { type: mongoose.Schema.Types.ObjectId, ref: 'Category', default: null, index: true },
    sortOrder: { type: Number, default: 0 },
  },
  { timestamps: true },
);

categorySchema.pre('validate', function slugify() {
  if (this.name && !this.slug) {
    this.slug = this.name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
  }
});

export const DEFAULT_CATEGORIES = [
  { name: 'Electronics', icon: 'devices', sortOrder: 1 },
  { name: 'Fashion', icon: 'checkroom', sortOrder: 2 },
  { name: 'Home & Living', icon: 'chair', sortOrder: 3 },
  { name: 'Beauty', icon: 'spa', sortOrder: 4 },
  { name: 'Sports', icon: 'sports_soccer', sortOrder: 5 },
  { name: 'Books', icon: 'menu_book', sortOrder: 6 },
  { name: 'Toys', icon: 'toys', sortOrder: 7 },
  { name: 'Grocery', icon: 'restaurant', sortOrder: 8 },
];

export default mongoose.models.Category || mongoose.model('Category', categorySchema);
