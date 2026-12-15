// backend/seed.js — idempotent development seed: `npm run seed`
// Creates categories, demo suppliers, sample products (using images already
// in backend/uploads), one welcome coupon, and — outside production or when
// SEED_ADMIN_* is set — an admin account.
import 'dotenv/config';
import mongoose from 'mongoose';
import { connectDB, disconnectDB } from './config/database.js';
import { assertRequiredEnv } from './config/env.js';
import Category, { DEFAULT_CATEGORIES } from './models/categoryModel.js';
import Product from './models/productModel.js';
import Supplier from './models/supplierModel.js';
import Coupon from './models/couponModel.js';
import User from './models/userModel.js';
import Store from './models/storeModel.js';

const SEED_SUPPLIERS = [
  { name: 'Shenzhen Smart Devices Co.', country: 'China', category: 'Electronics', rating: 4.8, verified: true, minOrderQty: 200, yearsInBusiness: 9 },
  { name: 'Istanbul Textile Hub', country: 'Turkey', category: 'Fashion', rating: 4.6, verified: true, minOrderQty: 500, yearsInBusiness: 12 },
];

const SEED_PRODUCTS = [
  { name: 'Power Laptop', price: 1299.99, originalPrice: 1599.99, category: 'Electronics', description: 'High-performance laptop for work, study, and gaming. 15.6" 4K display, 16GB RAM and fast SSD storage.', imageUrl: 'laptop.png', images: ['laptop.png'], specifications: { Display: '15.6" 4K', RAM: '16 GB', Storage: '512 GB SSD', Battery: '10 hours' }, stock: 25, isFeatured: true, ratingAverage: 4.8, ratingCount: 214, soldCount: 640 },
  { name: 'Smartphone Pro', price: 799.99, originalPrice: 999.99, category: 'Electronics', description: 'Latest smartphone with a sharp display, powerful battery and pro-grade camera.', imageUrl: 'phone.png', images: ['phone.png'], specifications: { Display: '6.7" OLED 120Hz', Storage: '256 GB', Camera: 'Triple 48MP' }, stock: 40, isFeatured: true, ratingAverage: 4.7, ratingCount: 512, soldCount: 1830 },
  { name: 'Wireless Headphones', price: 199.99, originalPrice: 249.99, category: 'Electronics', description: 'Comfortable over-ear headphones with active noise cancelling and 40-hour battery life.', imageUrl: 'headphones.png', images: ['headphones.png'], specifications: { Battery: '40 hours', Bluetooth: '5.3', ANC: 'Yes' }, variants: [{ name: 'Colour', options: ['Black', 'Silver', 'Purple'] }], stock: 120, isFeatured: true, ratingAverage: 4.6, ratingCount: 389, soldCount: 2410 },
  { name: 'AuraBuds Pro', price: 129.99, originalPrice: 179.99, category: 'Electronics', description: 'True-wireless earbuds with adaptive noise cancelling and spatial audio.', imageUrl: 'earbuds.png', images: ['earbuds.png'], specifications: { Battery: '8h + 24h case', Waterproof: 'IPX5' }, stock: 90, isFeatured: true, ratingAverage: 4.5, ratingCount: 266, soldCount: 1320 },
  { name: 'Smart TV 55"', price: 899.99, originalPrice: null, category: 'Electronics', description: '55" 4K smart TV with streaming apps and voice remote.', imageUrl: 'tv.png', images: ['tv.png'], specifications: { Display: '55" 4K UHD', HDR: 'HDR10+', OS: 'Smart TV' }, stock: 15, isFeatured: false, ratingAverage: 4.5, ratingCount: 98, soldCount: 320 },
  { name: 'Fitness Watch', price: 249.99, originalPrice: 299.99, category: 'Electronics', description: 'Track steps, heart rate, sleep, and workouts with advanced health sensors.', imageUrl: 'smartwatch.png', images: ['smartwatch.png'], specifications: { Battery: '14 days', Waterproof: '5 ATM', Sensors: 'HR · SpO2 · GPS' }, variants: [{ name: 'Colour', options: ['Black', 'Silver'] }], stock: 80, isFeatured: true, ratingAverage: 4.3, ratingCount: 277, soldCount: 980 },
  { name: 'Trail Sneakers', price: 119.99, originalPrice: 149.99, category: 'Fashion', description: 'Lightweight trail sneakers with breathable mesh and grippy rubber sole.', imageUrl: 'sneakers.png', images: ['sneakers.png'], specifications: { Material: 'Breathable mesh', Sole: 'Rubber', Weight: '280g' }, variants: [{ name: 'Size', options: ['40', '41', '42', '43', '44'] }, { name: 'Colour', options: ['Pink', 'Black', 'Blue'] }], stock: 60, isFeatured: true, ratingAverage: 4.6, ratingCount: 188, soldCount: 760 },
  { name: 'Casual Hoodie', price: 49.99, originalPrice: 69.99, category: 'Fashion', description: 'Soft cotton fleece hoodie for everyday wear.', imageUrl: 'hoodie.png', images: ['hoodie.png'], specifications: { Material: 'Cotton fleece', Fit: 'Regular' }, variants: [{ name: 'Size', options: ['M', 'L', 'XL'] }, { name: 'Colour', options: ['Blue', 'Black', 'Grey'] }], stock: 200, isFeatured: false, ratingAverage: 4.2, ratingCount: 143, soldCount: 760 },
  { name: 'Urban Backpack', price: 89.99, originalPrice: 119.99, category: 'Fashion', description: 'Water-resistant everyday backpack with padded 15" laptop sleeve.', imageUrl: 'backpack.png', images: ['backpack.png'], specifications: { Capacity: '25 L', Laptop: '15 inch sleeve' }, variants: [{ name: 'Colour', options: ['Purple', 'Black', 'Navy'] }], stock: 45, isFeatured: false, ratingAverage: 4.4, ratingCount: 97, soldCount: 410 },
  { name: 'Aviator Sunglasses', price: 59.99, originalPrice: 79.99, category: 'Fashion', description: 'Polarised UV400 aviator sunglasses with a lightweight metal frame.', imageUrl: 'sunglasses.png', images: ['sunglasses.png'], specifications: { Lens: 'Polarised UV400', Frame: 'Metal' }, stock: 110, isFeatured: false, ratingAverage: 4.1, ratingCount: 64, soldCount: 290 },
  { name: 'Modern Sofa Set', price: 1499.99, originalPrice: 1899.99, category: 'Home & Living', description: 'Premium fabric sofa set for a comfortable living room.', imageUrl: 'sofa.png', images: ['sofa.png'], specifications: { Seats: '3 + 2', Fabric: 'Premium weave' }, stock: 8, isFeatured: false, ratingAverage: 4.4, ratingCount: 61, soldCount: 140 },
  { name: 'Aurora Table Lamp', price: 89.99, originalPrice: null, category: 'Home & Living', description: 'Warm-glow bedside lamp with a sculpted metal base and dimmable bulb.', imageUrl: 'lamp.png', images: ['lamp.png'], specifications: { Bulb: 'E27, dimmable LED included', Height: '48 cm' }, stock: 35, isFeatured: true, ratingAverage: 4.7, ratingCount: 83, soldCount: 355 },
  { name: 'Bestseller Novel', price: 14.99, originalPrice: 19.99, category: 'Books', description: 'A captivating bestseller for your next reading session.', imageUrl: 'book.png', images: ['book.png'], specifications: { Pages: '384', Format: 'Paperback' }, stock: 300, isFeatured: false, ratingAverage: 4.9, ratingCount: 1024, soldCount: 5200 },
  { name: 'HydraGlow Serum', price: 39.99, originalPrice: 54.99, category: 'Beauty', description: 'Hydrating vitamin-C serum for a healthy, everyday glow.', imageUrl: 'serum.png', images: ['serum.png'], specifications: { Volume: '30 ml', SkinType: 'All skin types' }, stock: 150, isFeatured: false, ratingAverage: 4.5, ratingCount: 231, soldCount: 890 },
  { name: 'Adjustable Dumbbell Set', price: 129.99, originalPrice: 169.99, category: 'Sports', description: 'Space-saving adjustable dumbbells, 2 x 10 kg with secure locking collars.', imageUrl: 'dumbbell.png', images: ['dumbbell.png'], specifications: { Weight: '2 x 10 kg', Plates: 'Cast iron' }, stock: 30, isFeatured: false, ratingAverage: 4.6, ratingCount: 112, soldCount: 430 },
  { name: 'Creative Blocks Set', price: 34.99, originalPrice: 44.99, category: 'Toys', description: 'Natural wooden building blocks for creative play and early learning.', imageUrl: 'blocks.png', images: ['blocks.png'], specifications: { Pieces: '50', Material: 'Beech wood' }, stock: 75, isFeatured: false, ratingAverage: 4.8, ratingCount: 76, soldCount: 510 },
];

async function seedAdmin() {
  const isProd = process.env.NODE_ENV === 'production';
  const email = (process.env.SEED_ADMIN_EMAIL || 'admin@m2shop.local').toLowerCase();
  const password = process.env.SEED_ADMIN_PASSWORD;
  if (isProd && !password) {
    console.warn('⚠️  Production: set SEED_ADMIN_PASSWORD to create the admin account. Skipping.');
    return;
  }
  const effectivePassword = password || 'Admin12345!';
  let user = await User.findOne({ email });
  if (!user) {
    user = await User.create({ fullName: 'M2 Admin', email, password: effectivePassword, role: 'admin' });
    console.log(`👤 Admin created: ${email}${password ? '' : ' (dev password "Admin12345!" — change it!)'}`);
  } else if (user.role !== 'admin') {
    user.role = 'admin';
    await user.save();
    console.log(`👤 ${email} promoted to admin`);
  }
  return user;
}

async function seedOfficialStore(adminUser) {
  if (!adminUser) return null;
  const store = await Store.findOneAndUpdate(
    { owner: adminUser._id },
    {
      owner: adminUser._id,
      name: 'M2 Official Store',
      slug: 'm2-official-store',
      description: 'The official M2 marketplace store.',
      status: 'approved',
    },
    { upsert: true, new: true, setDefaultsOnInsert: true },
  );
  console.log('✅ Official store: M2 Official Store');
  return store;
}

async function main() {
  assertRequiredEnv();
  await connectDB();

  const adminUser = await seedAdmin();
  const officialStore = await seedOfficialStore(adminUser);

  for (const c of DEFAULT_CATEGORIES) {
    await Category.findOneAndUpdate({ name: c.name }, c, { upsert: true, setDefaultsOnInsert: true });
  }
  console.log(`✅ Categories: ${DEFAULT_CATEGORIES.length}`);

  for (const s of SEED_SUPPLIERS) {
    await Supplier.findOneAndUpdate({ name: s.name }, s, { upsert: true, setDefaultsOnInsert: true });
  }
  console.log(`✅ Suppliers: ${SEED_SUPPLIERS.length}`);

  for (const p of SEED_PRODUCTS) {
    const withStore = {
      ...p,
      ...(officialStore ? { store: officialStore._id, seller: adminUser._id } : {}),
    };
    const existing = await Product.findOne({ name: p.name });
    if (existing) {
      Object.assign(existing, withStore);
      await existing.save();
    } else {
      await Product.create(withStore);
    }
  }
  console.log(`✅ Products: ${SEED_PRODUCTS.length}`);

  await Coupon.findOneAndUpdate(
    { code: 'WELCOME10' },
    { code: 'WELCOME10', description: '10% off your first order', discountPercent: 10, minSubtotal: 0, isActive: true },
    { upsert: true, setDefaultsOnInsert: true },
  );
  console.log('✅ Coupon: WELCOME10 (10% off)');

  await disconnectDB();
  console.log('🌱 Seed complete');
}

main().catch(async (err) => {
  console.error('❌ Seed failed:', err.message);
  await mongoose.disconnect().catch(() => {});
  process.exit(1);
});
