// backend/controllers/storeController.js — seller storefronts.
import mongoose from 'mongoose';
import Store, { serializeStore } from '../models/storeModel.js';
import Product from '../models/productModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';

const hostOf = (req) => `${req.protocol}://${req.get('host')}`;

async function withCounts(req, stores) {
  const ids = stores.map((s) => s._id);
  const counts = ids.length
    ? await Product.aggregate([
        { $match: { store: { $in: ids } } },
        { $group: { _id: '$store', count: { $sum: 1 } } },
      ])
    : [];
  const byId = new Map(counts.map((c) => [String(c._id), c.count]));
  return stores.map((s) => ({
    ...serializeStore(s, hostOf(req)),
    productCount: byId.get(String(s._id)) || 0,
  }));
}

// GET /api/stores — approved storefronts (public discovery)
export const listStores = asyncHandler(async (req, res) => {
  const stores = await Store.find({ status: 'approved' }).sort({ createdAt: -1 }).limit(100);
  res.json(await withCounts(req, stores));
});

// GET /api/stores/:slugOrId — approved, or own/admin preview
export const getStore = asyncHandler(async (req, res) => {
  const key = req.params.slugOrId;
  const store = mongoose.isValidObjectId(key)
    ? await Store.findById(key)
    : await Store.findOne({ slug: key });
  if (!store) throw new HttpError(404, 'Store not found');
  const isOwner = req.user && String(store.owner) === String(req.user.id);
  if (store.status !== 'approved' && !isOwner && req.user?.role !== 'admin') {
    throw new HttpError(404, 'Store not found');
  }
  const [result] = await withCounts(req, [store]);
  res.json({ ...result, products: undefined });
});

// GET /api/stores/mine — own store (supplier/admin) or null
export const getMyStore = asyncHandler(async (req, res) => {
  const store = await Store.findOne({ owner: req.user.id });
  if (!store) return res.json(null);
  const [result] = await withCounts(req, [store]);
  res.json(result);
});

async function createUniqueSlug(name, existingId = null) {
  const base = name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '') || 'store';
  let slug = base;
  for (let i = 1; i <= 20; i++) {
    // eslint-disable-next-line no-await-in-loop
    const clash = await Store.findOne({ slug, _id: { $ne: existingId } }).select('_id');
    if (!clash) return slug;
    slug = `${base}-${i + 1}`;
  }
  return `${base}-${Date.now()}`;
}

// POST /api/stores/mine (supplier/admin) { name, description?, contactEmail?, contactPhone?, address? }
export const createMyStore = asyncHandler(async (req, res) => {
  const name = cleanString(req.body?.name, { max: 100, required: true });
  if (!name) throw new HttpError(400, 'Store name is required');
  const existing = await Store.findOne({ owner: req.user.id });
  if (existing) throw new HttpError(409, 'You already have a store');
  const slug = await createUniqueSlug(name);
  const store = await Store.create({
    owner: req.user.id,
    name,
    slug,
    description: cleanString(req.body?.description, { max: 1000 }),
    contactEmail: cleanString(req.body?.contactEmail, { max: 120 }),
    contactPhone: cleanString(req.body?.contactPhone, { max: 40 }),
    address: cleanString(req.body?.address, { max: 300 }),
    status: req.user.role === 'admin' ? 'approved' : 'pending',
  });
  res.status(201).json(serializeStore(store, hostOf(req)));
});

// PUT /api/stores/mine { name?, description?, contactEmail?, contactPhone?, address?, logoUrl? }
export const updateMyStore = asyncHandler(async (req, res) => {
  const store = await Store.findOne({ owner: req.user.id });
  if (!store) throw new HttpError(404, 'Store not found');
  const body = req.body || {};
  if (body.name !== undefined) {
    const name = cleanString(body.name, { max: 100, required: true });
    if (!name) throw new HttpError(400, 'Store name cannot be empty');
    store.name = name;
    store.slug = await createUniqueSlug(name, store._id);
  }
  if (body.description !== undefined) store.description = cleanString(body.description, { max: 1000 });
  if (body.contactEmail !== undefined) store.contactEmail = cleanString(body.contactEmail, { max: 120 });
  if (body.contactPhone !== undefined) store.contactPhone = cleanString(body.contactPhone, { max: 40 });
  if (body.address !== undefined) store.address = cleanString(body.address, { max: 300 });
  if (body.logoUrl !== undefined) store.logoUrl = cleanString(body.logoUrl, { max: 500 }) || null;
  if (body.bannerUrl !== undefined) store.bannerUrl = cleanString(body.bannerUrl, { max: 500 }) || null;
  await store.save();
  res.json(serializeStore(store, hostOf(req)));
});

// POST /api/stores/mine/logo (multipart "image")
export const uploadStoreLogo = asyncHandler(async (req, res) => {
  if (!req.file?.filename) throw new HttpError(400, 'An image file is required');
  const store = await Store.findOne({ owner: req.user.id });
  if (!store) throw new HttpError(404, 'Store not found');
  store.logoUrl = req.file.filename;
  await store.save();
  res.json(serializeStore(store, hostOf(req)));
});
