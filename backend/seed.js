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
  { name: 'Power Laptop', price: 1299.99, originalPrice: 1599.99, category: 'Electronics', description: 'High-performance laptop for work, study, and gaming.', imageUrl: 'laptop.png', stock: 25, isFeatured: true, ratingAverage: 4.8, ratingCount: 214, soldCount: 640 },
  { name: 'Smartphone Pro', price: 799.99, originalPrice: 999.99, category: 'Electronics', description: 'Latest smartphone with a sharp display and powerful battery.', imageUrl: 'phone.png', stock: 40, isFeatured: true, ratingAverage: 4.7, ratingCount: 512, soldCount: 1830 },
  { name: 'Wireless Headphones', price: 199.99, originalPrice: 249.99, category: 'Electronics', description: 'Comfortable over-ear headphones with active noise cancelling.', imageUrl: 'headphones.png', stock: 120, isFeatured: true, ratingAverage: 4.6, ratingCount: 389, soldCount: 2410 },
  { name: 'Smart TV 55"', price: 899.99, originalPrice: null, category: 'Electronics', description: '55" 4K smart TV with streaming apps and voice remote.', imageUrl: 'tv.png', stock: 15, isFeatured: false, ratingAverage: 4.5, ratingCount: 98, soldCount: 320 },
  { name: 'Modern Sofa Set', price: 1499.99, originalPrice: 1899.99, category: 'Home & Living', description: 'Premium fabric sofa set for a comfortable living room.', imageUrl: 'sofa.png', stock: 8, isFeatured: false, ratingAverage: 4.4, ratingCount: 61, soldCount: 140 },
  { name: 'Bestseller Novel', price: 14.99, originalPrice: 19.99, category: 'Books', description: 'A captivating bestseller for your next reading session.', imageUrl: 'book.png', stock: 300, isFeatured: false, ratingAverage: 4.9, ratingCount: 1024, soldCount: 5200 },
  { name: 'Fitness Watch', price: 249.99, originalPrice: 299.99, category: 'Electronics', description: 'Track steps, heart rate, sleep, and workouts.', imageUrl: 'watch.png', stock: 80, isFeatured: true, ratingAverage: 4.3, ratingCount: 277, soldCount: 980 },
  { name: 'Casual Hoodie', price: 49.99, originalPrice: 69.99, category: 'Fashion', description: 'Soft cotton fleece hoodie for everyday wear.', imageUrl: 'hoodie.png', stock: 200, isFeatured: false, ratingAverage: 4.2, ratingCount: 143, soldCount: 760 },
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
